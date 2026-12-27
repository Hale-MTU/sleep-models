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

Each folder's README has the steps by hand, and those that fill DATA. Trees trained on DREAMT are for your own
computer until PhysioNet or its authors say in writing that they may be passed on: its licence allows
research and says nothing of trained models. Then open a pull request in health-calculations with the trees,
the parity fixture and any change to the features. The generated file names this repository, the commit
it was trained at and the datasets.

## Licence

AGPL-3.0, as the library's. `sleep-wake/` and `sleep-stages/` come from
[datend3nker's fork](https://github.com/datend3nker/health-calculations), with their history.
