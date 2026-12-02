#!/bin/sh

cgexec -g memory:$CGROUP \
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
        --ro-bind ./scratch /scratch \
        --ro-bind ../target/release/solution /solution \
        "$@"
