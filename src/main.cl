import bench_util
import cli_bench
import http_bench
import bench_report
import std.sysutil

fn _print_version():
    println("cluster-bench v2.0.0 (Pure Cluster CLI & HTTP Micro-Benchmark Runner)")

fn _print_help():
    println("cluster-bench v2.0.0 - Universal CLI & HTTP Micro-Benchmark Runner (hyperfine + wrk)")
    println("")
    println("Usage:")
    println("  cluster-bench [options] <cmd_or_http_url> [cmd2 ...]")
    println("")
    println("Options:")
    println("  -w, --warmup <N>       Warmup runs per CLI command (default: 3)")
    println("  -r, --runs <M>         Timed CLI runs per command (default: 15)")
    println("  -n, --requests <N>     Total HTTP requests when target is http://... (default: 100)")
    println("  -c, --concurrency <N>  Concurrent HTTP keep-alive sockets (default: 1)")
    println("  -X, --method <VERB>    HTTP method (default: GET)")
    println("  -H, --header <K: V>    HTTP request header (repeatable)")
    println("  -d, --data <BODY>      HTTP request body")
    println("      --fresh            Close TCP socket after each HTTP request (default: keep-alive)")
    println("      --wakeup <cmd>     Measure wake-up overhead for each target (repeatable)")
    println("      --prepare <cmd>    Setup command to run before each target")
    println("      --cleanup <cmd>    Cleanup command to run after each target")
    println("      --param <K> <V,..> Parameter sweep (substitutes <K> placeholder in command)")
    println("      --check-parity     Verify stdout matches across all compared CLI commands")
    println("      --max-avg-ms <N>   Exit 1 if any target avg exceeds N ms (CI regression gate)")
    println("      --md               Output Markdown summary table")
    println("      --csv              Output CSV summary table")
    println("      --json             Output machine-readable JSON")
    println("      --html <file>      Write standalone HTML report")
    println("      --color <always|never>")
    println("  -q, --quiet            Exit code only (0=ok, 1=parity/budget fail, 2=err)")
    println("  -v, --version          Print version")
    println("  -h, --help             Show help")

fn main() -> int:
    argc := sys_argc()
    opts := bn_default_opts()
    targets := vector[string]()

    i := 0
    while i < argc:
        a := sys_arg(i)
        if a == "-h" or a == "--help":
            _print_help()
            return 0
        elif a == "-v" or a == "--version":
            _print_version()
            return 0
        elif (a == "-w" or a == "--warmup") and i + 1 < argc:
            i = i + 1
            opts.warmups = to_int(sys_arg(i))
        elif (a == "-r" or a == "--runs") and i + 1 < argc:
            i = i + 1
            opts.runs = to_int(sys_arg(i))
        elif (a == "-n" or a == "--requests") and i + 1 < argc:
            i = i + 1
            opts.http_reqs = to_int(sys_arg(i))
        elif (a == "-c" or a == "--concurrency") and i + 1 < argc:
            i = i + 1
            opts.http_conc = to_int(sys_arg(i))
        elif (a == "-X" or a == "--method") and i + 1 < argc:
            i = i + 1
            opts.http_method = sys_arg(i)
        elif (a == "-H" or a == "--header") and i + 1 < argc:
            i = i + 1
            opts.http_headers.push(sys_arg(i))
        elif (a == "-d" or a == "--data") and i + 1 < argc:
            i = i + 1
            opts.http_body = sys_arg(i)
        elif a == "--fresh":
            opts.keep_alive = 0
        elif a == "--wakeup" and i + 1 < argc:
            i = i + 1
            opts.wakeup_cmds.push(sys_arg(i))
        elif a == "--prepare" and i + 1 < argc:
            i = i + 1
            opts.prepare_cmd = sys_arg(i)
        elif a == "--cleanup" and i + 1 < argc:
            i = i + 1
            opts.cleanup_cmd = sys_arg(i)
        elif a == "--param" and i + 2 < argc:
            i = i + 1
            opts.param_name = sys_arg(i)
            i = i + 1
            opts.param_vals = bn_split_csv_list(sys_arg(i))
        elif a == "--check-parity":
            opts.check_parity = 1
        elif a == "--max-avg-ms" and i + 1 < argc:
            i = i + 1
            opts.max_avg_ms = to_int(sys_arg(i))
        elif a == "--md":
            opts.md_out = 1
        elif a == "--csv":
            opts.csv_out = 1
        elif a == "--json":
            opts.json_out = 1
        elif a == "--html" and i + 1 < argc:
            i = i + 1
            opts.html_path = sys_arg(i)
        elif a == "--color" and i + 1 < argc:
            i = i + 1
            if sys_arg(i) == "never": opts.color = 0
            else: opts.color = 1
        elif a == "-q" or a == "--quiet":
            opts.quiet = 1
        else:
            targets.push(a)
        i = i + 1

    if targets.len() == 0:
        println("cluster-bench v1.0.0 - Interactive Mode")
        t := bn_trim(input("Command or http:// URL to benchmark: "))
        if len(t) == 0:
            _print_help()
            return 2
        targets.push(t)

    results := vector[BenchResult]()
    if len(opts.param_name) > 0 and opts.param_vals.len() > 0 and targets.len() > 0:
        base_cmd := targets[0]
        ph := "{" + opts.param_name + "}"
        pi2 := 0
        while pi2 < opts.param_vals.len():
            expanded := bn_replace(base_cmd, ph, opts.param_vals[pi2])
            if bn_starts_with(expanded, "http://") == 1:
                results.push(run_http_benchmark(expanded, opts))
            else:
                results.push(run_cli_benchmark(expanded, "", opts))
            pi2 = pi2 + 1
    else:
        ti := 0
        while ti < targets.len():
            tgt := targets[ti]
            if bn_starts_with(tgt, "http://") == 1:
                results.push(run_http_benchmark(tgt, opts))
            else:
                wk := ""
                if ti < opts.wakeup_cmds.len():
                    wk = opts.wakeup_cmds[ti]
                results.push(run_cli_benchmark(tgt, wk, opts))
            ti = ti + 1

    exit_rc := 0
    if opts.check_parity == 1 and results.len() > 1:
        base_out := results[0].stdout_sample
        pi := 1
        while pi < results.len():
            if results[pi].stdout_sample != base_out:
                results[pi].parity_ok = 0
                exit_rc = 1
            pi = pi + 1

    if opts.max_avg_ms >= 0:
        mi := 0
        while mi < results.len():
            if results[mi].avg_us > opts.max_avg_ms * 1000:
                exit_rc = 1
            mi = mi + 1

    if len(opts.html_path) > 0:
        write_html_bench_report(opts.html_path, &results)

    if opts.quiet == 0:
        if opts.json_out == 1:
            println(format_json_bench(&results))
        elif opts.csv_out == 1:
            print(format_csv_bench(&results))
        elif opts.md_out == 1:
            print(format_markdown_bench(&results))
        else:
            print(format_terminal_bench(&results, opts))

    return exit_rc
