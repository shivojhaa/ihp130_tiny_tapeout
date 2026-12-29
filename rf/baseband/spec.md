# baseband

Transimpedance amplifier and limiter, one channel each for I and Q.

| Fixed by the link | Value |
|---|---|
| Data | 500 Mb/s NRZ per channel |
| Bandwidth | about 350 MHz |

| To choose | Target | Post-layout result |
|---|---|---|
| Transimpedance gain | TBD | |
| Input-referred noise | TBD | |
| Output swing into the slicer | TBD | |
| Low-frequency cutoff | TBD | |
| I to Q delay mismatch | TBD | |

The packet format has no line coding, so long runs of equal bits are possible. An AC-coupled path or offset loop with too high a cutoff will drift during them.

Deliver: eye diagrams, group delay.
