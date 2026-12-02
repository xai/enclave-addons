#!/bin/sh
#
# Copy the shared command library in commands/lib/ into every command
# extension that sources it.
#
# Each extension is installed on its own, by install.sh or by
# `enclave commands add`, and the latter refuses symlinks, so every extension
# that sources lib/enclave-cmd.sh carries a copy in its commands/host/lib/.
# commands/lib/ holds the copy to edit; run this afterwards.
#
# Usage: commands/sync-lib.sh [--check]
#   --check   change nothing; exit 1 if any copy differs from commands/lib/

set -eu

root=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
src=$root/lib
check=0

case "${1:-}" in
    '') ;;
    --check) check=1 ;;
    -h|--help)
        sed -n '3,12p' "$0" | sed 's/^# \{0,1\}//'
        exit 0
        ;;
    *)
        printf 'sync-lib.sh: unknown argument %s\n' "$1" >&2
        exit 2
        ;;
esac

stale=0
for host_dir in "$root"/*/commands/host; do
    [ -d "$host_dir" ] || continue
    # An extension needs the library when one of its commands sources it.
    # shellcheck disable=SC2016  # the pattern matches a literal ${0%/*}
    grep -lq '^\. "\${0%/\*}/lib/enclave-cmd\.sh"' "$host_dir"/* 2>/dev/null || continue
    for file in "$src"/*; do
        dest=$host_dir/lib/${file##*/}
        if cmp -s "$file" "$dest"; then
            continue
        fi
        if [ "$check" -eq 1 ]; then
            printf 'out of date: %s\n' "${dest#"$root"/}" >&2
            stale=1
        else
            mkdir -p "$host_dir/lib"
            cp "$file" "$dest"
            printf 'updated %s\n' "${dest#"$root"/}"
        fi
    done
done

if [ "$stale" -eq 1 ]; then
    printf 'Run commands/sync-lib.sh to update them.\n' >&2
    exit 1
fi
