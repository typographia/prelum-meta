# Shared helpers for refresh-refs.sh / check-refs.sh.  Sourced, not executed.
#
# refs.lock format: one tab-separated record per line, '#' starts a comment.
#
#   <path>  <url>  <commit>  <licence-file>  <sha256-of-licence-file>
#
# <path> is relative to refs/.  <licence-file> is relative to the reference
# root and may be '-' when the tree has no licence file at its top level (the
# licence is then recorded in docs/03-licensing.md only).

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
LOCK=${PRELUMS_LOCK:-$ROOT/refs.lock}
REFS=${PRELUMS_REFS:-$ROOT/refs}

# Records, without comments or blank lines.
lock_entries() {
    [ -f "$LOCK" ] || { echo "missing $LOCK" >&2; return 1; }
    awk '!/^[[:space:]]*(#|$)/' "$LOCK"
}

# field <record> <n>  -- 1-based tab field.
field() { printf '%s\n' "$1" | cut -f"$2"; }

sha256_of() { sha256sum "$1" | cut -d' ' -f1; }

head_of() { git -C "$REFS/$1" rev-parse HEAD 2>/dev/null; }

# Trees whose licence file is not at the root, or which have no single one.
# An empty result means "fall through to the root candidates".
licence_override() {
    case $1 in
        macros/pgf) printf '%s' doc/generic/pgf/licenses/LICENSE ;;
        # texlive-source has no top-level licence: tex.web is Knuth's, pdftex is
        # GPL-2.0, xetex has its own, each under its own texk/ subdirectory.  The
        # mapping lives in docs/03-licensing.md; the commit pin is the real
        # guarantee, so there is nothing single to hash here.
        engines/texlive-source) printf '%s' - ;;
        # RusTeX ships no licence file at all (all rights reserved by default).
        engines/rustex) printf '%s' - ;;
        *) printf '' ;;
    esac
}

# First existing licence file, or '-'.
licence_of() {
    local d=$REFS/$1 f
    f=$(licence_override "$1")
    [ -n "$f" ] && { printf '%s' "$f"; return; }
    for f in LICENSE LICENSE.md LICENSE.txt LICENCE COPYING COPYING.LESSER \
             COPYING.txt LICENSE-MIT LICENSE-APACHE License.txt license.txt; do
        [ -f "$d/$f" ] && { printf '%s' "$f"; return; }
    done
    printf '%s' '-'
}

# resolve <url> <ref>  -- print the commit a ref points at, without a work tree.
resolve() {
    git ls-remote "$1" "$2" 2>/dev/null | cut -f1 | head -1
}
