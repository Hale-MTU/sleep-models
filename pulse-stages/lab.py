"""python lab.py BIDSLEEP_DIR SLEEP_ACCEL_DIR [DREAMT_DIR]

The model against polysomnography it never saw: trained on BIDSleep (and DREAMT, when given), scored on the sleep-accel nights
(Walch 2019) in lab_windows.csv, the windows health-calculations' PulseNight gave them, in minutes
after the recording began. Not for choosing settings: that is what the people left out of BIDSleep are for.
"""
import os; os.environ.setdefault("OMP_NUM_THREADS", "8")
import sys
import numpy as np, pandas as pd
from stages import *

LAB = {0: "W", 1: "L", 2: "L", 3: "D", 4: "D", 5: "R"}
bids, lab = sys.argv[1:3]
model, prior = fit(nights(bids, *sys.argv[3:4]))
pairs = []
for w in pd.read_csv(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lab_windows.csv")).itertuples():
    h = np.loadtxt(f"{lab}/heart_rate/{w.subject}_heartrate.txt", delimiter=","); h = h[np.argsort(h[:, 0])]; h = h[h[:, 0] > -3 * 3600]
    y = np.loadtxt(f"{lab}/labels/{w.subject}_labeled_sleep.txt"); y = y[y[:, 1] >= 0]
    lo, hi = min(int(h[0, 0] // 60), w.onset), max(int(h[-1, 0] // 60) + 1, w.end)
    X = features(grid(*thin(h[:, 0], h[:, 1], 0.0), lo, hi), w.onset - lo, w.end - lo)
    epochs = pd.DataFrame({"m": (y[:, 0] // 60).astype(int), "y": [LAB[int(k)] for k in y[:, 1]]})
    pairs.append(said(dict(onset=w.onset, end=w.end, epochs=epochs), staged(model.decision_function(X) + ALPHA * prior)))
report("polysomnography", pairs)
