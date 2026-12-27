#!/usr/bin/env bash
# DREAMT 2.2.0's 64 Hz nights into $1, from PhysioNet under your own login:
#   $1/dreamt/S002.csv  compacted to the watch's 5 Hz (dreamt_compact.py), for sleep-stages and pulse-stages
#   $1/sm/S002.sm .lab  the watch's minutes and the stages (sleep-wake/extract_sm.py), for sleep-wake
# They come out of PhysioNet's ZIP of the whole set, which is 1.4 GB to load for these nights (dreamt_zip.py). A
# night's raw file (about 140 MB) is deleted once both are made. Goes on where it stopped.
#
# DREAMT is restricted: sign its data use agreement at https://physionet.org/content/dreamt/2.2.0/ first, and
# put your login in ~/.netrc (chmod 600):  machine physionet.org login NAME password PASSWORD
# It has to be wget: PhysioNet takes a login from that and answers 403 to curl.
# Neither the nights nor anything made of single ones may be passed on: keep $1 out of every repository.
#   PY=python with the requirements   JOBS=downloads at a time (4)
set -uo pipefail
[ $# -ge 1 ] || { sed -n '2,13p' "$0"; exit 2; }
HERE=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1/dreamt" "$1/sm" "$1/.raw"; OUT=$(cd "$1" && pwd); PY=${PY:-python3}
ZIP=https://physionet.org/content/dreamt/get-zip/2.2.0/; LIST=$OUT/.raw/index
export HERE OUT PY ZIP LIST
answer=$(wget -q -S --tries=1 --spider "$ZIP" 2>&1) ||
  { echo "PhysioNet answers $(grep -oE 'HTTP/[0-9.]+ [0-9]+' <<<"$answer" | tail -1): is the agreement signed, and the login in ~/.netrc?" >&2; exit 1; }
[ -s "$LIST" ] || "$PY" "$HERE/dreamt_zip.py" index "$ZIP" "$LIST" || exit 1
night() {
  s=$1; raw=$OUT/.raw/${s}_whole_df.csv
  [ -s "$OUT/dreamt/$s.csv" ] && [ -s "$OUT/sm/$s.lab" ] && return 0
  "$PY" "$HERE/dreamt_zip.py" night "$ZIP" "$LIST" "$s" "$raw" || { echo "$s not downloaded"; return 0; }
  "$PY" "$HERE/dreamt_compact.py" "$raw" "$OUT/dreamt/$s.csv.part" >/dev/null && mv "$OUT/dreamt/$s.csv.part" "$OUT/dreamt/$s.csv" &&
    (cd "$HERE/../sleep-wake" && "$PY" -c 'import sys; from extract_sm import process; process(*sys.argv[1:])' "$raw" "$OUT/sm") &&
    rm -f "$raw" && echo "$s ok" || echo "$s not converted, its raw file is in $OUT/.raw"
}
export -f night
cut -d" " -f1 "$LIST" | sort | xargs -P "${JOBS:-4}" -n 1 bash -c 'night "$0"'
