#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
pkg=false
dry=false
hook=false
for arg in "$@"; do
  case "$arg" in
    --packages) pkg=true ;;
    --no-pkg) pkg=false ;;
    --dry-run) dry=true ;;
    --hyprland) hook=true ;;
    *) echo 'Usage: ./install.sh [--packages | --no-pkg] [--hyprland] [--dry-run]' >&2; exit 2 ;;
  esac
done
echo "Vela Shell • user install in $HOME"
echo "Build Qt modules and Rust capture and picker, back up replaced files, preserve preferences."
echo "Install packages: $pkg   Link Hyprland Lua: $hook"
if $dry; then exit 0; fi
[[ $EUID != 0 ]] || { echo 'Run as your desktop user.' >&2; exit 1; }
if $pkg; then
  mapfile -t deps < packages.txt
  if ! command -v cargo >/dev/null; then deps+=(rust); fi
  sudo pacman -S --needed "${deps[@]}"
fi
for tool in qs hyprctl cmake ninja cargo python3 cc; do
  command -v "$tool" >/dev/null || { echo "Missing $tool. Check README prerequisites." >&2; exit 1; }
done
build="${VELA_BUILD:-${XDG_CACHE_HOME:-$HOME/.cache}/vela/build}"
mkdir -p "$build"
stage=$(mktemp -d "$build/stage.XXXXXXXX")
trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$stage"' EXIT
cp -a home/. "$stage/"
native="$stage/.local/share/shadow-shell/native"
cmake -S native -B "$build/qt" -G Ninja -DCMAKE_DISABLE_PRECOMPILE_HEADERS=ON -DENABLE_MODULES=plugin -DVERSION=2.5.0 -DGIT_REVISION=local \
  -DCMAKE_BUILD_TYPE=Release -DINSTALL_QMLDIR=qml -DINSTALL_LIBDIR=qml/Shadow/lib -DCMAKE_INSTALL_PREFIX="$native"
cmake --build "$build/qt" -j "${JOBS:-2}"
cmake --install "$build/qt"
CARGO_TARGET_DIR="$build/rust" cargo build --release --locked --manifest-path home/.config/quickshell/rice-desktop/ported/backend/shadow-capture/Cargo.toml
install -Dm755 "$build/rust/release/shadow-capture" "$stage/.local/bin/shadow-capture"
CARGO_TARGET_DIR="$build/rust" cargo build --release --locked -j "${JOBS:-2}" --manifest-path native/picker/Cargo.toml
install -Dm755 "$build/rust/release/vela-picker" "$stage/.local/bin/vela-picker"
mkdir -p "$stage/.local/lib/shadow-shell"
cc -O2 native/visualizer.c -o "$stage/.local/bin/vela-viz" -lcava -lpulse-simple -lm
cc -shared -fPIC -O2 native/notification-layer.c -ldl -o "$stage/.local/lib/shadow-shell/notification-layer.so"
envdir="$HOME/.local/share/shadow-shell/theme-env"
if [[ ! -x "$envdir/bin/python" ]]; then python3 -m venv "$envdir"; fi
"$envdir/bin/python" -m pip install 'material-color-utilities==0.2.6'
if [[ ! -f "$HOME/.local/state/rice/ported-ui/scheme.json" ]]; then
  mkdir -p "$stage/.local/state/rice/ported-ui"
  cp docs/default-scheme.json "$stage/.local/state/rice/ported-ui/scheme.json"
fi
python3 deploy.py "$stage" "$hook"
if [[ -n ${XDG_RUNTIME_DIR:-} ]]; then systemctl --user daemon-reload || echo 'Reload the user manager at login.'; fi
echo 'Ready. In Hyprland run ~/.local/bin/vela start, then ~/.local/bin/vela dock.'
