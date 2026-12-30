#!/usr/bin/env python3
"""Check the Verilog-A models against IHP's own transistor models, in ngspice.

    make ads-check        # from the repo root, inside the tool container

All three devices, over size, corner, temperature, bias and frequency:

1. Self-heating off: both models side by side.
2. Self-heating on: the new model heats itself; IHP's model has self-heating
   off and is held at the junction temperature that the new model reports.
3. The new model against its own equations: slope of the DC curve against
   1 kHz AC, and C dT/dt = P - T/R with IHP's R and C during a pulse.

IHP's model with self-heating on is not a usable reference, because ngspice 47
has errors in its built-in VBIC. README.md lists them.
"""
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
LIB = Path(os.environ.get("PDK_ROOT", "/foss/pdks")) / "ihp-sg13g2/libs.tech/ngspice/models/cornerHBT.lib"
CORNERS = ("hbt_typ", "hbt_bcs", "hbt_wcs")
CONDITIONS = (("hbt_typ", -40), ("hbt_typ", 27), ("hbt_typ", 125), ("hbt_bcs", 27), ("hbt_wcs", 27))
SIZES = {  # device: ((Nx, le in um), ...), collector voltage, base voltages for AC
    "npn13G2": (((1, None), (4, None), (10, None)), 1.2, (0.75, 0.85, 0.92)),
    "npn13G2l": (((1, 1.0), (4, 2.5)), 1.2, (0.75, 0.85, 0.92)),
    "npn13G2v": (((1, 1.0), (4, 5.0)), 1.8, (0.70, 0.78, 0.84)),
}
LIMITS = {  # largest allowed difference; 0.1% where nothing is given
    "1 Base current against V_BE": 2e-3,   # avalanche current is rounded differently, 2 ppm of I_C
    "1 Noise, 10 Hz to 400 GHz": 5e-3,     # noise formula of rci near saturation
    "1 Switching on and off": 5e-3,        # time steps on the 20 ps edges
}

HEAD = """* {title}
.lib {folder}/corners.lib {corner}
.param tf_temp={ambient}
.options temp={temp} reltol=1e-9 abstol=1e-14 vntol=1e-12 gmin=1e-16
.model va {device} Nx={nx} {le} corner={number} gmin=1e-16 selft={selft} {extra}
Vb b 0 dc {vb} ac 0
Vc c 0 dc {vc} ac 0
{line}
.control
pre_osdi {folder}/{device}.osdi
set wr_singlescale
set wr_vecnames
set numdgt=12
"""
# For noise: 50 ohm source, and a load too small to push the device into saturation
LOADED = "Rb b b2 50\nRc c c2 2\n"
LINES = {"ihp": "X1 c b 0 0 {device} Nx={nx} {le} selft={selft} {extra}", "va": "N1 c b 0 0 va"}
YPAR = """alter Vb ac 1
alter Vc ac 0
ac {sweep}
wrdata y1 i(Vb) i(Vc)
alter Vb ac 0
alter Vc ac 1
ac {sweep}
wrdata y2 i(Vb) i(Vc)
"""


def prepare(folder):
    """Compile the models, and copy IHP's library with two additions."""
    cards = (LIB.parent / "sg13g2_hbt_mod.lib").read_text(encoding="latin-1").replace("\r", "")
    # xrb and xrc are the temperature exponents of the whole base and collector
    # resistance (see the CMC source). ngspice 47 applies them to rbx and rcx only,
    # unless the others are given too.
    cards, a = re.subn(r"^\+ *xrb *= *(\S+)", r"\g<0>\n+ xrbi = \1", cards, flags=re.M)
    cards, b = re.subn(r"^\+ *xrc *= *(\S+)", r"\g<0>\n+ xrci = \1\n+ xrbp = \1", cards, flags=re.M)
    # tf follows the ambient temperature, also when the device is held at another one.
    cards, c = re.subn(r"\btemper\b", "tf_temp", cards)
    if not a == b == c == 6:
        raise SystemExit(f"IHP's library has changed: {a}, {b}, {c} edits instead of 6")
    corners = LIB.read_text(encoding="latin-1").replace("\r", "")
    Path(folder, "cards.lib").write_text(cards)
    Path(folder, "corners.lib").write_text(
        corners.replace(".include sg13g2_hbt_mod.lib", f".include {folder}/cards.lib"))
    for device in SIZES:
        try:
            subprocess.run(["openvaf-r", str(HERE / f"{device}.va"), "-o", f"{folder}/{device}.osdi"],
                           check=True, capture_output=True, text=True)
        except FileNotFoundError:
            raise SystemExit("openvaf-r not found: run this inside the tool container")
        except subprocess.CalledProcessError as error:
            raise SystemExit(error.stderr)


