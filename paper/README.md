# Paper

IEEE conference format, 4 to 5 pages. mono is first author, shivojhaa co-author.

| Part | Author | Length |
|---|---|---|
| Architecture, Verilog and LibreLane implementation, latency and error-rate comparison of the modes | mono | about 3.5 pages |
| RF front end and impairment modelling | shivojhaa | about 1.5 pages |

State the assumptions from [`docs/decisions.md`](../docs/decisions.md), above all how the carrier and symbol clock are recovered.

## The claim

A trading receiver that fires from the packet's first word. The word is a chirp that carries the instrument and the direction of the trade, so it also does the preamble's job. The header and the CRC then confirm or cancel.

At 1 bad bit in 100, against the best mode without chirp (mode 2):

| | Mode 2 | Chirp mode |
|---|---|---|
| Trigger, packet on the boundary | 32 ns | 16 ns |
| False triggers per packet | 1 in 51,000 | 1 in 17 million |
| Real trades that do not trigger early | 1.1% | 0.05% |

`python3 paper/error_rates.py` calculates the last two rows for several error rates. The simulated points still have to be made.

## What is already known, and must be cited

- **Firing early and cancelling later.** Eurex has had rules on ["speculative triggering"](https://www.eurex.com/ex-en/find/circulars/circular-1752276) since 2020. Do not claim it as new.
- **Binary chirps**, the family our 16 words come from: [Binary Subspace Chirps](https://arxiv.org/pdf/2102.12384).
- **Preambles that carry data:** [US 6,947,489](https://patents.google.com/patent/US6947489B2/en).
- **Fewer bits for likelier trades:** [US 11,374,679](https://patents.google.com/patent/US11374679B2/en).

We found nothing that combines these in a trading receiver, but IEEE Xplore has not been searched yet. Do that before writing the introduction.
