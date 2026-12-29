# iq_mixer

Direct down-conversion of 82 GHz to I and Q.

| Fixed by the link | Value |
|---|---|
| RF | 81.5–82.5 GHz signal, 80–84 GHz band |
| LO | 82 GHz, 0° and 90° |
| Baseband | about 350 MHz per channel |

| To choose | Target | Post-EM result |
|---|---|---|
| Conversion gain | TBD | |
| Noise figure | TBD | |
| I/Q gain and phase error | TBD | |
| LO drive | TBD | |
| LO leakage to RF | TBD | |

LO leakage mixes with itself and leaves a DC offset at the slicer. Decide with `baseband` where that offset is removed.

Deliver: conversion gain and I/Q error over the band, for the impairment model.
