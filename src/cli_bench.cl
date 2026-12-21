import std.sysutil
import bench_util

fn _measure_avg_us(cmd: string, runs: int) -> int:
    if len(cmd) == 0 or runs <= 0:
        return 0
    quiet_cmd := cmd + " >/dev/null 2>&1"
    sum_us := 0
    i := 0
    while i < runs:
        t0 := sys_mono_ns()
        sys_run(quiet_cmd)
        dt := (sys_mono_ns() - t0) / 1000
        if dt < 1: dt = 1
        sum_us = sum_us + dt
        i = i + 1
    return sum_us / runs

fn run_cli_benchmark(cmd: string, wakeup_cmd: string, opts: BenchOpts) -> BenchResult:
    if len(opts.prepare_cmd) > 0:
        sys_run(opts.prepare_cmd + " >/dev/null 2>&1")
    quiet_cmd := cmd + " >/dev/null 2>&1"
    w := 0
    while w < opts.warmups:
        sys_run(quiet_cmd)
        w = w + 1

    wake_us := 0
    if len(wakeup_cmd) > 0:
        wake_us = _measure_avg_us(wakeup_cmd, 10)

    samples := vector[int]()
    failures := 0
    t_wall0 := sys_mono_ns()
    r := 0
    while r < opts.runs:
        t0 := sys_mono_ns()
        rc := sys_run(quiet_cmd)
        dt := (sys_mono_ns() - t0) / 1000
        if dt < 1: dt = 1
        samples.push(dt)
        if rc != 0:
            failures = failures + 1
        r = r + 1
    wall_us := (sys_mono_ns() - t_wall0) / 1000

    out_sample := ""
    if opts.check_parity == 1:
        out_sample = sys_exec_capture(cmd)

    if len(opts.cleanup_cmd) > 0:
        sys_run(opts.cleanup_cmd + " >/dev/null 2>&1")

    return bn_compute_stats("cli", cmd, &samples, failures, wake_us, wall_us, 0, out_sample)
