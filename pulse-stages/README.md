# Stages from a pulse alone

Trains the sleep stages of `PulseStageModel` in
[health-calculations](https://github.com/Hale-MTU/health-calculations): deep, light, REM or awake for
each minute of a night, from a heart rate about once a minute and nothing else. That is what a Fitbit
tracker gives OpenWatch.
The approach, the ranked features and the way the trees are kept are datend3nker's
(health-calculations pull request 18).

## Data

| Set | What | Used for | Licence |
|---|---|---|---|
| [BIDSleep 1.0.1](https://doi.org/10.13026/rees-1092) | Apple Watch heart rate, stages by a Dreem 2 headband checked by an expert; 253 nights, 47 people | training, and choosing the settings | ODC-By 1.0 |
| [sleep-accel 1.0.0](https://physionet.org/content/sleep-accel/1.0.0/) (Walch 2019) | Apple Watch heart rate with polysomnography; 31 nights | the test, never the training | ODC-By 1.0 |

DREAMT can train it too: give its compacted nights as the last argument of `train.py` and `lab.py`. The
library's trees are without it.

## Steps

    python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
    ../data-sets/fetch_bidsleep.sh data/bidsleep
    .venv/bin/python train.py data/bidsleep out       # the score on people left out, then the two files
    .venv/bin/python lab.py data/bidsleep SLEEP_ACCEL  # the test against polysomnography

Copy `out/PulseStageTrees.kt` to `src/main/.../insights` and `out/pulse-stage-parity.csv` to
`src/test/resources`, and run the library's `./gradlew verifyCi`. Commit first: the trees' file names
the commit they were trained at. A change to `features` in
`stages.py` needs the same in `PulseStageModel.kt`: the parity test fails until it is there.

## Results (2026-12-27)

Cohen's kappa in four classes:

| | BIDSleep, people left out | Polysomnography, 20 nights |
|---|---|---|
| The rules (`SleepStageEstimator`) | not measured | 0.20 |
| Pull request 18's features (`../sleep-stages`) | 0.39 | not measured with this training |
| With the longer features and those before and after | 0.46 | |
| And averaged over 5 minutes (this) | 0.47 | 0.42 |

- Pull request 18's features and settings, trained on the other sleep-accel nights only, gave 0.30 there.
- Adding the other sleep-accel nights to the training gave 0.43: left out, so that they stay a test.
- Deep sleep is overestimated against polysomnography (0.19 of the night against 0.11).
- No night of a Fitbit has been scored: there is none with stages to compare with.
- The windows trained on are off from the true sleep the way `PulseNight`'s were on the 20 test nights
  (`WINDOW_ERRORS`). That is all the training knows of them.
