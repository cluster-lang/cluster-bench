import std.strbuf
import std.fs
import bench_util

fn _br_rps_str(rps10: int) -> string:
    return str(rps10 / 10) + "." + str(rps10 % 10) + " req/s"

fn format_terminal_bench(&results: vector[BenchResult], opts: BenchOpts) -> string:
    bold := bn_ansi(opts.color, "1")
    cyan := bn_ansi(opts.color, "36")
    grn := bn_ansi(opts.color, "32")
    ylw := bn_ansi(opts.color, "33")
    red := bn_ansi(opts.color, "31")
    rst := bn_ansi(opts.color, "0")

    sb := strbuf_new(2048)
    best_avg := 0
    i := 0
    while i < results.len():
        if i == 0 or (results[i].avg_us > 0 and results[i].avg_us < best_avg):
            best_avg = results[i].avg_us
        i = i + 1

    i = 0
    while i < results.len():
        r := results[i]
        strbuf_push(&sb, bold + "Benchmark #" + str(i + 1) + " [" + r.kind + "]: " + cyan + r.label + rst + "\n")
        strbuf_push(&sb, "  Runs: " + str(r.runs) + " | Failures: " + str(r.failures))
        if r.kind == "http":
            strbuf_push(&sb, " | Throughput: " + grn + _br_rps_str(r.rps_x10) + rst + " (" + str(r.bytes_total) + " B)")
        strbuf_push(&sb, "\n")
        strbuf_push(&sb, "  Time (min / avg ± stddev / p50 / p95 / p99 / max): " + grn + bn_fmt_us(r.min_us) + rst + " / " + bold + bn_fmt_us(r.avg_us) + " ± " + bn_fmt_us(r.stddev_us) + rst + " / " + bn_fmt_us(r.p50_us) + " / " + bn_fmt_us(r.p95_us) + " / " + bn_fmt_us(r.p99_us) + " / " + bn_fmt_us(r.max_us) + "\n")
        if r.outliers > 0:
            strbuf_push(&sb, "  Outliers (>2x median): " + ylw + str(r.outliers) + rst + "\n")
        if r.wakeup_us > 0:
            task_us := r.avg_us - r.wakeup_us
            if task_us < 0: task_us = 0
            strbuf_push(&sb, "  Wake-Up Overhead: " + ylw + bn_fmt_us(r.wakeup_us) + rst + " | Pure Task: " + bn_fmt_us(task_us) + "\n")
        if results.len() > 1 and best_avg > 0 and r.avg_us > 0:
            ratio_x10 := (r.avg_us * 10) / best_avg
            if r.avg_us == best_avg:
                strbuf_push(&sb, "  Relative: " + grn + "1.0x (fastest)" + rst + "\n")
            else:
                strbuf_push(&sb, "  Relative: " + ylw + str(ratio_x10 / 10) + "." + str(ratio_x10 % 10) + "x slower" + rst + "\n")
        if opts.check_parity == 1:
            if r.parity_ok == 1:
                strbuf_push(&sb, "  Stdout Parity: " + grn + "MATCH" + rst + "\n")
            else:
                strbuf_push(&sb, "  Stdout Parity: " + red + "MISMATCH" + rst + "\n")
        i = i + 1
    return strbuf_take(&sb)

fn format_csv_bench(&results: vector[BenchResult]) -> string:
    sb := strbuf_new(512)
    strbuf_push(&sb, "kind,label,runs,failures,min_ms,avg_ms,stddev_ms,p50_ms,p95_ms,p99_ms,max_ms,wakeup_ms\n")
    i := 0
    while i < results.len():
        r := results[i]
        strbuf_push(&sb, r.kind + ",\"" + r.label + "\"," + str(r.runs) + "," + str(r.failures) + ",")
        strbuf_push(&sb, str(r.min_us / 1000) + "." + str((r.min_us % 1000) / 10) + ",")
        strbuf_push(&sb, str(r.avg_us / 1000) + "." + str((r.avg_us % 1000) / 10) + ",")
        strbuf_push(&sb, str(r.stddev_us / 1000) + "." + str((r.stddev_us % 1000) / 10) + ",")
        strbuf_push(&sb, str(r.p50_us / 1000) + "." + str((r.p50_us % 1000) / 10) + ",")
        strbuf_push(&sb, str(r.p95_us / 1000) + "." + str((r.p95_us % 1000) / 10) + ",")
        strbuf_push(&sb, str(r.p99_us / 1000) + "." + str((r.p99_us % 1000) / 10) + ",")
        strbuf_push(&sb, str(r.max_us / 1000) + "." + str((r.max_us % 1000) / 10) + ",")
        strbuf_push(&sb, str(r.wakeup_us / 1000) + "." + str((r.wakeup_us % 1000) / 10) + "\n")
        i = i + 1
    return strbuf_take(&sb)

