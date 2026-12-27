#!/usr/bin/env bash
# The whole Wear OS night against polysomnography, by trees that never saw the person: in three rounds a third of
# sleep-accel's people is left out of both trainings, and OpenWatch's own estimator runs on them.
#   [DREAMT=no] ./end_to_end.sh DATA OPENWATCH_CHECKOUT OUT      (what DATA holds and PY, JOBS: see train_all.sh)
# The checkout's health-calculations gets each round's trees while this runs and its own back after.
set -euo pipefail
[ $# -eq 3 ] && [ -d "${SLEEP_ACCEL_DIR:-}" ] || { sed -n '2,6p' "$0"; echo "SLEEP_ACCEL_DIR has to be set" >&2; exit 2; }
HERE=$(cd "$(dirname "$0")" && pwd); D=$(cd "$1" && pwd); APP=$(cd "$2" && pwd); mkdir -p "$3"; OUT=$(cd "$3" && pwd)
export PY=${PY:-python3} SLEEP_DATA=$D PYTHONDONTWRITEBYTECODE=1 PYTHONWARNINGS=ignore SLEEP_ACCEL_DIR
KT=$APP/health-calculations/src/main/kotlin/tech/mmarca/healthcalculations/insights; NAMES="SleepWakeModelTrees SleepStageTreesMotion SleepStageTreesHeart"
WITHOUT=(--without sm); NIGHTS=; [ "${DREAMT:-yes}" = no ] || { WITHOUT=(); NIGHTS=$D/dreamt; }
mkdir -p "$OUT/own"; for n in $NAMES; do cp "$KT/$n.kt" "$OUT/own/"; done
trap 'cp "$OUT"/own/*.kt "$KT/"' EXIT
for round in 0 1 2; do
  R=$OUT/$round; mkdir -p "$R"
  LEAVE_OUT=$(ls "$SLEEP_ACCEL_DIR/labels" | cut -d_ -f1 | sort | awk -v r=$round 'NR%3==r' | paste -sd,); export LEAVE_OUT
  "$PY" "$HERE/sleep-wake/train_sleepwake.py" write "$D/feat" "$D" "$R/SleepWakeModelTrees.kt" "${WITHOUT[@]}" >"$R/log" & a=$!
  (cd "$HERE/sleep-stages" && SLEEP_EVAL_OUT=$D/stages DREAMT_COMPACT=$NIGHTS "$PY" export.py "$R") >"$R/log2" & b=$!
  wait $a; wait $b
  for n in $NAMES; do cp "$R/$n.kt" "$KT/"; done
  SLEEP_EVAL_OUT=$R "$HERE/sleep-stages/minutes.sh" "$APP" >"$R/gradle.log" 2>&1 || { tail -20 "$R/gradle.log"; exit 1; }
  echo "$LEAVE_OUT" >"$R/people"
done
"$PY" - "$OUT" "$D/stages/epochs.csv" <<'P'
import sys, numpy as np, pandas as pd
from sklearn.metrics import cohen_kappa_score as kappa
out, before = sys.argv[1:]
T = {0: "W", 1: "L", 2: "L", 3: "D", 4: "D", 5: "R"}
def read(p):
    e = pd.read_csv(p); e = e[e.truth >= 0]
    return e.assign(y=e.truth.map(T), p=e.pred.replace("U", "W"))
new = pd.concat([e[e.subject.astype(str).isin(open(f"{out}/{r}/people").read().strip().split(","))] for r in range(3) for e in [read(f"{out}/{r}/epochs.csv")]])
print("| The watch has | | Nights found | Stages, kappa | Asleep or awake, kappa | Asleep, minutes off | Deep, minutes off | REM, minutes off |\n|---|---|---|---|---|---|---|---|")
for v, name in (("FULL", "movement and heart rate"), ("MOTION_ONLY", "movement alone"), ("HR_ONLY", "heart rate alone")):
    for tag, d in (("before", read(before)), ("after", new)):
        g = d[d.variant == v]; n = [x for _, x in g.groupby("subject")]
        off = lambda s: np.mean([abs((x.y.isin(s)).sum() - (x.p.isin(s)).sum()) / 2 for x in n])
        print(f"| {name} | {tag} | {sum((x.p != 'W').any() for x in n)} of {len(n)} | {kappa(g.y, g.p):.2f} | {kappa(g.y != 'W', g.p != 'W'):.2f} | {off(list('LDR')):.0f} | {off(['D']):.0f} | {off(['R']):.0f} |")
a, b = (d[d.variant == "FULL"].groupby("subject").apply(lambda x: kappa(x.y, x.p)) for d in (read(before), new))
print(f"\nWith both, the stages are better on {(b > a).sum()} of {len(a)} nights and worse on {(b < a).sum()}.")
P
