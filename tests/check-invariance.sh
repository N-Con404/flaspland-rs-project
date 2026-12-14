#!/usr/bin/env bash
# Checks that the compressed graph does not depend on the trains: grounds the
# translation once with the instance and once with only its cell/2 facts, and
# compares the resulting nodes and edges.
#
#   tests/check-invariance.sh ENV.lp [clingo args, e.g. -c merge_kp=0]
set -eu  # (no pipefail: clingo exits with 10/20/30 on success)
cd "$(dirname "$0")/.."
env="$1"; shift
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
grep -E '^cell\(' "$env" > "$tmp/map.lp"

graph() {
    local file="$1"; shift
    clingo encodings/aux/aux.lp encodings/translations/pins.lp \
        encodings/translations/decision-point-graph.lp "$file" "$@" -V0 --out-atomf='%s.' \
        <(echo '#show. #show kp/1. #show cedge/4. #show epath/3.') 2>/dev/null \
        | head -1 | tr ' ' '\n' | sort
}
graph "$env" "$@" > "$tmp/with-trains"
graph "$tmp/map.lp" "$@" > "$tmp/map-only"

if diff -q "$tmp/with-trains" "$tmp/map-only" > /dev/null; then
    echo "OK: same graph ($(grep -c '^cedge' "$tmp/map-only") edges, $(grep -c '^kp' "$tmp/map-only") nodes) with and without trains"
else
    echo "DIFFERENT:"; diff "$tmp/with-trains" "$tmp/map-only" | head -20; exit 1
fi
