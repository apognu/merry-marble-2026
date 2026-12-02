#!/usr/bin/env bash

set -e

export CGROUP="user.slice/user-$(id -u).slice/user@$(id -u).service/challenge"
export OWNER=$USER

prepare() {
  if [ ! -f ./scratch.bin ]; then
    dd if=/dev/zero of=scratch.bin bs=1M count=512
    mkfs.ext4 -F ./scratch.bin
  fi

  mkdir -p build scratch

  if ! mountpoint ./scratch; then
    sudo mount ./scratch.bin ./scratch
    sudo chown $OWNER: ./scratch
  fi

  bwrap \
    --unshare-all \
    --ro-bind /usr /usr \
    --ro-bind /lib /lib \
    --ro-bind /lib64 /lib64 \
    --ro-bind /bin /bin \
    --ro-bind /etc /etc \
    --proc /proc \
    --dev /dev \
    --tmpfs /tmp \
    --ro-bind ../taxi.json /taxi.json \
    --bind ./build /scratch \
    --ro-bind ../target/release/solution /solution \
    /solution prepare /taxi.json /scratch

  mv ./build/* ./scratch/
}

run() {
  sudo cgcreate -a $OWNER:$OWNER -t $OWNER:$OWNER -g memory:$CGROUP
  echo 32M > /sys/fs/cgroup/$CGROUP/memory.max
  echo 0 > /sys/fs/cgroup/$CGROUP/memory.swap.max

  while IFS= read -r QUERY; do
    if ! read -r EXPECTEDS; then break; fi

    readarray -t ACTUALS < <(./sandbox.sh /solution query "$QUERY")

    echo "--- Processing: $QUERY ---"

    if [ "$EXPECTEDS" == 'ERROR' ]; then
      if ! echo $ACTUALS | grep -q 'ERROR:'; then
        echo "    [MISMATCH]"
        exit 1
      fi

      echo "    [MATCH]"
      continue
    fi

    if [ "$(echo $EXPECTEDS)" != "$(echo $ACTUALS)" ]; then
      echo "    [MISMATCH]"
      exit 1
    fi

    echo "    [MATCH]"
  done < ./gold.txt

  hyperfine \
      "./sandbox.sh /solution query 'select sum(tip_amount) from /taxi.json (/scratch) where total_amount = 15.86;'" \
      "./sandbox.sh /solution query 'select avg(tip_amount), max(fare_amount) from /taxi.json (/scratch) where total_amount between 50.0 and 80.0;'" \
      "./sandbox.sh /solution query 'select avg(tip_amount), max(fare_amount) from /taxi.json (/scratch) where total_amount between 50.0 and 120.0;'"
}

case "$1" in
    'prepare') prepare ;;
    'run') run ;;
esac
