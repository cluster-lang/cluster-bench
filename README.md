# `cluster-bench` — Universal CLI & HTTP Micro-Benchmark Runner

`cluster-bench` is a **116 KB** zero-dependency native CLI tool written in pure **Cluster** (`cl`) that combines **`hyperfine`** (CLI benchmarking) + **`wrk`** (HTTP benchmarking) in one binary:

- **Nanosecond Monotonic Timing (`sys_mono_ns`)**: Sub-millisecond accuracy unaffected by NTP clock drift.
- **CLI Benchmarking + `--wakeup` Isolation**: Runs N warmups + M timed iterations across multiple commands, isolates cold-start wake-up time, and shows relative speedup (`1.0x fastest` vs `Nx slower`).
- **Stdout Parity Verification (`--check-parity`)**: Automatically fails (exit `1`) if an optimized command produces different stdout than the baseline.
- **HTTP/1.1 Endpoint Benchmarking**: Supports persistent Keep-Alive or `--fresh` TCP connections, measuring `req/s`, throughput, status failures, and `min`/`avg`/`p50`/`p95`/`p99`/`max` latency.
- **CI Regression Gates & Reports**: `--max-avg-ms <N>` fails CI on performance regressions; outputs terminal tables, `--md` Markdown tables, `--json`, and standalone `--html` reports.

---

## Quick Usage

```bash
# Compare two CLI tools with wake-up isolation, parity check, and Markdown output
cluster-bench -w 2 -r 10 --wakeup "./bin/app --version" --wakeup "python3 -c pass" --check-parity --md "./bin/app in.txt" "python3 app.py in.txt"

# Benchmark an HTTP endpoint (200 Keep-Alive requests)
cluster-bench -n 200 http://127.0.0.1:8080/api/health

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
