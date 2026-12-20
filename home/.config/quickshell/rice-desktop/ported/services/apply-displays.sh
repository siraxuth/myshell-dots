#!/bin/sh
set -eu

conf=$1
override=$2
content=$3
shift 3

# Check the compositor before touching the saved layout.
hyprctl version >/dev/null

conf_dir=${conf%/*}
mkdir -p "$conf_dir"
tmp=$(mktemp "$conf.tmp.XXXXXX")
override_backup=
backup=

cleanup() {
    rm -f "$tmp"
    if [ -n "$override_backup" ]; then
        rm -f "$override_backup"
    fi
}
trap cleanup EXIT

if [ -e "$conf" ]; then
    stamp=$(date +%Y%m%d-%H%M%S)
    backup="$conf.bak.$stamp"
    index=0
    while [ -e "$backup" ]; do
        index=$((index + 1))
        backup="$conf.bak.$stamp.$index"
    done
    cp -p "$conf" "$backup"
fi

if [ -e "$override" ]; then
    override_backup=$(mktemp "$override.tmp.XXXXXX")
    cp -p "$override" "$override_backup"
fi

restore() {
    if [ -n "$backup" ]; then
        cp -p "$backup" "$conf"
    else
        rm -f "$conf"
    fi
    if [ -n "$override_backup" ]; then
        cp -p "$override_backup" "$override"
    else
        rm -f "$override"
    fi
    printf '%s\n' 'Could not apply the display layout. The previous configuration was restored.' >&2
    exit 1
}

printf '%s' "$content" > "$tmp"
mv "$tmp" "$conf"
# Keep the legacy files in sync for older configs.
: > "$override"

# Apply and persist through Hyprland's Lua monitor API, used by the active config.
"$HOME/.local/bin/hypr-set" monitor-layout "$@" || restore
