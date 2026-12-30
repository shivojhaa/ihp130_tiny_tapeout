# RF front end

Owner: shivojhaa. Everything from the antenna pad to the 1.2 V bits that enter `dsp_top`.

```
RF in ─ lna ─ iq_mixer ─ baseband ─ slicer ─ deser ─ clk_dsp, rx_i, rx_q ─► dsp_top
                 │
              lo_chain ─ pa ─ RF out   (transmit source undecided)
```

## Numbers that follow from the system

| | Value | From |
|---|---|---|
| Design band | 80–84 GHz | Project choice |
| Carrier | 82 GHz | Band centre |
| Signal bandwidth | 1 GHz between nulls, 81.5–82.5 GHz | 500 MBaud QPSK, unshaped |
| LO source | 41 GHz (×2), 27.333 GHz (×3) or 13.667 GHz (×6) | 82 GHz direct conversion |
| Baseband | 500 Mb/s on each of I and Q, about 350 MHz of bandwidth | 0.7 × symbol rate |
| Noise floor | −87 dBm | kT × 500 MHz |
| SNR for BER 1e-6 | 13.5 dB | Uncoded QPSK, ideal receiver |
| Sensitivity | −73.5 dBm + NF + implementation loss | The two lines above |

## Blocks

Each folder has a `spec.md` with what the link fixes and what is still yours to choose. Fill in the TBDs before drawing the block; they become the paper's comparison table.

| Block | Job |
|---|---|
| [`lna`](lna/spec.md) | Low-noise gain at 80–84 GHz |
| [`iq_mixer`](iq_mixer/spec.md) | Down-convert to I and Q |
| [`lo_chain`](lo_chain/spec.md) | Multiply to 82 GHz, split into 0° and 90° |
| [`pa`](pa/spec.md) | Transmit power |
| [`baseband`](baseband/spec.md) | TIA and limiter |
| [`slicer`](slicer/spec.md) | Latching comparators, 500 MS/s |
| [`deser`](deser/spec.md) | 1:8 demux, ÷8 clock, CML to 1.2 V CMOS |

Settle [decision 1](../docs/decisions.md), carrier and clock recovery, before `lo_chain` and `deser`. It can add a tuning port to one and a clock input to the other.

## Where files go

Create these inside a block folder as you need them:

| Folder | Contents |
|---|---|
| `sch/` | Xschem schematics and symbols, or the ADS workspace |
| `sim/` | Testbenches |
| `layout/` | GDS, one top cell named after the block |
| `em/` | EM setup scripts and geometry, plus the resulting `.sNp` |

Finished hand-offs for chip assembly go in `rf/release/`.

Commit setups and final S-parameters, not raw simulator output; `.gitignore` already skips that.

**ADS.** The open PDK has no ADS kit. [`ads/`](ads/README.md) has its npn transistors as Verilog-A files that ADS can load, with steps and numbers to check against. IHP supplies a full kit separately under its own terms, so never commit any part of it: this repo is public. Export the netlist or `.sNp` as well, so the work can be read without ADS.

## First simulation

```bash
make rf-check
```

This runs an npn13G2 (4 emitters, V_CE 1.2 V) and writes `rf/testbench/npn13g2.s2p`. At the default bias it should print about:

| I_C | f_T | f_max | Gain at 82 GHz |
|---|---|---|---|
| 6.4 mA | 338 GHz | 445 GHz | 13 dB (MSG; the device is not unconditionally stable) |

This is the bare transistor model with no layout parasitics, so a real stage gets less. For noise figure, temperature or baseband work use the model in [`ads/`](ads/README.md#where-ngspice-is-wrong) instead: ngspice 47 has errors in its own. Change `vbe` and `nx` at the top of the file to look for a bias point.

## What mono needs from you

- [x] Port list: `dsp/rtl/dsp_top.v`
- [x] Sample packets: `vectors/`
- [x] Bounding box and facing edge: `docs/interface.md`
- [ ] Golden vectors from post-EM waveforms (clean, noisy, burst fade), in the format of `vectors/sample_packets.hex`
