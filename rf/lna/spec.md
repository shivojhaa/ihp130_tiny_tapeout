# lna

Low-noise gain at 80–84 GHz, from the RF pad to the mixer.

| Fixed by the link | Value |
|---|---|
| Band | 80–84 GHz |
| Source impedance | 50 Ω, including the pad |
| Control | `rf_gain_ctrl[3:0]`, static 1.2 V CMOS, if the gain steps live here |

| To choose | Target | Post-EM result |
|---|---|---|
| Gain | TBD | |
| Noise figure | TBD | |
| Input match | TBD | |
| Input P1dB | TBD | |
| Supply and power | TBD | |

Deliver: `.s2p`, noise figure against frequency, group delay.
