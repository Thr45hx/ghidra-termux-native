#!/data/data/com.termux/files/usr/bin/bash
# Compile a tiny C program, import + analyze it headless, and decompile main() with the arm64 decompiler.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cat > "$T/hello.c" <<C
#include <stdio.h>
int add(int a, int b) { return a * 3 + b; }
int main(int argc, char **argv) { printf("%d\n", add(argc, 7)); return 0; }
C
clang -O1 -o "$T/hello" "$T/hello.c"; mkdir -p "$T/proj"
ghidra-headless "$T/proj" selftest -import "$T/hello" -scriptPath "$HERE/scripts" -postScript DecompileFunc.java main add > "$T/log" 2>&1 || { tail -30 "$T/log"; exit 1; }
sed -n '/=== /,/^}/p' "$T/log"
grep -q '=== main' "$T/log" && grep -q '=== add' "$T/log" && echo "SELFTEST OK" || { echo "SELFTEST FAILED"; tail -30 "$T/log"; exit 1; }