def spice(folder, kind, case, commands, files, vb, vc, selft, ambient=None, extra="", loaded=False):
    """Run one model through ngspice and return the tables it wrote."""
    device, (nx, le), corner, temp = case
    values = dict(folder=folder, device=device, nx=nx, corner=corner, temp=temp, selft=selft, vb=vb, vc=vc,
                  ambient=temp if ambient is None else ambient, number=CORNERS.index(corner),
                  le=f"le={le}u" if le else "", extra=extra, title=f"{kind} {case}")
    work = Path(tempfile.mkdtemp(dir=folder))
    line = LINES[kind].format(**values)
    if loaded:
        line = LOADED + line.replace("1 c b ", "1 c2 b2 ")
    text = HEAD.format(line=line, **values)
    (work / "t.sp").write_text(text + commands + ".endc\n.end\n")
    log = subprocess.run(["ngspice", "-b", "t.sp"], cwd=work, capture_output=True, text=True)
    try:
        return [np.atleast_2d(np.loadtxt(work / f, skiprows=1)) for f in files]
    except (OSError, ValueError):
        raise SystemExit(f"{kind} {case} failed\n{log.stdout[-2000:]}{log.stderr[-2000:]}")


def thermal(folder, case):
    """IHP's thermal resistance and capacitance for one device."""
    device, (nx, le) = case[:2]
    body = Path(folder, "cards.lib").read_text().split(f".subckt {device} c b e bn")[1].split(".ends")[0]
    return [eval(re.search(rf"^\+ *{key} *= *'(.+)'", body, re.M)[1], {"Nx": nx, "El": le, "selft": 1})
            for key in ("rth", "cth")]


def ypar(tables):
    """Y11, Y21, Y12, Y22 over frequency, from the two AC tables."""
    return np.array([-(t[:, i] + 1j * t[:, i + 1]) for t in tables for i in (1, 3)])


def worst(a, b, floor=0.0):
    """Largest relative difference. Values below floor are judged against floor."""
    return float((abs(a - b) / np.maximum(abs(a), floor)).max())


