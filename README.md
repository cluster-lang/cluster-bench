# `cluster-bench` — Universal CLI & HTTP Micro-Benchmark Runner

> **Status:** This project is under active development — new features will be continuously added over time, and it is **ready for testing and real-world use**.

`cluster-bench` v2.0.0 is a **152 KB** zero-dependency native CLI tool written in pure **Cluster** (`cl`) that combines **`hyperfine`** (CLI benchmarking) + **`wrk`** (HTTP benchmarking) in one binary:

- **Statistical Rigor**: Reports `min`, `avg ± stddev`, `p50` (median), `p95`, `p99`, `max`, and outlier counts (`>2×` median) using nanosecond monotonic timing (`sys_mono_ns`).
- **CLI Benchmarking + Parameter Sweeps (`--param`)**: Runs N warmups + M iterations, `--prepare` / `--cleanup` hooks, `--wakeup` cold-start isolation, `--param N 10,50,100` sweeps, and `--check-parity` stdout verification.
- **HTTP/1.1 Benchmarking (`-c`, `-X`, `-H`, `-d`)**: Supports concurrent Keep-Alive sockets (`-c 1..64`), custom methods (`POST`/`PUT`), headers, request bodies, and `--fresh` connections.
- **CI Regression Gates & Reports**: `--max-avg-ms <N>` fails CI on regressions; outputs terminal tables, `--md` Markdown, `--csv`, `--json`, and standalone `--html` reports.

---

## Quick Usage

```bash
# Compare two CLI tools with wake-up isolation, parity check, and Markdown output
cluster-bench -w 2 -r 10 --wakeup "./bin/app --version" --wakeup "python3 -c pass" --check-parity --md "./bin/app in.txt" "python3 app.py in.txt"

# Benchmark a POST API endpoint with 8 concurrent sockets & CSV export
cluster-bench -n 500 -c 8 -X POST -H "Content-Type: application/json" -d '{"ok":true}' --csv http://127.0.0.1:8080/api

# Parameter sweep across input sizes
cluster-bench --param n "100,1000,5000" --md "./bin/app --size {n}"

# Enforce a 15ms latency budget in CI
cluster-bench -r 20 --max-avg-ms 15 "./bin/my-cli test"
```

---

## Building & Testing

```bash
# Build native Linux binary
cl build --llvm -O2 src/main.cl -o bin/cluster-bench

# Run full test suite (16 assertions)
bash tests/run_all.sh
```

Cross-platform artifacts:
- Linux (`x86_64`): `bin/cluster-bench` (`116 KB`)
- Windows (`x86_64`): `bin/cluster-bench.exe` (`142 KB`)
- macOS (`arm64`): `dist/darwin-arm64/cluster-bench.o` (`107 KB`)

---

## License

Non-Commercial License — Copyright (c) 2026 `zk-mohammad` (`zk-mohammad@proton.me`). See [LICENSE](LICENSE).
