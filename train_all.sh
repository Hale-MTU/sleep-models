#!/usr/bin/env bash
# Trains all three models again and puts what the library needs of them into a checkout of health-calculations:
#   ./train_all.sh DATA OUT [LIBRARY]     with DREAMT when DATA/dreamt and DATA/sm hold its nights
#   DREAMT=no ./train_all.sh ...          without it: only what is under an open licence
# DATA holds what the folders' own steps made: sm_walch and sm_nc (sleep-wake), stages/minutes.csv and epochs.csv
# (sleep-stages/minutes.sh), bidsleep, and DREAMT's dreamt and sm (data-sets/fetch_dreamt.sh).
#   SLEEP_ACCEL_DIR=sleep-accel's folder, to score the pulse model on it   PY=python with the requirements   JOBS=4
#
# Trees trained on DREAMT stay on your own computer until PhysioNet or its authors allow passing them on.
set -euo pipefail
[ $# -ge 2 ] || { sed -n '2,10p' "$0"; exit 2; }
HERE=$(cd "$(dirname "$0")" && pwd); mkdir -p "$2"; D=$(cd "$1" && pwd); OUT=$(cd "$2" && pwd); LIB=${3:+$(cd "$3" && pwd)}
export PY=${PY:-python3} JOBS=${JOBS:-4} SLEEP_DATA=$D PYTHONDONTWRITEBYTECODE=1 PYTHONWARNINGS=ignore JAVA_OPTS=${JAVA_OPTS:--Xmx1500m}
T=$HERE/sleep-wake/trainer/build/install/sleep-trainer/bin/sleep-trainer; WITHOUT=(--without sm); NIGHTS=()
if [ "${DREAMT:-yes}" != no ] && ls "$D"/sm/*.lab "$D"/dreamt/S*.csv >/dev/null 2>&1; then
  WITHOUT=(); NIGHTS=("$D/dreamt"); echo "with DREAMT: $(ls "$D"/sm/*.lab | wc -l) nights"
else echo "without DREAMT"; fi

echo "== asleep or awake"
"$HERE/health-calculations/gradlew" -p "$HERE/sleep-wake/trainer" installDist -q
"$HERE/sleep-wake/make_copies.sh" >/dev/null
for d in "$D"/sm*; do echo "$d"; done | xargs -P 3 -I{} sh -c '"$0" "$1" features "$2/feat/$(basename "$1")" >/dev/null' "$T" {} "$D"
"$PY" "$HERE/sleep-wake/train_sleepwake.py" lodo "$D/feat" "$D" "${WITHOUT[@]}" | grep lodo
"$PY" "$HERE/sleep-wake/train_sleepwake.py" write "$D/feat" "$D" "$OUT/SleepWakeModelTrees.kt" "${WITHOUT[@]}" --fixture "$OUT/parity.txt" | grep wrote

echo "== the stages from movement"
(cd "$HERE/sleep-stages" && SLEEP_EVAL_OUT=$D/stages DREAMT_COMPACT=${NIGHTS[0]:-} "$PY" export.py "$OUT" | grep -E "chars|fixture")

echo "== the stages from a pulse"
"$PY" "$HERE/pulse-stages/train.py" "$D/bidsleep" "$OUT" "${NIGHTS[@]}"
[ -z "${SLEEP_ACCEL_DIR:-}" ] || "$PY" "$HERE/pulse-stages/lab.py" "$D/bidsleep" "$SLEEP_ACCEL_DIR" "${NIGHTS[@]}"

if [ -n "$LIB" ]; then
  cp "$OUT"/*Trees*.kt "$LIB/src/main/kotlin/tech/mmarca/healthcalculations/insights/"
  cp "$OUT/pulse-stage-parity.csv" "$OUT/sleep-stage-parity.csv" "$LIB/src/test/resources/"
  cp "$OUT/parity.txt" "$LIB/src/test/resources/sleepwake/"
  echo "copied into $LIB: run its verifyCi"
fi
