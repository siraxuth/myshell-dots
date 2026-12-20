#!/usr/bin/env sh

cat ~/.local/state/rice/ported-ui/sequences.txt 2>/dev/null

exec "$@"
