#!/usr/bin/env bash
set -euo pipefail
dest="${VELA_DIR:-$HOME/.local/share/vela-source}"
repo=https://github.com/siraxuth/myshell-dots.git
if [[ -d "$dest/.git" ]]; then
  [[ $(git -C "$dest" remote get-url origin) == "$repo" && $(git -C "$dest" branch --show-current) == main && -z $(git -C "$dest" status --porcelain) ]] || { echo "Review existing checkout at $dest" >&2; exit 1; }
  git -C "$dest" pull --ff-only origin main
else
  git clone --branch main "$repo" "$dest"
fi
exec bash "$dest/install.sh" "$@"
