#!/usr/bin/env bash
# Build only requested native components into an isolated staging directory.
set -euo pipefail
stage=$1
build=$2
shift 2
mkdir -p "$stage/.local/bin" "$stage/.local/lib/shadow-shell" "$build"
native="$stage/.local/share/shadow-shell/native"
for component in "$@"; do
  case "$component" in
    qt)
      cmake -S native -B "$build/qt" -G Ninja -DCMAKE_DISABLE_PRECOMPILE_HEADERS=ON -DENABLE_MODULES=plugin -DVERSION=2.5.0 -DGIT_REVISION=local \
        -DCMAKE_BUILD_TYPE=Release -DINSTALL_QMLDIR=qml -DINSTALL_LIBDIR=qml/Shadow/lib -DCMAKE_INSTALL_PREFIX="$native"
      cmake --build "$build/qt" -j "${JOBS:-2}"
      cmake --install "$build/qt"
      ;;
    capture)
      CARGO_TARGET_DIR="$build/rust" cargo build --release --locked --manifest-path home/.config/quickshell/rice-desktop/ported/backend/shadow-capture/Cargo.toml
      install -Dm755 "$build/rust/release/shadow-capture" "$stage/.local/bin/shadow-capture"
      ;;
    picker)
      CARGO_TARGET_DIR="$build/rust" cargo build --release --locked -j "${JOBS:-2}" --manifest-path native/picker/Cargo.toml
      install -Dm755 "$build/rust/release/vela-picker" "$stage/.local/bin/vela-picker"
      ;;
    viz)
      cc -O2 native/visualizer.c -o "$stage/.local/bin/vela-viz" -lcava -lpulse-simple -lm
      ;;
    layer)
      cc -shared -fPIC -O2 native/notification-layer.c -ldl -o "$stage/.local/lib/shadow-shell/notification-layer.so"
      ;;
    *) echo "Unknown component $component" >&2; exit 2 ;;
  esac
done
