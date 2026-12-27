#!/usr/bin/env bash
# BIDSleep 1.0.1's heart rates and labels (45 MB of its 28 GB) into $1, each checked against its
# SHA256SUMS.txt. Goes on where it stopped.
set -uo pipefail
mkdir -p "$1" && cd "$1" || exit 1
export BASE=https://physionet.org/files/bidsleep-dataset/1.0.1
[ -f SHA256SUMS.txt ] || curl -sfL -o SHA256SUMS.txt "$BASE/SHA256SUMS.txt" || exit 1
fetch() {
  f="$2"; [ -f "$f" ] && [ "$(sha256sum "$f" | cut -d' ' -f1)" = "$1" ] && return
  mkdir -p "$(dirname "$f")"
  curl -sfL -m 60 --retry 3 -o "$f.part" "$BASE/$f"
  if [ "$(sha256sum "$f.part" 2>/dev/null | cut -d' ' -f1)" = "$1" ]; then mv "$f.part" "$f"; else rm -f "$f.part"; echo "BAD $f"; fi
}
export -f fetch
grep -E '^[0-9a-f]{64} +Bidslab[0-9]+/[0-9]+/(hr\.csv|labels\.mat)$' SHA256SUMS.txt | xargs -P 8 -n 2 bash -c 'fetch "$0" "$1"'
