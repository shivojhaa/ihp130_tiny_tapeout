# slicer

One latching comparator each for I and Q.

| Fixed by the link | Value |
|---|---|
| Sample rate | 500 MS/s, 2 ns per symbol |
| Output | CML, to `deser` |

| To choose | Target | Post-layout result |
|---|---|---|
| Input sensitivity | TBD | |
| Input offset | TBD | |
| Sampling phase and its margin | TBD | |

Blocked by [decision 1](../../docs/decisions.md): the 500 MHz sampling clock has no source yet.

Deliver: bit decisions at the packet level, which become the golden vectors.
