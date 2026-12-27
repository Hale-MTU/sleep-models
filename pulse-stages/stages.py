"""BIDSleep's and DREAMT's nights as a tracker would have recorded them, the model's inputs, and how it is scored.

Stages: D (N3), L (N1 and N2), R, W. The trees' classes are in that order.
"""
import glob, os
from datetime import datetime
from zoneinfo import ZoneInfo
import numpy as np, pandas as pd, scipy.io
from sklearn.ensemble import HistGradientBoostingClassifier

CLASSES = np.array(list("DLRW"))
STAGE = {0: "W", 1: "L", 2: "L", 3: "D", 4: "R"}
EVERY = 68.0  # seconds between two readings, as the tracker's
# How far PulseNight's window lay from the labels' first and last sleep on 20 nights, in minutes: the
# training windows are off in the same way.
WINDOW_ERRORS = [(-34, 0), (-71, 28), (-13, -6), (-8, 19), (-69, 1), (-16, 6), (-5, 5), (-15, 0), (-3, -12), (-13, -36),
                 (-17, 3), (-9, 92), (-15, 2), (-83, -6), (-92, 2), (-20, 10), (-4, -37), (-75, -2), (-72, 1), (-50, 123)]


def rolled(x, width, how, least=1):
    return getattr(pd.Series(x).rolling(width, center=True, min_periods=least), how)().to_numpy()


def features(bpm, onset, end):
    """What the trees read of the minutes [onset, end) of a grid with a pulse or NaN a minute.

    Every heart rate feature is ranked within the night. PulseStageModel.kt computes the same.
    """
    x = pd.Series(bpm).interpolate(limit_direction="both").to_numpy()
    n = len(x); at = np.arange(n)
    mean = {w: rolled(x, w, "mean") for w in (5, 11, 21, 31, 61, 91)}
    sd = {w: np.nan_to_num(rolled(x, w, "std", 2)) for w in (5, 11, 31)}
    jump = np.abs(np.diff(x, prepend=x[0]))
    f = {"pulse": x}
    for w in (5, 11, 31): f[f"mean{w}"] = mean[w]; f[f"sd{w}"] = sd[w]
    f["mean5-21"] = mean[5] - mean[21]
    f["sd of mean5-21"] = np.nan_to_num(rolled(f["mean5-21"], 11, "std", 2))
    f["change over 10 before"] = np.where(at >= 10, x - x[np.maximum(at - 10, 0)], 0.0)
    f["mean61"] = mean[61]; f["mean11-61"] = mean[11] - mean[61]; f["mean21-91"] = mean[21] - mean[91]
    for w in (11, 21, 41): f[f"jump{w}"] = rolled(jump, w, "mean")
    f["above min11"] = x - rolled(x, 11, "min")
    f["range31"] = rolled(x, 31, "max") - rolled(x, 31, "min")
    f["change over 10 after"] = np.where(at < n - 10, x[np.minimum(at + 10, n - 1)] - x, 0.0)
    for k in (5, 10, 20):
        before, after = np.maximum(at - k, 0), np.minimum(at + k, n - 1)
        f[f"sd11 {k} before"] = sd[11][before]; f[f"sd11 {k} after"] = sd[11][after]
        f[f"mean11 {k} before"] = mean[11][before]; f[f"mean11 {k} after"] = mean[11][after]
    F = pd.DataFrame(f).iloc[onset:end].round(6).rank(pct=True)  # rounded: float noise must not break ties
    F["hours since onset"] = np.arange(end - onset) / 60.0
    F["hours to end"] = np.arange(end - onset, 0, -1) / 60.0
    return F.reset_index(drop=True)


def thin(t, bpm, phase):
    keep, last = [], t[0] + phase - EVERY
    for i, x in enumerate(t):
        if x - last >= EVERY: keep.append(i); last = x
    return t[keep], bpm[keep]


def grid(t, bpm, lo, hi):
    return pd.Series(bpm).groupby(np.floor(t / 60).astype(int)).mean().reindex(range(lo, hi)).to_numpy(float)


def pulses(path):
    """The rows that are a time and a pulse a person can have: one file has a broken line."""
    rows = []
    for line in open(path, errors="replace"):
        try: t, b = map(float, line.split(","))
        except ValueError: continue
        if 1.5e9 < t < 1.9e9 and 25 <= b <= 230: rows.append((t, b))
    return np.array(sorted(rows)).reshape(-1, 2)


