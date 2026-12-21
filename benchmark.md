# `cluster-bench` Benchmark & Feature Comparison

Measured on Linux (`x86_64`) comparing `cluster-bench v2.0.0` (`bin/cluster-bench`, **152 KB** native LLVM `-O2` binary, zero dependencies) against Python 3, `hyperfine` (Rust), and `wrk` (C).

---

## 1. Cold-Start / Wake-Up Overhead + Combined Total Time

| Workload | Tool | Wake-Up (min / avg) | Task Time (avg) | **Combined Total (Wake-Up + Task)** | Binary / Runtime Size |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **Cold Start (`--version` / `pass`)** | **`cluster-bench` (Cluster)** | **0.31 ms / 0.38 ms** | — | **0.38 ms** | **116 KB (0 deps)** |
| Cold Start | `python3` | 6.88 ms / 8.23 ms | — | 8.23 ms | ~50+ MB runtime |
| **6-Iteration CLI Benchmark (`true`)** | **`cluster-bench`** | 0.38 ms | 3.85 ms | **4.23 ms** | **116 KB** |
| 6-Iteration CLI Benchmark (`true`) | `python3` (`subprocess`) | 8.23 ms | 16.87 ms | 25.10 ms | Python 3 |

> **Summary:** `cluster-bench` wakes up **~21.6× faster** than Python 3 (`0.38 ms` vs `8.23 ms`) and orchestrates CLI benchmarks **~5.9× faster** end-to-end (`4.23 ms` vs `25.10 ms`), with nanosecond monotonic timing (`sys_mono_ns`).

---

## 2. Direct Feature Comparison

| Feature | `cluster-bench` | `hyperfine` (Rust) | `wrk` (C) | Python Bench Scripts |
| :--- | :---: | :---: | :---: | :---: |
| **CLI Command Warmup + N-Run Benchmarking** | ✅ | ✅ | ❌ | ⚠️ |
| **HTTP Endpoint Benchmarking (`-c` Concurrency, `-X`, `-H`, `-d`, Keep-Alive/`--fresh`)** | ✅ | ❌ | ✅ | ⚠️ |
| **Wake-Up Overhead Isolation (`--wakeup`)** | ✅ | ❌ | ❌ | ⚠️ |
| **Parameter Sweep (`--param`) & `--prepare`/`--cleanup` Hooks** | ✅ | ✅ | ❌ | ⚠️ |
| **Stddev (`± σ`), Outlier Detection & `p50`/`p95`/`p99`** | ✅ | ✅ | ✅ | ⚠️ |
| **Stdout Parity Verification (`--check-parity`)** | ✅ | ❌ | ❌ | ⚠️ |
| **CI Regression Budget Gate (`--max-avg-ms`)** | ✅ | ❌ | ❌ | ⚠️ |
| **Markdown (`--md`), `--csv`, `--json`, & `--html` Reports** | ✅ | ✅ (no `--html`) | ❌ | ⚠️ |
| **Single Zero-Dependency Tiny Binary** | ✅ (**152 KB**) | ❌ (~3+ MB) | ❌ (LuaJIT/OpenSSL) | ❌ (Python runtime) |
