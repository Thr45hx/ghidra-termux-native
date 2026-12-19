#!/data/data/com.termux/files/usr/bin/bash
# ghidra-termux-native: run Ghidra natively on Termux (aarch64), no proot.
# Downloads the OFFICIAL Ghidra release, verifies its SHA-256, builds the arm64 native helpers
# (decompiler, sleigh, GNU demanglers, lzfse) from the sources bundled in that release with Termux's clang,
# and installs launcher wrappers. Nothing from Ghidra is redistributed by this repo.
set -euo pipefail

VER="${GHIDRA_VER:-12.1.4}"
ZIP="${GHIDRA_ZIP:-ghidra_12.1.4_PUBLIC_20260921.zip}"
SHA="${GHIDRA_SHA256:-ddac49f903da9d5bac833e5cc79395098b9c33cfd3279be5f31bd00387d2d4db}"
URL="${GHIDRA_URL:-https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_${VER}_build/${ZIP}}"
DEST="${GHIDRA_DEST:-$HOME/.local/opt}"
JOBS="${JOBS:-4}"
JH="${JAVA_HOME:-$PREFIX/lib/jvm/java-21-openjdk}"

say() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }

say "packages (openjdk-21, clang, make, unzip, curl)"
[ "${SKIP_PKG:-0}" = 1 ] || pkg install -y openjdk-21 clang make unzip curl termux-tools >/dev/null

mkdir -p "$DEST"; cd "$DEST"
if [ ! -f "$ZIP" ]; then say "download $URL"; curl -fL --retry 3 -o "$ZIP.part" "$URL"; mv "$ZIP.part" "$ZIP"; fi
say "verify sha256"; echo "$SHA  $ZIP" | sha256sum -c -
GH="$DEST/ghidra_${VER}_PUBLIC"
[ -d "$GH" ] || { say "unzip"; unzip -q "$ZIP"; }

say "decompiler + sleigh (64-bit: the stock Makefile adds -m32 on non-x86_64 Linux, so ARCH_TYPE is cleared)"
C="$GH/Ghidra/Features/Decompiler/src/decompile/cpp"
make -C "$C" reallyclean >/dev/null 2>&1 || true
make -C "$C" -j"$JOBS" ghidra_opt ARCH_TYPE= CXX="clang++ -std=c++17" >"$DEST/ghidra_build_decompile.log" 2>&1
make -C "$C" -j"$JOBS" sleigh_opt  ARCH_TYPE= CXX="clang++ -std=c++17" >"$DEST/ghidra_build_sleigh.log" 2>&1
O="$GH/Ghidra/Features/Decompiler/os/linux_arm_64"; mkdir -p "$O"
cp "$C/ghidra_opt" "$O/decompile"; cp "$C/sleigh_opt" "$O/sleigh"
make -C "$C" reallyclean >/dev/null 2>&1 || true

say "GNU demanglers (GPL sources shipped in the release)"
D="$GH/GPL/DemanglerGnu"; O="$D/os/linux_arm_64"; mkdir -p "$O"
S="$D/src/demangler_gnu_v2_41"; clang -O2 -std=gnu17 -DHAVE_STDLIB_H -DHAVE_STRING_H -w -I"$S/headers" "$S"/c/*.c -o "$O/demangler_gnu_v2_41"
S="$D/src/demangler_gnu_v2_24"; clang -O2 -std=gnu17 -DMAIN_CPLUS_DEM -DHAVE_STDLIB_H -DHAVE_STRING_H -w -I"$S/headers" "$S"/c/*.c -o "$O/demangler_gnu_v2_24"

say "lzfse"
F="$GH/Ghidra/Features/FileFormats"; O="$F/os/linux_arm_64"; mkdir -p "$O"
clang -O2 -w -I"$F/src/lzfse/c" "$F"/src/lzfse/c/*.c -o "$O/lzfse"

say "Termux fixups: /usr/bin/env shebangs + pin JDK (Ghidra 12.1.x needs a 64-bit JDK 21; Termux openjdk-21 is a full JDK)"
for f in "$GH"/support/analyzeHeadless "$GH"/support/launch.sh "$GH"/ghidraRun "$GH"/support/*.sh; do
  [ -f "$f" ] && head -1 "$f" | grep -q '/usr/bin/env' && termux-fix-shebang "$f"
done
sed -i "s|^JAVA_HOME_OVERRIDE=.*|JAVA_HOME_OVERRIDE=$JH|" "$GH/support/launch.properties"

say "wrappers in $PREFIX/bin"
cat > "$PREFIX/bin/ghidra-headless" <<W
#!/data/data/com.termux/files/usr/bin/sh
export JAVA_HOME="\${JAVA_HOME:-$JH}"
exec "$GH/support/analyzeHeadless" "\$@"
W
cat > "$PREFIX/bin/ghidra" <<W
#!/data/data/com.termux/files/usr/bin/sh
# GUI launcher: needs an X server (e.g. Termux:X11) and DISPLAY set.
export JAVA_HOME="\${JAVA_HOME:-$JH}"
exec "$GH/ghidraRun" "\$@"
W
chmod +x "$PREFIX/bin/ghidra-headless" "$PREFIX/bin/ghidra"
echo "$GH" > "$DEST/.ghidra-termux-native-home"
say "done: $GH  (try: ./selftest.sh)"
