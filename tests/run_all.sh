#!/usr/bin/env bash
set -u

BIN="./bin/cluster-bench"
TMP="tests/tmp_out"
rm -rf "$TMP"
mkdir -p "$TMP"

pass=0
fail=0

assert_eq() {
    local desc="$1" got="$2" exp="$3"
    if [ "$got" = "$exp" ]; then
        echo "  [PASS] $desc"
        pass=$((pass + 1))
    else
        echo "  [FAIL] $desc: expected '$exp', got '$got'"
        fail=$((fail + 1))
    fi
}

assert_contains() {
    local desc="$1" hay="$2" needle="$3"
    if echo "$hay" | grep -qF -- "$needle"; then
        echo "  [PASS] $desc"
        pass=$((pass + 1))
    else
        echo "  [FAIL] $desc: missing '$needle'"
        fail=$((fail + 1))
    fi
}

echo "=== 1. CLI Version & Help ==="
v_out=$($BIN --version)
assert_contains "version output" "$v_out" "cluster-bench v2.0.0"
$BIN --help >/dev/null
assert_eq "help exit 0" "$?" "0"

echo "=== 2. CLI Benchmark + Wake-up + Parity + Reports ==="
out_cli=$($BIN --color never -w 1 -r 5 --wakeup "true" --wakeup "python3 -c pass" --check-parity --html "$TMP/bench.html" "echo hello" "python3 -c 'print(\"hello\")'")
assert_eq "matching parity exit 0" "$?" "0"
assert_contains "bench 1 shown" "$out_cli" "Benchmark #1 [cli]: echo hello"
assert_contains "bench 2 shown" "$out_cli" "Benchmark #2 [cli]: python3"
assert_contains "wakeup shown" "$out_cli" "Wake-Up Overhead:"
assert_contains "parity MATCH" "$out_cli" "Stdout Parity: MATCH"
assert_eq "html report created" "$(test -s "$TMP/bench.html" && echo yes || echo no)" "yes"

$BIN -q -w 0 -r 2 --check-parity "echo a" "echo b" >/dev/null 2>&1
assert_eq "parity mismatch exit 1" "$?" "1"

md_out=$($BIN --md -w 1 -r 3 "true")
assert_contains "markdown table" "$md_out" "| Target | Runs | Min | Avg | p95 | p99 | Wake-Up | Rate |"

j_out=$($BIN --json -w 1 -r 3 "true")
assert_contains "json results" "$j_out" "\"results\":[{\"kind\":\"cli\""

echo "=== 3. HTTP Endpoint Benchmark ==="
echo "ok" > "$TMP/index.html"
python3 -m http.server 18991 --directory "$TMP" >/dev/null 2>&1 &
SRV_PID=$!
sleep 0.4
http_out=$($BIN --color never --fresh -n 20 "http://127.0.0.1:18991/")
rc_h=$?
kill "$SRV_PID" 2>/dev/null || true
wait "$SRV_PID" 2>/dev/null || true
assert_eq "http bench exit 0" "$rc_h" "0"
assert_contains "http kind" "$http_out" "Benchmark #1 [http]:"
assert_contains "http rps" "$http_out" "req/s"
assert_contains "http 0 failures" "$http_out" "Failures: 0"

echo "=== 4. CI Regression Budget Gate (--max-avg-ms) ==="
$BIN -q -w 0 -r 2 --max-avg-ms 5 "sleep 0.02" >/dev/null 2>&1
assert_eq "budget exceeded exit 1" "$?" "1"

echo "=== 5. Parameter Sweep, --prepare/--cleanup, --csv & Concurrent HTTP ==="
sw_out=$($BIN --color never -w 0 -r 2 --prepare "touch $TMP/prep_ok" --param msg "one,two" --csv "echo {msg}")
assert_eq "param sweep exit 0" "$?" "0"
assert_eq "prepare hook ran" "$(test -f "$TMP/prep_ok" && echo yes || echo no)" "yes"
assert_contains "csv header" "$sw_out" "kind,label,runs,failures,min_ms,avg_ms,stddev_ms"
assert_contains "param one" "$sw_out" "echo one"
assert_contains "param two" "$sw_out" "echo two"

echo "========================================"
echo "PASSED: $pass  FAILED: $fail"
if [ "$fail" -ne 0 ]; then
    exit 1
fi
echo "ALL CLUSTER-BENCH TESTS PASSED!"
