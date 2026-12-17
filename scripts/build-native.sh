#!/usr/bin/env bash
# Build a gamepad-only SDL3 + sdl3probe on the host itself, for macOS or Windows (Git Bash, MSVC):
#   scripts/build-native.sh            macOS: universal (arm64 + x86_64) -> dist/sdl3-<v>-macos-universal.tar.gz,
#                                      and the same split per arch         -> dist/sdl3-<v>-macos-{arm64,x64}.tar.gz
#   scripts/build-native.sh x64        Windows x64                       -> dist/sdl3-<v>-windows-x64.zip
#   scripts/build-native.sh arm64      Windows arm64                     -> dist/sdl3-<v>-windows-arm64.zip
# Needs cmake (and Xcode command line tools or Visual Studio with the target arch's C tools). SDL_VERSION /
# SDL_SHA256 pick another SDL release, as in build-in-container.sh; SKIP_RUN=1 skips running the built probe.
set -euo pipefail

SDL_VERSION=${SDL_VERSION:-3.4.22}
SDL_SHA256=${SDL_SHA256:-60311d7eb782ba4db8dcf29c01c25e04071973a464a31dd96016dcdbe3ec9427}
MACOS_MIN=${MACOS_MIN:-11.0}
cd "$(dirname "$0")/.."
ROOT=$PWD

# Git Bash hands /c/... paths to native tools unconverted in some places; give cmake C:/... ones.
native() { if command -v cygpath >/dev/null; then cygpath -m "$1"; else printf '%s\n' "$1"; fi; }
sha256() { if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }
# Runs the probe with no gamepad attached: it exits 1 ("no gamepad"), but must have started SDL.
smoke() {
    local out
    out=$("$1" --wait 0.2 || true)
    printf '%s\n' "$out" | head -3
    grep -q '^sdl_version=' <<<"$out" || { echo "error: $1 did not start SDL" >&2; exit 1; }
}

case "$(uname -s)" in
Darwin)
    OS=macos ARCH=universal
    GEN=(-DCMAKE_OSX_ARCHITECTURES='arm64;x86_64' -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_MIN")
    ;;
MINGW* | MSYS* | CYGWIN* | *_NT*)
    OS=windows ARCH=${1:-x64}
    case "$ARCH" in
    x64) VSARCH=x64 ;;
    arm64) VSARCH=ARM64 ;;
    *) echo "usage: $0 [x64|arm64]" >&2; exit 2 ;;
    esac
    # Static CRT, so nothing needs the VC++ redistributable.
    GEN=(-A "$VSARCH" -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded -DCMAKE_POLICY_DEFAULT_CMP0091=NEW)
    ;;
*)
    echo "Linux builds go through ./build.sh (debian:trixie container)" >&2
    exit 2
    ;;
esac

NAME=sdl3-$SDL_VERSION-$OS-$ARCH
WORK=$ROOT/.build/$NAME
# Not $WORK/sdl3-*: on a case-insensitive filesystem (macOS, Windows) that's the SDL3-* source tree.
OUTDIR=$WORK/out
P=$OUTDIR/sdl3-$SDL_VERSION
rm -rf "$WORK"
mkdir -p "$WORK" "$ROOT/dist"
cd "$WORK"

curl -fsSL -o sdl.tar.gz "https://github.com/libsdl-org/SDL/releases/download/release-$SDL_VERSION/SDL3-$SDL_VERSION.tar.gz"
got=$(sha256 sdl.tar.gz | cut -d' ' -f1)
if [ "$got" != "$SDL_SHA256" ]; then
    echo "error: SDL3-$SDL_VERSION.tar.gz sha256 $got, expected $SDL_SHA256" >&2
    exit 1
fi
tar xzf sdl.tar.gz

# Headless as on Linux: joystick, gamepad, haptic, HIDAPI, sensor and power only. HIDAPI uses IOKit on macOS and
# the HID API on Windows (no libusb). Joystick input needs no video subsystem on either: Windows' device
# notifications go through a helper window in SDL's core.
cmake -S "SDL3-$SDL_VERSION" -B build "${GEN[@]}" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$(native "$P")" \
    -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF \
    -DSDL_INSTALL_DOCS=OFF \
    -DSDL_AUDIO=OFF -DSDL_VIDEO=OFF -DSDL_GPU=OFF -DSDL_RENDER=OFF -DSDL_CAMERA=OFF -DSDL_DIALOG=OFF -DSDL_TRAY=OFF \
    -DSDL_JOYSTICK=ON -DSDL_HAPTIC=ON -DSDL_HIDAPI=ON -DSDL_HIDAPI_JOYSTICK=ON -DSDL_HIDAPI_LIBUSB=OFF \
    -DSDL_SENSOR=ON -DSDL_POWER=ON \
    >cmake.log || { cat cmake.log; exit 1; }
