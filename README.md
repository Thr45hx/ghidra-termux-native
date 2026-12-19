# ghidra-termux-native

Run **Ghidra** (NSA's software reverse-engineering suite) **natively on Termux / Android (aarch64)** — no proot, no QEMU,
no x86 emulation. The Java runs on Termux's own OpenJDK, and the native helpers (decompiler, sleigh, demanglers, lzfse) are
**built for ARM64 from the sources in the official Ghidra release** with Termux's clang.

Verified on a Pixel 11 Pro XL (Tensor G6), Android 17, Termux, with **Ghidra 12.1.4** + **OpenJDK 21**. Headless analysis and
the decompiler both work; the GUI runs under an X server (Termux:X11).

## Why this repo

The official Ghidra release ships native binaries only for `linux_x86_64` (and Windows/macOS). On an ARM64 phone those don't
run, so the decompiler and sleigh are missing. This installer fetches the **official** release, verifies its checksum, and
compiles the ARM64 natives from the C/C++ sources Ghidra bundles — then wires up launchers. Nothing from Ghidra is
re-hosted here; only small build/launch scripts live in this repo.

## Install

```sh
git clone https://github.com/thr45hx/ghidra-termux-native
cd ghidra-termux-native
./install.sh
```

It will:
1. `pkg install` OpenJDK 21, clang, make, unzip, curl.
2. Download the official **Ghidra 12.1.4** release and verify its SHA-256.
3. Build the ARM64 natives with clang: the **decompiler** and **sleigh** (the stock Makefile forces `-m32` on any non-x86_64
   Linux, so the build clears `ARCH_TYPE` to stay 64-bit), both **GNU demanglers**, and **lzfse**.
4. Apply two Termux fixups: rewrite the `#!/usr/bin/env bash` shebangs in Ghidra's launch scripts, and pin the JDK via
   `JAVA_HOME_OVERRIDE` in `support/launch.properties` (Ghidra's launcher otherwise can't prompt for a JDK with no TTY).
5. Install `ghidra` (GUI) and `ghidra-headless` wrappers in `$PREFIX/bin`.

Then prove it works:

```sh
./selftest.sh      # compiles a tiny C program, analyzes it headless, decompiles main() + add()
# ... prints the decompiled C and "SELFTEST OK"
```

## Use

**Headless (works over SSH / no display):**

```sh
ghidra-headless <project-dir> <project-name> -import <binary> \
  -scriptPath ./scripts -postScript DecompileFunc.java <func-name-or-addr> ...
```

`scripts/DecompileFunc.java` decompiles functions by name or address and prints the C to stdout — handy for scripted RE of
large libraries. (The project directory must already exist.)

**GUI** (needs an X server, e.g. [Termux:X11], with `DISPLAY` set):

```sh
ghidra
```

## Notes / knobs

- Pin a different release: `GHIDRA_VER`, `GHIDRA_ZIP`, `GHIDRA_SHA256`, `GHIDRA_URL`. **JDK requirement is version-specific** —
  Ghidra 12.1.x needs JDK 21 (what Termux packages); Ghidra **12.2+ needs JDK 25**, which Termux does not yet package, so this
  installer defaults to 12.1.4.
- `SKIP_PKG=1` skips the `pkg install` step; `JOBS=N` sets build parallelism; `GHIDRA_DEST=<dir>` changes the install prefix
  (default `~/.local/opt`); `JAVA_HOME=<dir>` picks a different JDK.
- Big libraries use a lot of RAM/heap during analysis — give the device headroom.

## Licensing

The scripts in this repo are MIT (see `LICENSE`). **Ghidra itself is not included** — it is downloaded from the official NSA
release at install time and remains under its own licenses (Apache-2.0; the GNU demangler sources under the GPL). See the
licenses shipped inside the release.

[Termux:X11]: https://github.com/termux/termux-x11
