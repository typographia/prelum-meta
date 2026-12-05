#!/bin/sh
# Recreate the reference checkouts recorded in refs.lock.
#
#   scripts/fetch-refs.sh [TARGET]
#
# TARGET defaults to `refs` and is where the crates look for the sources
# when the workspace is cloned beside it: CARGO_MANIFEST_DIR/../../../refs.
set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
lock="$here/../refs.lock"
target=${1:-refs}

while IFS='	' read -r path url sha; do
    case "$path" in ''|'#'*) continue ;; esac
    dest="$target/${path#refs/}"
    if [ -d "$dest/.git" ]; then
        git -C "$dest" fetch -q origin "$sha" 2>/dev/null || git -C "$dest" fetch -q origin
    else
        mkdir -p "$(dirname -- "$dest")"
        git init -q "$dest"
        git -C "$dest" remote add origin "$url"
        if ! git -C "$dest" fetch -q --depth 1 origin "$sha"; then
            git -C "$dest" fetch -q origin
        fi
    fi
    git -C "$dest" checkout -q "$sha"
    echo "$dest $sha"
done < "$lock"
