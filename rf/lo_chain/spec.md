# lo_chain

Frequency multiplication up to 82 GHz, quadrature generation and LO buffers.

| Fixed by the link | Value |
|---|---|
| Output | 82 GHz, 0° and 90°, to `iq_mixer` |
| Input | 41 GHz (×2), 27.333 GHz (×3) or 13.667 GHz (×6) |

| To choose | Target | Post-EM result |
|---|---|---|
| Multiplication plan | TBD | |
| Input power | TBD | |
| Output power into the mixer | TBD | |
| Unwanted harmonics | TBD | |
| Output phase noise | TBD | |

Multiplying by N raises the source phase noise by 20·log10(N): 6 dB for ×2, 9.5 dB for ×3, 15.6 dB for ×6.

Blocked by [decision 1](../../docs/decisions.md): a carrier loop needs a tuning input here.

Deliver: output spectrum and phase-noise profile, for the impairment model.
