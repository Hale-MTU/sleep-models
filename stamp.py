"""What a generated file says of where it came from."""
import os, subprocess


def commit():
    """This repository's commit, for the file to name; marked when there are changes on top."""
    def git(*a): return subprocess.run(["git", "-C", os.path.dirname(os.path.abspath(__file__)), *a], capture_output=True, text=True, check=True).stdout.strip()
    return git("rev-parse", "--short=10", "HEAD") + (" with changes" if git("status", "--porcelain", "--untracked-files=no") else "")


BIDSLEEP = "BIDSleep 1.0.1 (PhysioNet, doi:10.13026/rees-1092, ODC-By 1.0)"
SLEEP_ACCEL = "sleep-accel 1.0.0 (Walch 2019, PhysioNet, ODC-By 1.0)"
NEWCASTLE = "Newcastle 2015 (doi:10.5281/zenodo.1160410, CC BY 4.0)"
DREAMT = "DREAMT 2.2.0 (PhysioNet, Restricted Health Data License 1.5.0)"
