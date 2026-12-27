#!/usr/bin/env bash
# DREAMT 2.2.0's 64 Hz nights into $1, from PhysioNet under your own login:
#   $1/dreamt/S002.csv  compacted to the watch's 5 Hz (dreamt_compact.py), for sleep-stages and pulse-stages
#   $1/sm/S002.sm .lab  the watch's minutes and the stages (sleep-wake/extract_sm.py), for sleep-wake
# A night's raw file (about 140 MB) is deleted once both are made. Goes on where it stopped.
#
# DREAMT is restricted: sign its data use agreement at https://physionet.org/content/dreamt/2.2.0/ first, and
# put your login in ~/.netrc (chmod 600):  machine physionet.org login NAME password PASSWORD
# Neither the nights nor anything made of single ones may be passed on: keep $1 out of every repository.
#   PY=python with the requirements   JOBS=downloads at a time (4)   BASE=another folder of the same files
set -uo pipefail
[ $# -ge 1 ] || { sed -n '2,12p' "$0"; exit 2; }
HERE=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1/dreamt" "$1/sm" "$1/.raw"; OUT=$(cd "$1" && pwd); PY=${PY:-python3}
BASE=${BASE:-https://physionet.org/files/dreamt/2.2.0/data_64Hz}
export HERE OUT PY BASE
code=$(curl -s --netrc-optional -o /dev/null -r 0-99 -w '%{http_code}' "$BASE/S002_whole_df.csv")
case $code in 200|206) ;; *) echo "PhysioNet answers $code: is the agreement signed, and the login in ~/.netrc?" >&2; exit 1;; esac
night() {
  s=$1; raw=$OUT/.raw/${s}_whole_df.csv
  [ -s "$OUT/dreamt/$s.csv" ] && [ -s "$OUT/sm/$s.lab" ] && return 0
  curl -sfL --netrc-optional --retry 10 --retry-delay 5 --speed-limit 10000 --speed-time 60 -C - -o "$raw" "$BASE/${s}_whole_df.csv" || { echo "$s not downloaded"; return 0; }
  "$PY" "$HERE/dreamt_compact.py" "$raw" "$OUT/dreamt/$s.csv.part" >/dev/null && mv "$OUT/dreamt/$s.csv.part" "$OUT/dreamt/$s.csv" &&
    (cd "$HERE/../sleep-wake" && "$PY" -c 'import sys; from extract_sm import process; process(*sys.argv[1:])' "$raw" "$OUT/sm") &&
    rm -f "$raw" && echo "$s ok" || echo "$s not converted, its raw file is in $OUT/.raw"
}
export -f night
# S041 and S060 do not exist.
seq -f 'S%03g' 2 103 | grep -vE 'S041|S060' | xargs -P "${JOBS:-4}" -n 1 bash -c 'night "$0"'
