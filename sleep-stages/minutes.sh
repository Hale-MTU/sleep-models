#!/usr/bin/env bash
# The stage model's minutes: labelled nights through the watch's own MinuteAggregator, which lives in OpenWatch.
#   SLEEP_ACCEL_DIR=... DREAMT_COMPACT_DIR=... WATCH_SM_LINES=... SLEEP_EVAL_OUT=out ./minutes.sh OPENWATCH_CHECKOUT
# Each set is skipped without its variable. SleepDatasetEval.kt sits in the checkout while this runs, and is taken out after.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
at=$(cd "$1" && pwd)/wear/recording-core/src/test/kotlin/tech/mmarca/openwatch/wear/experiment
[ -e "$at/SleepDatasetEval.kt" ] && { echo "$at/SleepDatasetEval.kt is there already" >&2; exit 1; }
made=; [ -d "$at" ] || { mkdir -p "$at"; made=1; }
trap 'rm -f "$at/SleepDatasetEval.kt"; [ -z "$made" ] || rmdir "$at"' EXIT
cp "$here/SleepDatasetEval.kt" "$at/"
"$1/gradlew" -p "$1" :wear:recording-core:test --tests '*SleepDatasetEval*' --rerun
