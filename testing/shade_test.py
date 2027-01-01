#!/usr/bin/env python3
"""Light and dark is one choice for all windows. Opens the windows of the Blood repos beside this one at once, out of sight, makes
one light and another one dark again with their own button, and looks whether all the others go along.

    shade_test.py [--pictures FOLDER] [NAME]...     by default all that are built, such as hcontacts hnav_happ

The choice is kept in a file of this test (HERO_THEME_ENV), so that of the person is not touched. Nothing is saved or sent.
"""
import argparse, io, os, sys, time
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from blood_ui import Ui, pixels

LIB = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CODE = os.path.dirname(LIB)
FILE = LIB + "/target/test_shade.env"
WINDOWS = {n: (r, p, []) for r, p, n in [(r, p, p) for r, p in [
    ("communicator", "hmail"), ("communicator", "hchat"), ("communicator", "hcal"), ("communicator", "hcontacts"),
    ("cad", "hcad_ui"), ("film", "hfilm_ui"), ("photo", "hphoto_ui"), ("vector", "hvector_ui"), ("video_director", "hvideo_ui"),
    ("music", "hmusic_ui"), ("freeflow", "hfreeflow_ui"), ("voice", "hvoice_ui"),
    ("whiteboard", "hboard_ui"), ("office", "hoffice"), ("navigator", "hnav")]]}
WINDOWS["hnav_happ"] = ("navigator", "hnav", ["--app", CODE + "/blood_reflex/services/hero_reflex/happs2/reflex", "--page", "map"])
# The apps whose window is a happ that hnav draws: REPO/services/SERVICE/happs2/HAPP
for p in ["blood_foundry/services/blood_foundry/happs2/foundry", "blood_lab/services/blood_lab/happs2/lab",
          "blood_planner/services/hero_planner/happs2/planner", "blood_business/services/hero_business/happs2/business",
          "blood_code/services/hero_code/happs2/code"]:
    WINDOWS[os.path.basename(p) + "_happ"] = ("navigator", "hnav", ["--app", f"{CODE}/{p}"])
# What is pressed: to light, and back. hnav has a menu for it.
FIRST, SECOND = ("hcontacts", ["Light"]), ("hnav_happ", ["Theme: Light", "Dark"])

a = argparse.ArgumentParser()
a.add_argument("--pictures")
a.add_argument("names", nargs="*")
a = a.parse_args()
names = [n for n in WINDOWS if (not a.names or n in a.names or n in (FIRST[0], SECOND[0]))]
absent = [n for n in names if not os.path.exists(f"{CODE}/blood_{WINDOWS[n][0]}/target/{WINDOWS[n][1]}")]
assert not {FIRST[0], SECOND[0]} & set(absent), f"build these first: {absent}"
names = [n for n in names if n not in absent]


def light(png):
    """How light a picture is, 0 to 255."""
    try:
        from PIL import Image
        g = list(Image.open(io.BytesIO(png)).convert("L").resize((64, 40)).tobytes())
    except ImportError:
        w, h, rows = pixels(png)
        g = [sum(rows[y][x]) / 3 for y in range(0, h, 20) for x in range(0, w, 20)]
    return sum(g) / len(g)


def open_one(n):
    repo, program, more = WINDOWS[n]
    ui, window = Ui(), "test_shade_" + n
    try: ui("ui_start", window=window, command=["/usr/bin/env", "HERO_THEME_ENV=" + FILE, f"{CODE}/blood_{repo}/target/{program}", *more, "--debug", window])
    except Exception as e: return n, None, str(e)[:300]
    return n, ui, ""


def look(what, dark):
    """All windows, after the time that they have to follow."""
    time.sleep(2.5)
    def one(n):
        try: png = open_ones[n].picture("ui_screenshot")
        except Exception as e: return n, str(e)[:200]
        if a.pictures: open(f"{a.pictures}/shade_{n}_{what}.png", "wb").write(png)
        l = light(png)
        return n, "" if (l < 105) == dark else f"is {'light' if dark else 'dark'} ({l:.0f}) and must be {'dark' if dark else 'light'}"
    with ThreadPoolExecutor(6) as pool: found = list(pool.map(one, open_ones))
    for n, why in found:
        if why: faults.append(f"{what}: {n} {why}")
    print(f"{what}: {sum(not w for _, w in found)} of {len(found)} windows are {'dark' if dark else 'light'}")


os.makedirs(LIB + "/target", exist_ok=True)
if a.pictures: os.makedirs(a.pictures, exist_ok=True)
open(FILE, "w").write("# kept\nTHEME_DARK=true\nTHEME_ACCENT=#059669\n")
faults, open_ones = [], {}
try:
    with ThreadPoolExecutor(6) as pool:
        for n, ui, why in pool.map(open_one, names):
            if ui: open_ones[n] = ui
            else: faults.append(f"{n} does not open: {why}")
    look("1_dark", True)
    for (n, buttons), what, dark in ((FIRST, "2_light", False), (SECOND, "3_dark", True)):
        for b in buttons: open_ones[n]("ui_click", on=b)
        look(what, dark)
        kept = open(FILE).read()
        # hnav writes the whole file again, with THEME_MODE too: the choice and the colour have to be right, not each byte.
        if not {f"THEME_DARK={str(dark).lower()}", "THEME_ACCENT=#059669"} <= set(kept.splitlines()): faults.append(f"{what}: the file has {kept!r}")
finally:
    for n, ui in open_ones.items():
        try: ui("ui_stop", window="test_shade_" + n)
        except Exception as e: faults.append(f"{n} does not stop: {str(e)[:120]}")
    os.remove(FILE)
for n in absent: print(f"not built, so not tested: {n}")
for f in faults: print("FAULT", f)
print("ok" if not faults else f"{len(faults)} faults")
sys.exit(bool(faults))
