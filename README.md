# sleep-models

The training behind the sleep models in
[health-calculations](https://github.com/Hale-MTU/health-calculations), the library OpenVitals and
[OpenWatch](https://github.com/Hale-MTU/OpenWatch) share. The library holds what runs on the watch and
the phone and what tests it: the models in plain Kotlin, their trees and the parity fixtures. How the
trees came to be is here.

| Folder | What it trains | For | By |
|---|---|---|---|
| `sleep-wake/` | `SleepWakeModel`: asleep or awake each minute, also with the pulse or the movement missing | Wear OS watches | datend3nker |
| `sleep-stages/` | `SleepStageModel`: deep, light, REM or awake from movement and heart rate | Wear OS watches | datend3nker |
| `pulse-stages/` | `PulseStageModel`: the same from a heart rate about once a minute and nothing else | Fitbit trackers | mmarca-tech, after `sleep-stages/` |
| `data-sets/` | fetches the datasets | | |

`health-calculations/` is a submodule: each model is trained against a pinned commit of the library.
Clone with `--recurse-submodules`.

## Datasets

None is in this repository. Of DREAMT nothing made of a single person's night may be either: not its
minutes, not its features, not its stages. Its agreement forbids passing them on.

| Set | What | Licence |
|---|---|---|
| [DREAMT 2.2.0](https://physionet.org/content/dreamt/2.2.0/) | Empatica E4 with polysomnography, 100 nights | PhysioNet Restricted Health Data License 1.5.0: sign its agreement, download under your own login |
| [sleep-accel 1.0.0](https://physionet.org/content/sleep-accel/1.0.0/) | Apple Watch with polysomnography, 31 nights (Walch 2019) | ODC-By 1.0 |
| [BIDSleep 1.0.1](https://doi.org/10.13026/rees-1092) | Apple Watch with an EEG headband's stages, 253 nights of 47 people | ODC-By 1.0 |
| [Newcastle 2015](https://doi.org/10.5281/zenodo.1160410) | GENEActiv with polysomnography, 28 nights, no heart rate | CC BY 4.0 |

    data-sets/fetch_bidsleep.sh DATA/bidsleep   # 45 MB: the heart rates and the labels
    data-sets/fetch_dreamt.sh DATA              # about 13 hours: PhysioNet gives some 0.3 MB/s, and 14 GB pass through

## A new model

    ./train_all.sh DATA OUT LIBRARY             # all three, into a checkout of health-calculations
    DREAMT=no ./train_all.sh DATA OUT LIBRARY   # from the sets under an open licence alone

    ./end_to_end.sh DATA OPENWATCH OUT          # the whole Wear OS night on people the trees never saw

Each folder's README has the steps by hand, and those that fill DATA. Trees trained on DREAMT are for your own
computer until PhysioNet or its authors say in writing that they may be passed on: its licence allows
research and says nothing of trained models. Then open a pull request in health-calculations with the trees,
the parity fixture and any change to the features. The generated file names this repository, the commit
it was trained at and the datasets.

## The whole night, before and after (2026-12-27)

`end_to_end.sh` on sleep-accel's 31 nights against polysomnography, trained without DREAMT. Before is
health-calculations 8920802, whose estimator is rules throughout.

| The watch has | | Nights found | Stages, kappa | Asleep or awake, kappa | Asleep, minutes off | Deep, minutes off | REM, minutes off |
|---|---|---|---|---|---|---|---|
| movement and heart rate | before | 30 of 31 | 0.31 | 0.45 | 35 | 33 | 28 |
| movement and heart rate | after | 30 of 31 | 0.42 | 0.46 | 34 | 29 | 30 |
| movement alone | before | 22 of 31 | 0.12 | 0.12 | 175 | 39 | 65 |
| movement alone | after | 29 of 31 | 0.18 | 0.29 | 68 | 30 | 45 |
| heart rate alone | before | 30 of 31 | 0.17 | 0.09 | 47 | 41 | 33 |
| heart rate alone | after | 30 of 31 | 0.25 | 0.06 | 52 | 38 | 67 |

With movement and heart rate the stages are better on 24 nights and worse on 6. With the heart rate alone (the
arm read as still all night) REM is overestimated more than before.

## Licence

AGPL-3.0-or-later, as the library's. `sleep-wake/` and `sleep-stages/` come from
[datend3nker's fork](https://github.com/datend3nker/health-calculations), with their history.