fn format_markdown_bench(&results: vector[BenchResult]) -> string:
    sb := strbuf_new(1024)
    strbuf_push(&sb, "| Target | Runs | Min | Avg | p95 | p99 | Wake-Up | Rate |\n")
    strbuf_push(&sb, "| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |\n")
    i := 0
    while i < results.len():
        r := results[i]
        wk := "—"
        if r.wakeup_us > 0:
            wk = bn_fmt_us(r.wakeup_us)
        rt := "—"
        if r.kind == "http":
            rt = _br_rps_str(r.rps_x10)
        strbuf_push(&sb, "| `" + r.label + "` | " + str(r.runs) + " | " + bn_fmt_us(r.min_us) + " | **" + bn_fmt_us(r.avg_us) + "** | " + bn_fmt_us(r.p95_us) + " | " + bn_fmt_us(r.p99_us) + " | " + wk + " | " + rt + " |\n")
        i = i + 1
    return strbuf_take(&sb)

fn format_json_bench(&results: vector[BenchResult]) -> string:
    sb := strbuf_new(1024)
    strbuf_push(&sb, "{\"results\":[")
    i := 0
    while i < results.len():
        if i > 0: strbuf_push(&sb, ",")
        r := results[i]
        strbuf_push(&sb, "{\"kind\":")
        strbuf_push(&sb, bn_json_escape(r.kind))
        strbuf_push(&sb, ",\"label\":")
        strbuf_push(&sb, bn_json_escape(r.label))
        strbuf_push(&sb, ",\"runs\":")
        strbuf_push_int(&sb, r.runs)
        strbuf_push(&sb, ",\"failures\":")
        strbuf_push_int(&sb, r.failures)
        strbuf_push(&sb, ",\"min_us\":")
        strbuf_push_int(&sb, r.min_us)
        strbuf_push(&sb, ",\"avg_us\":")
        strbuf_push_int(&sb, r.avg_us)
        strbuf_push(&sb, ",\"p95_us\":")
        strbuf_push_int(&sb, r.p95_us)
        strbuf_push(&sb, ",\"p99_us\":")
        strbuf_push_int(&sb, r.p99_us)
        strbuf_push(&sb, ",\"wakeup_us\":")
        strbuf_push_int(&sb, r.wakeup_us)
        strbuf_push(&sb, ",\"parity_ok\":")
        if r.parity_ok == 1: strbuf_push(&sb, "true")
        else: strbuf_push(&sb, "false")
        strbuf_push(&sb, "}")
        i = i + 1
    strbuf_push(&sb, "]}")
    return strbuf_take(&sb)

fn write_html_bench_report(out_path: string, &results: vector[BenchResult]) -> int:
    sb := strbuf_new(2048)
    strbuf_push(&sb, "<!DOCTYPE html><html><head><meta charset=\"utf-8\"><title>cluster-bench Report</title><style>")
    strbuf_push(&sb, "body{font-family:system-ui,sans-serif;background:#0d1117;color:#c9d1d9;padding:24px;}")
    strbuf_push(&sb, "table{width:100%;border-collapse:collapse;background:#161b22;border:1px solid #30363d;}")
    strbuf_push(&sb, "th,td{padding:10px 14px;border-bottom:1px solid #21262d;text-align:left;} th{background:#21262d;color:#58a6ff;}</style></head><body>")
    strbuf_push(&sb, "<h2>cluster-bench Report</h2><table><tr><th>Target</th><th>Runs</th><th>Min</th><th>Avg</th><th>p95</th><th>p99</th><th>Wake-Up</th></tr>")
    i := 0
    while i < results.len():
        r := results[i]
        wk := "—"
        if r.wakeup_us > 0: wk = bn_fmt_us(r.wakeup_us)
        strbuf_push(&sb, "<tr><td><code>" + bn_html_escape(r.label) + "</code></td><td>" + str(r.runs) + "</td><td>" + bn_fmt_us(r.min_us) + "</td><td><b>" + bn_fmt_us(r.avg_us) + "</b></td><td>" + bn_fmt_us(r.p95_us) + "</td><td>" + bn_fmt_us(r.p99_us) + "</td><td>" + wk + "</td></tr>")
        i = i + 1
    strbuf_push(&sb, "</table></body></html>")
    return write_text(out_path, strbuf_take(&sb))
