import std.strbuf
import std.fmath

model BenchOpts:
    warmups: int
    runs: int
    http_reqs: int
    http_conc: int
    http_method: string
    http_headers: vector[string]
    http_body: string
    keep_alive: int
    check_parity: int
    wakeup_cmds: vector[string]
    prepare_cmd: string
    cleanup_cmd: string
    param_name: string
    param_vals: vector[string]
    max_avg_ms: int
    json_out: int
    md_out: int
    csv_out: int
    html_path: string
    color: int
    quiet: int

model BenchResult:
    kind: string
    label: string
    runs: int
    failures: int
    min_us: int
    avg_us: int
    stddev_us: int
    p50_us: int
    p95_us: int
    p99_us: int
    max_us: int
    outliers: int
    wakeup_us: int
    rps_x10: int
    bytes_total: int
    parity_ok: int
    stdout_sample: string

fn bn_default_opts() -> BenchOpts:
    return BenchOpts(3, 15, 100, 1, "GET", vector[string](), "", 1, 0, vector[string](), "", "", "", vector[string](), -1, 0, 0, 0, "", 1, 0)

fn bn_starts_with(s: string, pre: string) -> int:
    ns := len(s)
    np := len(pre)
    if np > ns:
        return 0
    i := 0
    while i < np:
        if byte_at(s, i) != byte_at(pre, i):
            return 0
        i = i + 1
    return 1

fn bn_find_from(hay: string, needle: string, start: int) -> int:
    nh := len(hay)
    nn := len(needle)
    if nn == 0 or start < 0 or start + nn > nh:
        return -1
    i := start
    while i <= nh - nn:
        ok := 1
        j := 0
        while j < nn:
            if byte_at(hay, i + j) != byte_at(needle, j):
                ok = 0
                break
            j = j + 1
        if ok == 1:
            return i
        i = i + 1
    return -1

fn bn_trim(s: string) -> string:
    n := len(s)
    a := 0
    while a < n:
        c := byte_at(s, a) & 255
        if c != 32 and c != 9 and c != 13 and c != 10:
            break
        a = a + 1
    b := n
    while b > a:
        c2 := byte_at(s, b - 1) & 255
        if c2 != 32 and c2 != 9 and c2 != 13 and c2 != 10:
            break
        b = b - 1
    if a == 0 and b == n:
        return s
    sb := strbuf_new(b - a + 2)
    i := a
    while i < b:
        strbuf_push_char(&sb, byte_at(s, i) & 255)
        i = i + 1
    return strbuf_take(&sb)

fn bn_fmt_us(us: int) -> string:
    if us < 0:
        return "0.00 ms"
    x100 := us / 10
    w := x100 / 100
    d := x100 % 100
    ds := str(d)
    if d < 10:
        ds = "0" + ds
    return str(w) + "." + ds + " ms"

fn bn_ansi(color: int, code: string) -> string:
    if color == 0:
        return ""
    sb := strbuf_new(16)
    strbuf_push_char(&sb, 27)
    strbuf_push_char(&sb, 91)
    strbuf_push(&sb, code)
    strbuf_push_char(&sb, 109)
    return strbuf_take(&sb)

fn bn_html_escape(s: string) -> string:
    n := len(s)
    sb := strbuf_new(n + 16)
    i := 0
    while i < n:
        c := byte_at(s, i) & 255
        if c == 38: strbuf_push(&sb, "&amp;")
        elif c == 60: strbuf_push(&sb, "&lt;")
        elif c == 62: strbuf_push(&sb, "&gt;")
        elif c == 34: strbuf_push(&sb, "&quot;")
        else: strbuf_push_char(&sb, c)
        i = i + 1
    return strbuf_take(&sb)

