# pa

Transmit power amplifier at 80–84 GHz.

Blocked by [decision 3](../../docs/decisions.md): the chip has no transmit data source yet. Until that is settled, treat this as a standalone test structure.

| Fixed by the link | Value |
|---|---|
| Band | 80–84 GHz |
| Load | 50 Ω, including the pad |
| Control | `rf_bias_trim[7:0]`, if the trim lives here |

| To choose | Target | Post-EM result |
|---|---|---|
| Saturated output power | TBD | |
| Output P1dB | TBD | |
| Gain | TBD | |
| Power-added efficiency | TBD | |
| Supply | TBD | |

Deliver: `.s2p`, power sweep at 82 GHz.
