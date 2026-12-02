# Marble Christmas challenge 2026

## Introduction

Welcome to the NYC taxi challenge.

Your mission is to build a high-performance query engine capable of processing large-scale NYC Taxi Trip records under extreme resource constraints.

You will be provided with a raw JSON dump of taxi rides. Your goal is to develop a binary program able to answer aggregate queries as fast as possible, using less than 32MB of RAM. For this, you will be allowed an almost-unconstrained preparation phase, to get your ducks in a row (no pun intended, DuckDB is forbidden).

## The dataset

The input is a single JSON file containing an array of objects. Each object represents a taxi ride with the following structure (subset example):

```
[
  {
    "VendorID": 2,
    "tpep_pickup_datetime": "2026-01-01 00:54:04",
    "tpep_dropoff_datetime": "2026-01-01 00:59:37",
    "passenger_count": 1,
    "trip_distance": 0.97,
    "RatecodeID": 1,
    "store_and_fwd_flag": "N",
    "PULocationID": 239,
    "DOLocationID": 238,
    "payment_type": 1,
    "fare_amount": 7.2,
    "extra": 1.0,
    "mta_tax": 0.5,
    "tip_amount": 3.66,
    "tolls_amount": 0.0,
    "improvement_surcharge": 1.0,
    "total_amount": 15.86,
    "congestion_surcharge": 2.5,
    "Airport_fee": 0.0,
    "cbd_congestion_fee": 0.0
  }
  ...
]
```

The URL to the input file was provided out of band.

## Challenge Phases

Your program must not need Internet or any kind of network access.

### Phase 1: preparation

In this phase, your program has unrestricted access to the source JSON file, available RAM and CPU resources.

- Goal: Read the source JSON and write an optimized representation of the data to the scratch directory.
- Constraint: The total size of all files in the scratch directory at the end of the phase must not exceed 512MB. During the runtime of the phase, though, it can use more disk as required.

### Phase 2: querying

In this phase, your program is invoked multiple times with different SQL-like queries.

- Environment:
  - RAM: hard limit of 32MB. No swap allowed.
  - Filesystem: read-only
  - Input: the original JSON file path and the scratch directory path, as part of the query.
- Goal: Calculate the requested aggregate and output the result to stdout.
  - Constraint: You must not use external database engines (SQLite, DuckDB, etc.) or LLM-generated code.

### Query Specification

The queries will follow a strict pseudo-subset of SQL:

```sql
SELECT <function>(<column>)[, <function>(<column>)...] FROM <path> (<scratch>) WHERE total_amount <operator> <value>;
```

- Supported Functions: `SUM`, `AVG`, `MIN` and `MAX`.
  - `NULL` values (JSON `null`) should be ignored when calculating aggregates.
- The table name is replaced with the path to the JSON file (`[a-zA-Z0-9./_-]`)
- The table name is suffixed with the path to the scratch directory between parentheses (`[a-zA-Z0-9./_-]`)
- Supported Operators:
  - Equality: `total_amount = 15.5`
    - Literals are rounded to the nearest cent, so `total_amount = 15.001` is the same as `total_amount = 15.00`.
  - Range: `total_amount between 10 and 20.5`
    - Both bounds of `BETWEEN` are inclusive. If the lower bound is greater than the upper bound, no row matches.
  - Filter Column: All queries will filter exclusively on the `total_amount` column, which is present and numeric in every record.
  - Aggregate columns: Can be any numeric field (integer or floating-point) present in the original JSON (e.g. `trip_distance`, `mta_tax`, `passenger_count`).

**Example Query:**

```sql
SELECT sum(tip_amount) FROM /data/taxi.json (/scratch) WHERE total_amount BETWEEN 5.0 AND 15.0;
```

As in SQL, keywords and function names are case-insensitive; field names and paths are case-sensitive. The query must end with a single `;`, followed by nothing but whitespace. Whitespace is optional around `(`, `)`, `,`, `=` and `;`, and required after a keyword that is followed by a word (`selectavg` is invalid). Numeric literals match `-?[0-9]+(\.[0-9]+)?`.

### Technical Requirements

#### No Database Libraries

Goes without saying, but you are prohibited from using libraries that implement database primitives. This includes, but is not limited to, SQLite, DuckDB, LevelDB, or RocksDB.

#### Output Format

Your program must output only the numerical result of the query to stdout.

- For sum, avg, min, max: a number with exactly 2 decimals. Values are rounded to the nearest cent before aggregation, and averages are floored to the cent (toward negative infinity: -0.825 gives `-0.83`).
- If no rows match the criteria, or all matching values are `NULL`, output `0.00` for that aggregate.
- If several aggregates were requested in a single query, output each result separated by a space, in the order they appear in the query.

#### Interface

Your binary/script should accept the JSON and scratch paths as command-line arguments in phase 1, and the query in phase 2:

```bash
# Phase 1
$ /solution prepare JSON_PATH SCRATCH_PATH
# Phase 2
$ /solution query 'select ...'
```

Any error has to abort the process and print a single line starting with `ERROR:` to stdout, with a non-zero exit code. Error conditions might be:

- No space left on device in phase 1
- Invalid SQL-like query
- Table or scratch space not found
- A field other than `total_amount` was used for filtering
- Aggregating an unknown or non-numeric column (field names are case-sensitive)
- A matching row where the aggregated field is missing or not a number
- ...

### Goals

- Correctness: the output must match the expected result of the query.
- Speed: phase 2 should return the result as fast as you can make it.

#### Reference sandbox

Your solution must work in the following sandbox, for all phases:

```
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
    --ro-bind taxi.json JSON_PATH \
    --[ro-]bind scratch SCRATCH_PATH \
    --ro-bind SOLUTION /solution \
    "$@"
```

Additionally, phase 2 must work within a `cgroup` with the following knobs configured:

```
echo 32M > /sys/fs/cgroup/CGROUP/memory.max
echo 0 > /sys/fs/cgroup/CGROUP/memory.swap.max
```

The `run.sh` and `sandbox.sh` scripts are provided for reference only. They let you check your solution against the constraints above. They require Linux and a specific environment:

- `bwrap`, `hyperfine`, `cgcreate` and `cgexec` (from libcgroup) installed,
- cgroup v2 with the memory controller delegated to your user,
- `sudo` access, to mount the scratch filesystem image and create the cgroup,
- `taxi.json` in the parent directory and the solution binary at `../target/release/solution` (yes I used Rust btw to create this).

Modify as necessary.

