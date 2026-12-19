#!/bin/sh
# Exercise first launch on a fresh play prefix without running Wine or Cargo.
set -eu
root="$(cd "$(dirname "$0")/../../.." && pwd)"
fixture="$(mktemp -d "${TMPDIR:-/tmp}/winmac-mfi.XXXXXX")"
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/tools/macos/sets" "$fixture/bin" "$fixture/lib/external/D3DMetal.framework"
touch "$fixture/lib/libSDL2-2.0.0.dylib"
echo WINMAC_SDL_MFI=0 > "$fixture/tools/macos/sets/pad.txt"

# Keep the fixture's Cargo shim ahead of the system tools, as in wine-signing.sh.
sed '/^export PATH=.*rustup\/bin:/d' "$root/tools/macos/winmac.sh" > "$fixture/tools/macos/winmac.sh"
cat > "$fixture/bin/cargo" <<'CARGO'
#!/bin/sh
if [ "$1" = metadata ]; then
    printf '%s\n' '{"target_directory":"target"}'
fi
CARGO
printf '#!/bin/sh\nexit 0\n' > "$fixture/bin/codesign"
cat > "$fixture/bin/wine" <<'WINE'
#!/bin/sh
case "$1" in
    reg) step=$2 ;;
    */winmac.exe) step=launch ;;
    *) exit 1 ;;
esac
echo "$step ${SDL_JOYSTICK_MFI-unset}" >> "$CALLS"
[ "$step" != query ]
WINE
chmod +x "$fixture/bin/"*

check() {
    expected=$1
    shift
    : > "$fixture/calls"
    env -i PATH="$fixture/bin:/usr/bin:/bin" WINE="$fixture/bin/wine" CALLS="$fixture/calls" "$@" \
        sh "$fixture/tools/macos/winmac.sh" --version
    printf 'query %s\nadd %s\nlaunch %s\n' "$expected" "$expected" "$expected" | diff -u - "$fixture/calls"
}
check 0 WINMAC_SDL_MFI=0
check 0 WINMAC_SET=pad
check 1 WINMAC_SET=pad SDL_JOYSTICK_MFI=1
check unset
echo 'controller MFi: 4 checks passed'
