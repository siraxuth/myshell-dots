#!/bin/sh
set -eu
exec "$HOME/.local/bin/rice-cursor" size "${1:-}"