fn bn_json_escape(s: string) -> string:
    n := len(s)
    sb := strbuf_new(n + 16)
    strbuf_push_char(&sb, 34)
    i := 0
    while i < n:
        c := byte_at(s, i) & 255
        if c == 34: strbuf_push(&sb, "\\\"")
        elif c == 92: strbuf_push(&sb, "\\\\")
        elif c == 10: strbuf_push(&sb, "\\n")
        elif c == 13: strbuf_push(&sb, "\\r")
        elif c == 9: strbuf_push(&sb, "\\t")
        elif c < 32: strbuf_push(&sb, " ")
        else: strbuf_push_char(&sb, c)
        i = i + 1
    strbuf_push_char(&sb, 34)
    return strbuf_take(&sb)

fn bn_qsort(&a: vector[int], lo: int, hi: int):
    if lo >= hi:
        return
    piv := a[(lo + hi) / 2]
    i := lo
    j := hi
    while i <= j:
        while a[i] < piv: i = i + 1
        while a[j] > piv: j = j - 1
        if i <= j:
            tmp := a[i]
            a[i] = a[j]
            a[j] = tmp
            i = i + 1
            j = j - 1
    if lo < j: bn_qsort(&a, lo, j)
    if i < hi: bn_qsort(&a, i, hi)

fn bn_replace(s: string, old: string, rep: string) -> string:
    ns := len(s)
    no := len(old)
    if no == 0 or no > ns:
        return s
    sb := strbuf_new(ns + 16)
    i := 0
    while i < ns:
        if i <= ns - no:
            ok := 1
            j := 0
            while j < no:
                if byte_at(s, i + j) != byte_at(old, j):
                    ok = 0
                    break
                j = j + 1
            if ok == 1:
                strbuf_push(&sb, rep)
                i = i + no
                continue
        strbuf_push_char(&sb, byte_at(s, i) & 255)
        i = i + 1
    return strbuf_take(&sb)

fn bn_split_csv_list(s: string) -> vector[string]:
    out := vector[string]()
    sb := strbuf_new(32)
    i := 0
    while i < len(s):
        c := byte_at(s, i) & 255
        if c == 44:
            out.push(bn_trim(strbuf_finish(&sb)))
            strbuf_clear(&sb)
        else:
            strbuf_push_char(&sb, c)
        i = i + 1
    if sb.len > 0:
        out.push(bn_trim(strbuf_finish(&sb)))
    strbuf_free(&sb)
    return out

fn bn_compute_stats(kind: string, label: string, &samples_us: vector[int], failures: int, wakeup_us: int, total_wall_us: int, bytes_total: int, stdout_sample: string) -> BenchResult:
    n := samples_us.len()
    if n == 0:
        return BenchResult(kind, label, 0, failures, 0, 0, 0, 0, 0, 0, 0, 0, wakeup_us, 0, bytes_total, 1, stdout_sample)
    sum_us := 0
    i := 0
    while i < n:
        sum_us = sum_us + samples_us[i]
        i = i + 1
    bn_qsort(&samples_us, 0, n - 1)
    min_u := samples_us[0]
    max_u := samples_us[n - 1]
    avg_u := sum_us / n
    p50_u := samples_us[(n * 50) / 100]
    i95 := (n * 95) / 100
    if i95 >= n: i95 = n - 1
    p95_u := samples_us[i95]
    i99 := (n * 99) / 100
    if i99 >= n: i99 = n - 1
    p99_u := samples_us[i99]

    // Stddev & outlier count (> 2 * p50)
    var_sum := 0.0
    outliers := 0
    i = 0
    while i < n:
        d := to_float(samples_us[i] - avg_u)
        var_sum = var_sum + d * d
        if p50_u > 0 and samples_us[i] > p50_u * 2:
            outliers = outliers + 1
        i = i + 1
    std_u := 0
    if n > 1:
        std_u = to_int(sqrt(var_sum / to_float(n)))

    rps10 := 0
    if total_wall_us > 0:
        rps10 = (n * 10000000) / total_wall_us
    return BenchResult(kind, label, n, failures, min_u, avg_u, std_u, p50_u, p95_u, p99_u, max_u, outliers, wakeup_us, rps10, bytes_total, 1, stdout_sample)