cmake --build build --config Release --parallel >build.log || { tail -50 build.log; exit 1; }
cmake --install build --config Release >/dev/null

cmake -S "$(native "$ROOT/src")" -B probe "${GEN[@]}" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_PREFIX_PATH="$(native "$P")" -DCMAKE_INSTALL_PREFIX="$(native "$P")" >probe-cmake.log \
    || { cat probe-cmake.log; exit 1; }
cmake --build probe --config Release
cmake --install probe --config Release >/dev/null
rm -rf "$P/lib/cmake" "$P/lib/pkgconfig" "$P/cmake"

# What it links against, and that it runs.
if [ "$OS" = macos ]; then
    for f in "$P/bin/sdl3probe" "$P/lib/libSDL3.0.dylib"; do
        archs=$(lipo -archs "$f")
        echo "$f: $archs"
        case "$archs" in *arm64*x86_64* | *x86_64*arm64*) ;; *) echo "error: $f is not universal" >&2; exit 1 ;; esac
    done
    echo "== linked"
    deps=$(otool -L "$P/bin/sdl3probe" "$P/lib/libSDL3.0.dylib" | awk '/^\t/ {print $1}' | sort -u)
    echo "$deps"
    if echo "$deps" | grep -Ev '^(/System/Library/|/usr/lib/|@rpath/libSDL3)'; then
        echo "error: links against something outside the OS" >&2
        exit 1
    fi
    otool -l "$P/bin/sdl3probe" | grep -A4 LC_BUILD_VERSION | grep -E 'minos' | sort -u
    smoke "$P/bin/sdl3probe"
    tar -C "$OUTDIR" -czf "$ROOT/dist/$NAME.tar.gz" "sdl3-$SDL_VERSION"
    OUT=("$NAME.tar.gz")
    # Single-arch copies, thinned from the universal build. The arm64 slice keeps the linker's ad-hoc signature
    # (arm64 macOS won't run unsigned code); x86_64 code is left unsigned, which Intel Macs accept.
    for a in arm64:arm64 x86_64:x64; do
        slice=${a%%:*} tag=${a##*:}
        T=$WORK/thin-$tag
        rm -rf "$T" && mkdir -p "$T" && cp -R "$P" "$T/"
        for f in bin/sdl3probe lib/libSDL3.0.dylib; do
            lipo -thin "$slice" "$P/$f" -output "$T/sdl3-$SDL_VERSION/$f"
            [ "$slice" != arm64 ] || codesign --verify "$T/sdl3-$SDL_VERSION/$f"
        done
        echo "$tag: $(lipo -archs "$T/sdl3-$SDL_VERSION/bin/sdl3probe")"
        tar -C "$T" -czf "$ROOT/dist/sdl3-$SDL_VERSION-macos-$tag.tar.gz" "sdl3-$SDL_VERSION"
        OUT+=("sdl3-$SDL_VERSION-macos-$tag.tar.gz")
    done
    # This host's own slice must run on its own.
    smoke "$WORK/thin-$( [ "$(uname -m)" = arm64 ] && echo arm64 || echo x64)/sdl3-$SDL_VERSION/bin/sdl3probe"
else
    # A plain scan for ASCII strings ending in .dll in the two binaries, not an import-table parse: it lists imports
    # and names SDL may load at runtime (gameinput.dll, steam_api64.dll, ...) alike, and misses UTF-16 names. That's
    # enough for the check below, since import tables store DLL names in ASCII: none may be the VC++ runtime.
    echo "== DLL-like strings in sdl3probe.exe and SDL3.dll"
    dlls=$(grep -aohiE '[a-z0-9_.-]+\.dll' "$P/bin/sdl3probe.exe" "$P/bin/SDL3.dll" | tr '[:upper:]' '[:lower:]' | sort -u)
    echo "$dlls"
    if echo "$dlls" | grep -E '^(vcruntime|msvcp|msvcr)'; then
        echo "error: needs the VC++ runtime" >&2
        exit 1
    fi
    # SKIP_RUN=1 when cross-building: an arm64 exe can't run on x64 Windows.
    [ -n "${SKIP_RUN:-}" ] || smoke "$P/bin/sdl3probe.exe"
    (cd "$OUTDIR" && cmake -E tar cf "$(native "$ROOT/dist/$NAME.zip")" --format=zip "sdl3-$SDL_VERSION")
    OUT=("$NAME.zip")
fi

cd "$ROOT/dist"
for o in "${OUT[@]}"; do
    printf '%s  %s\n' "$(sha256 "$o" | cut -d' ' -f1)" "$o" >"$o.sha256"
done
ls -la "$ROOT/dist"
