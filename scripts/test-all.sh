#!/usr/bin/env bash
set -euo pipefail

# test-all.sh -- build + run the shravan test suite.
#
#   ./scripts/test-all.sh                      x86_64 Linux
#   ./scripts/test-all.sh --win                ... and Windows, under wine
#   ./scripts/test-all.sh --aarch64            ... and aarch64 Linux, under qemu (three minutes)
#   ./scripts/test-all.sh --win --aarch64      all three: the gate of a release
#
# src/main.cyr -> build/shravan runs every assertion: core codecs, interop
# fixtures, Opus decode, the CELT encoder and the SILK golden vectors. Until
# 2.9.3 the suite was split across three binaries for a ~3.15 MB code buffer
# that has been a growable 64 MiB region since Cyrius 6.4.49.
#
# Exits non-zero if a build fails, a build names an undefined function, any
# assertion fails, the summary is missing (wine can lose a program's output and
# still answer 0), or the emulator asked for is not there.

cd "$(dirname "$0")/.."

WIN=0
ARM=0
for arg in "$@"; do
    case "$arg" in
        --win) WIN=1 ;;
        --aarch64) ARM=1 ;;
        *) echo "usage: $0 [--win] [--aarch64]"; exit 2 ;;
    esac
done

CYRB="${CYRB:-}"
if [ -z "$CYRB" ]; then
    if command -v cyrius >/dev/null 2>&1; then CYRB=cyrius
    elif [ -x "$HOME/.cyrius/bin/cyrius" ]; then CYRB="$HOME/.cyrius/bin/cyrius"
    elif [ -x "./build/cyrius" ]; then CYRB="./build/cyrius"
    else echo "ERROR: cyrius not found"; exit 1; fi
fi

mkdir -p build
FAIL=0

# suite <name> <output> <build flag or ""> <runner or "">
suite() {
    local name="$1" out="$2" flag="$3" run="$4" log="$2.log"
    echo "=== $name: building src/main.cyr -> $out ==="
    rm -f "$out"
    if ! "$CYRB" build ${flag:+"$flag"} src/main.cyr "$out" 2>&1 | tee "$log"; then
        echo "BUILD FAILED ($name)"; FAIL=1; return 0
    fi
    # The compiler goes on when no reachable code calls it; a consumer may.
    if grep -q "undefined function" "$log"; then
        echo "UNDEFINED FUNCTION ($name)"; FAIL=1; return 0
    fi
    echo "=== $name: running $out ==="
    # Not through a pipe: wine leaves a server behind that would hold it open.
    if ! ${run:+"$run"} "./$out" > "$log" 2>&1; then FAIL=1; echo "TESTS FAILED ($name)"; fi
    tr -d '\r' < "$log"
    if ! tr -d '\r' < "$log" | grep -qE '^shravan tests: [1-9][0-9]* passed, 0 failed'; then
        echo "TESTS FAILED OR NO RESULT ($name)"; FAIL=1
    fi
    rm -f "$log"
}

suite "x86_64 Linux" build/shravan "" ""

if [ "$ARM" = 1 ]; then
    command -v qemu-aarch64 >/dev/null 2>&1 || { echo "ERROR: qemu-aarch64 not found"; exit 1; }
    suite "aarch64 Linux (qemu)" build/shravan-aarch64 --aarch64 qemu-aarch64
fi

if [ "$WIN" = 1 ]; then
    command -v wine >/dev/null 2>&1 || { echo "ERROR: wine not found"; exit 1; }
    # A Wine of its own, unless WINEPREFIX names one. Distributions keep the server
    # outside of the PATH (Ubuntu 24.04: /usr/lib/wine/wineserver64).
    export WINEDEBUG="${WINEDEBUG:--all}"
    if [ -z "${WINEPREFIX:-}" ]; then
        export WINEPREFIX="$PWD/build/wine"
        mkdir -p "$WINEPREFIX"
        SERVER=$(command -v wineserver || find /usr/lib /usr/lib64 /usr/libexec /opt -name 'wineserver*' -type f -perm -u+x 2>/dev/null | sort | head -1)
        if [ -n "$SERVER" ]; then trap '"$SERVER" -k || true' EXIT; fi
        [ -f "$WINEPREFIX/system.reg" ] || wine wineboot -i >/dev/null 2>&1 || true
    fi
    suite "Windows (wine)" build/shravan.exe --win wine
fi

if [ "$FAIL" -ne 0 ]; then
    echo "test-all: FAILURES present"
    exit 1
fi
echo "test-all: all tests passed"
