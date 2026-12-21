import std.net
import std.strbuf
import std.sysutil
import bench_util

model HttpTarget:
    ok: int
    host: string
    port: int
    path: string

fn _hb_parse_url(url: string) -> HttpTarget:
    if bn_starts_with(url, "http://") == 0:
        return HttpTarget(0, "", 0, "/")
    rest := substring(url, 7, len(url) - 7)
    slash := bn_find_from(rest, "/", 0)
    host_port := rest
    path := "/"
    if slash >= 0:
        host_port = substring(rest, 0, slash)
        path = substring(rest, slash, len(rest) - slash)
    col := bn_find_from(host_port, ":", 0)
    host := host_port
    port := 80
    if col > 0:
        host = substring(host_port, 0, col)
        port = to_int(substring(host_port, col + 1, len(host_port) - col - 1))
    if port <= 0:
        port = 80
    return HttpTarget(1, host, port, path)

fn run_http_benchmark(url: string, opts: BenchOpts) -> BenchResult:
    tgt := _hb_parse_url(url)
    if tgt.ok == 0:
        empty := vector[int]()
        return bn_compute_stats("http", url, &empty, opts.http_reqs, 0, 1, 0, "")

    conn_hdr := "Connection: close\r\n"
    if opts.keep_alive == 1:
        conn_hdr = "Connection: keep-alive\r\n"

    req_sb := strbuf_new(512)
    strbuf_push(&req_sb, opts.http_method + " " + tgt.path + " HTTP/1.1\r\nHost: " + tgt.host + "\r\n" + conn_hdr)
    hi := 0
    while hi < opts.http_headers.len():
        strbuf_push(&req_sb, opts.http_headers[hi] + "\r\n")
        hi = hi + 1
    if len(opts.http_body) > 0:
        strbuf_push(&req_sb, "Content-Length: " + str(len(opts.http_body)) + "\r\n")
    strbuf_push(&req_sb, "\r\n")
    if len(opts.http_body) > 0:
        strbuf_push(&req_sb, opts.http_body)
    req := strbuf_take(&req_sb)

    conc := opts.http_conc
    if conc < 1: conc = 1
    if conc > 64: conc = 64

    fds := vector[int]()
    ci := 0
    while ci < conc:
        fds.push(-1)
        ci = ci + 1

    samples := vector[int]()
    failures := 0
    total_bytes := 0

    // Warmup 3 requests
    w := 0
    while w < 3:
        wfd := tcp_connect(tgt.host, tgt.port)
        if wfd >= 0:
            tcp_write(wfd, req)
            tcp_read(wfd, 8192)
            tcp_close(wfd)
        w = w + 1

    t_wall0 := sys_mono_ns()
    i := 0
    while i < opts.http_reqs:
        slot := i % conc
        fd := fds[slot]
        t0 := sys_mono_ns()
        if opts.keep_alive == 0 or fd < 0:
            fd = tcp_connect(tgt.host, tgt.port)
        if fd < 0:
            failures = failures + 1
        else:
            wr := tcp_write(fd, req)
            if wr <= 0:
                tcp_close(fd)
                fd = tcp_connect(tgt.host, tgt.port)
                if fd >= 0:
                    wr = tcp_write(fd, req)
            if wr <= 0:
                failures = failures + 1
                if fd >= 0:
                    tcp_close(fd)
                    fd = -1
            else:
                resp := tcp_read(fd, 65536)
                if len(resp) == 0:
                    failures = failures + 1
                    tcp_close(fd)
                    fd = -1
                else:
                    total_bytes = total_bytes + len(resp)
                    if bn_starts_with(resp, "HTTP/1.1 5") == 1 or bn_starts_with(resp, "HTTP/1.0 5") == 1:
                        failures = failures + 1
                if opts.keep_alive == 0 and fd >= 0:
                    tcp_close(fd)
                    fd = -1
        fds[slot] = fd
        dt := (sys_mono_ns() - t0) / 1000
        if dt < 1: dt = 1
        samples.push(dt)
        i = i + 1

    ci = 0
    while ci < conc:
        if fds[ci] >= 0:
            tcp_close(fds[ci])
        ci = ci + 1
    wall_us := (sys_mono_ns() - t_wall0) / 1000
    return bn_compute_stats("http", opts.http_method + " " + url, &samples, failures, 0, wall_us, total_bytes, "")