def check(folder, case):
    device, corner, temp = case[0], case[2], case[3]
    _, vce, biases = SIZES[device]
    top, out = biases[-1], []

    def pair(commands, files, vb, vc, **options):
        return [spice(folder, kind, case, commands, files, vb, vc, 0, **options) for kind in ("ihp", "va")]

    # 1. Self-heating off
    dc = f"dc Vb 0.5 {top} 0.02\nwrdata t i(Vc) i(Vb)\n"
    a, b = (t[0] for t in pair(dc, ["t"], 0.8, vce))
    out.append(("1 Collector current against V_BE", worst(a[:, 1], b[:, 1], 1e-9)))
    out.append(("1 Base current against V_BE", worst(a[:, 2], b[:, 2], 1e-9)))
    a, b = (t[0] for t in pair(f"dc Vc 0.1 {vce + 0.4} 0.1\nwrdata t i(Vc)\n", ["t"], top, vce))
    out.append(("1 Collector current against V_CE", worst(a[:, 1], b[:, 1])))
    for vb in biases:
        for extra, label in (("", "1 Y-parameters, 1 to 400 GHz"), ("sw_nqs=1", "1 Same, with excess phase")):
            a, b = (ypar(t) for t in pair(YPAR.format(sweep="dec 10 1g 400g"), ["y1", "y2"], vb, vce, extra=extra))
            out.append((label, worst(a, b)))
        # ngspice 47 gives rbp far too much noise, so compare everything else
        noise = "alter Vb ac 1\nnoise v(c2) Vb dec 5 10 400g 1\nsetplot noise1\nwrdata t onoise_spectrum onoise_{}\n"
        a, b = (spice(folder, kind, case, noise.format(rbp), ["t"], vb, vce, 0, loaded=True)[0]
                for kind, rbp in (("ihp", f"q.x1.q{device.lower()}_rbp"), ("va", "n1_rbp_thermal_noise")))
        a, b = (np.sqrt(t[:, 1] ** 2 - t[:, 2] ** 2) for t in (a, b))
        out.append(("1 Noise, 10 Hz to 400 GHz", worst(a, b)))
    # 2. Self-heating on, against IHP's model at the junction temperature
    for vb in biases:
        rise, *y = spice(folder, "va", case, "op\nwrdata rise v(n1#dt) i(Vc) i(Vb)\n" + YPAR.format(sweep="dec 10 50g 400g"),
                         ["rise", "y1", "y2"], vb, vce, 1)
        heat = rise[0, 1]
        hot = (device, case[1], corner, temp + heat)
        still, *z = spice(folder, "ihp", hot, "op\nwrdata t i(Vc) i(Vc) i(Vb)\n" + YPAR.format(sweep="dec 10 50g 400g"),
                          ["t", "y1", "y2"], vb, vce, 0, ambient=temp)
        out.append(("2 Currents with self-heating", worst(still[0, 2:4], rise[0, 2:4])))
        out.append(("2 Y-parameters, 50 to 400 GHz", worst(ypar(z), ypar(y))))
    # 3. Slope of the DC curves against the 1 kHz Y-parameters
    step, slopes = 1e-4, []
    for source, centre in (("Vb", top), ("Vc", vce)):
        t = spice(folder, "va", case, f"dc {source} {centre - step} {centre + step} {step}\nwrdata t i(Vb) i(Vc)\n",
                  ["t"], top, vce, 1)[0]
        slopes += [-(t[2, i] - t[0, i]) / (2 * step) for i in (1, 2)]
    y = ypar(spice(folder, "va", case, YPAR.format(sweep="lin 1 1k 1k"), ["y1", "y2"], top, vce, 1))[:, 0].real
    out.append(("3 Slope of the DC curve against AC", worst(np.array(slopes)[[1, 2, 3]], y[[1, 2, 3]])))
    if temp == 27 and corner == "hbt_typ":  # where ngspice's own self-heating is right
        a, b = (spice(folder, kind, case, dc, ["t"], 0.8, vce, 1)[0] for kind in ("ihp", "va"))
        out.append(("2 Self-heated current at 27 C", worst(a[:, 1], b[:, 1], 1e-9)))
        pulse = f"option reltol=1e-6\nalter @Vb[pulse] = [ 0.6 {top} 10p 20p 20p 1n 5n ]\ntran 10p 2n 0 10p\n"
        a, b = (t[0] for t in pair(pulse + "linearize i(Vc)\nwrdata t i(Vc)\n", ["t"], 0.6, vce))
        out.append(("1 Switching on and off", float(abs(a[:, 1] - b[:, 1]).max() / abs(a[:, 1]).max())))
        t = spice(folder, "va", case, pulse + "linearize i(Vc) i(Vb) v(n1#dt)\nwrdata t i(Vc) i(Vb) v(n1#dt)\n",
                  ["t"], 0.6, vce, 1)[0][5:100]
        r, c = thermal(folder, case)
        power = -t[:, 1] * vce - t[:, 2] * top - t[:, 3] / r
        out.append(("3 Heating obeys C dT/dt = P - T/R", worst(power[1:-1], c * np.gradient(t[:, 3], t[:, 0])[1:-1])))
    return [(label, value, case) for label, value in out]


def main():
    cases = [(d, size, *c) for d, (sizes, *_) in SIZES.items() for size in sizes for c in CONDITIONS]
    with tempfile.TemporaryDirectory() as folder:
        prepare(folder)
        with ThreadPoolExecutor(os.cpu_count()) as pool:
            results = [r for rows in pool.map(lambda c: check(folder, c), cases) for r in rows]
    table = {}
    for label, value, case in results:
        table[label] = max(table.get(label, (-1, None)), (value, str(case)))
    print(f"Largest difference over {len(cases)} combinations of size, corner and temperature")
    failed = False
    for label, (value, case) in sorted(table.items()):
        good = value < LIMITS.get(label, 1e-3)
        failed |= not good
        print(f"{'ok  ' if good else 'FAIL'} {label:<36} {100 * value:.4f}%   {case}")
    sys.exit(failed)


if __name__ == "__main__":
    main()