def night(path):
    """One BIDSleep night: the features of its window's minutes, their stages (None where unlabelled) and the epochs."""
    person, number = path.split("/")[-3:-1]
    m = scipy.io.loadmat(path); label = m["expert_label"].ravel()
    began = datetime.strptime(str(m["recStart"][0]), "%Y-%m-%d %H:%M:%S").replace(tzinfo=ZoneInfo("America/New_York")).timestamp()
    h = pulses(path.replace("labels.mat", "hr.csv")); h[:, 0] -= began
    h = h[(h[:, 0] > -3 * 3600) & (h[:, 0] < len(label) * 30 + 3 * 3600)]
    epochs = pd.DataFrame({"m": np.arange(len(label)) // 2, "y": [STAGE.get(int(v)) for v in label]}).dropna()
    return tracked(person, h, epochs, int(person[-2:]) * 10 + int(number))


def dreamt_night(path):
    """One DREAMT night (data-sets/dreamt_compact.py), as [night]. What it has before the lights went out has no stage."""
    r = pd.read_csv(path, usecols=["TIMESTAMP", "HR", "Sleep_Stage"]); person = os.path.basename(path)[:-4]
    h = r.dropna(subset=["HR"]); h = h[h.HR.between(25, 230)][["TIMESTAMP", "HR"]].to_numpy(float)
    e = r.groupby((r.TIMESTAMP // 30).astype(int)).Sleep_Stage.agg(lambda x: x.iloc[len(x) // 2])
    epochs = pd.DataFrame({"m": e.index // 2, "y": e.map({"W": "W", "N1": "L", "N2": "L", "N3": "D", "R": "R"}).to_numpy(object)}).dropna().reset_index(drop=True)
    return tracked("dreamt-" + person, h, epochs, 10_000 + int(person[1:]))


def tracked(person, h, epochs, seed):
    """A night of pulses [h] (seconds, bpm) thinned to a tracker's, in a window as far off as PulseNight's are."""
    asleep = epochs[epochs.y != "W"].m
    if len(h) < 500 or len(asleep) < 300: return None
    rng = np.random.default_rng(seed)
    early, late = WINDOW_ERRORS[rng.integers(len(WINDOW_ERRORS))]
    lo, hi = int(h[0, 0] // 60), int(h[-1, 0] // 60) + 1
    onset, end = max(asleep.iloc[0] + early, lo), min(asleep.iloc[-1] + 1 + late, hi)
    if end - onset < 180: return None
    g = grid(*thin(h[:, 0], h[:, 1], float(rng.integers(0, 60))), lo, hi)
    if np.mean(~np.isnan(g[onset - lo:end - lo])) < 0.6: return None
    y = epochs.groupby("m").y.first().reindex(range(onset, end)).to_numpy(object)
    return dict(person=person, onset=onset, end=end, X=features(g, onset - lo, end - lo), y=y, epochs=epochs)


def paths(root): return sorted(glob.glob(os.path.join(root, "*", "*", "labels.mat")))


def nights(bidsleep, dreamt=None):
    """Every night fit to train on: BIDSleep's, and DREAMT's where its folder is given."""
    from joblib import Parallel, delayed
    jobs = [delayed(night)(p) for p in paths(bidsleep)]
    if dreamt: jobs += [delayed(dreamt_night)(p) for p in sorted(glob.glob(os.path.join(dreamt, "S???.csv")))]
    return [n for n in Parallel(8)(jobs) if n]


SETTINGS = dict(max_iter=150, learning_rate=0.07, max_leaf_nodes=7, min_samples_leaf=100, l2_regularization=1.0)
ALPHA, SMOOTH = 0.75, 5


def fit(nights, columns=None, **settings):
    """The trees, and what is added to their scores: ALPHA of the log of how common each stage was."""
    known = [pd.notna(n["y"]) for n in nights]
    X = pd.concat([n["X"][k] for n, k in zip(nights, known)]); y = np.concatenate([n["y"][k] for n, k in zip(nights, known)]).astype(str)
    if columns: X = X[columns]
    m = HistGradientBoostingClassifier(**{**SETTINGS, **settings}, class_weight="balanced", early_stopping=False, random_state=0).fit(X, y)
    assert list(m.classes_) == list(CLASSES)
    return m, np.log(pd.Series(y).value_counts(normalize=True).sort_index().to_numpy())


def staged(scores, smooth=SMOOTH):
    p = np.exp(scores - np.logaddexp.reduce(scores, axis=1, keepdims=True))
    return CLASSES[np.stack([rolled(p[:, c], smooth, "mean") for c in range(4)], 1).argmax(1)]


def kappa(y, p):
    M = np.array([[np.sum((y == a) & (p == b)) for b in CLASSES] for a in CLASSES], float); n = M.sum()
    pe = (M.sum(0) * M.sum(1)).sum() / n**2
    return (np.trace(M) / n - pe) / (1 - pe)


def said(night, stages):
    """The epochs' true stages and what was said of them: outside the window, awake."""
    m = night["epochs"].m.to_numpy(); inside = (m >= night["onset"]) & (m < night["end"])
    p = np.full(len(m), "W", object); p[inside] = stages[m[inside] - night["onset"]]
    return night["epochs"].y.to_numpy(object), p


def report(name, pairs):
    y, p = (np.concatenate(v) for v in zip(*pairs))
    print(f"{name:28} {len(pairs)} nights, accuracy {np.mean(y == p):.2f}, kappa {kappa(y, p):.3f}; " + ", ".join(
        f"{c} recall {np.mean(p[y == c] == c):.2f} precision {np.mean(y[p == c] == c):.2f} share {np.mean(p == c):.2f} of {np.mean(y == c):.2f}" for c in CLASSES), flush=True)
