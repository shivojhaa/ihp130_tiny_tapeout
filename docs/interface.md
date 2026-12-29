# RF ↔ DSP interface

The contract between `rf/` and `dsp/`. Change it only when both of us agree, and change `dsp/rtl/dsp_top.v` and `vectors/gen_packets.py` in the same pull request.

## Signals crossing the boundary

All signals are 1.2 V CMOS.

| Signal | Driven by | Meaning |
|---|---|---|
| `clk_dsp` | RF (÷8 divider) | 62.5 MHz, the only clock in the DSP |
| `rx_i[7:0]`, `rx_q[7:0]` | RF (deserializer) | 8 QPSK symbols per clock, hard-sliced |
| `rx_valid` | RF | 1 when the front end is active. The brief gives it no source; tie it high until the RF side has a signal detector |
| `rf_gain_ctrl[3:0]` | DSP | Static, set over SPI |
| `rf_bias_trim[7:0]` | DSP | Static, set over SPI |
| `rf_loopback_en` | DSP | Static, set over SPI |

The remaining `dsp_top` ports go to pads. `rst_n` comes from a pad.

**Bit order.** Bit 7 is the oldest symbol and bit 0 the newest. The DSP packs them as `{rx_i[7], rx_q[7], ..., rx_i[0], rx_q[0]}`, so I is the more significant bit of each symbol. Where the 8-symbol boundary falls relative to a packet is arbitrary.

**Timing.** The deserializer updates `rx_*` on the falling edge of `clk_dsp`, and the DSP samples on the rising edge. That leaves about 8 ns on each side.

## Packet

64 bits, sent most significant bit first, 16 bits per clock.

| Word | Bits | Content |
|---|---|---|
| 0 | `[15:0]` | Preamble `16'hEB90` |
| 1 | `[15:13]` | Instrument ID |
| 1 | `[12:5]` | Price delta, two's complement |
| 1 | `[4:0]` | Hamming bits: `{p8, p4, p2, p1, p0}` |
| 2 | `[15:8]` | Quantity |
| 2 | `[7:0]` | Sequence number |
| 3 | `[15:0]` | CRC-16 over Word 1, then Word 2 |

**Hamming(16,11).** Even parity. Each bit of Word 1 has a Hamming position:

| Position | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9–15 |
|---|---|---|---|---|---|---|---|---|---|---|
| Word 1 bit | 0 (`p0`) | 1 (`p1`) | 2 (`p2`) | 5 | 3 (`p4`) | 6 | 7 | 8 | 4 (`p8`) | same number |

The syndrome is the XOR of the positions of all 1 bits. `overall_parity` is the XOR of all 16 bits.

| `overall_parity` | Syndrome | Meaning |
|---|---|---|
| 0 | 0 | No error |
| 1 | any | One flip, at position = syndrome. Syndrome 0 means `p0` itself flipped |
| 0 | not 0 | Two flips: raise `double_err`, do not trigger |

**CRC-16/CCITT-FALSE.** Polynomial `0x1021`, initial value `0xFFFF`, no bit reflection, no final XOR. The ASCII string `123456789` gives `0x29B1`.

## Modes

A header *hits* when `instr_id == cfg_target_id` and `price_delta >= cfg_price_thresh`, both prices signed.

| `cfg_mode` | `spec_trigger` | `commit_ok` | `abort_cancel` |
|---|---|---|---|
| `00` Speculative | raw header hits | hit and CRC good | hit and CRC bad |
| `01` Safe | never | hit and CRC good | never |
| `10` Speculative + Hamming | corrected header hits, no `double_err` | hit and CRC good | hit and CRC bad |
| `11` Bypass | never | never | never |

In mode `10` the CRC runs over the **corrected** Word 1. Over the raw word, every packet Hamming repairs would fail its CRC and be aborted.

## SPI registers

One transfer is 16 bits while `spi_cs_n` is low, most significant bit first, sampled on the rising edge of `spi_sclk`: 1 write bit, 7 address bits, 8 data bits. For a read, the data comes back on `spi_miso` during the last 8 bits. Keep `spi_sclk` at 5 MHz or below.

| Address | Contents | After reset |
|---|---|---|
| 0 | `cfg_mode` in bits 1:0 | 0 |
| 1 | `cfg_target_id` in bits 2:0 | 0 |
| 2 | `cfg_price_thresh` | `0x7F` (+127) |
| 3, 4 | `cfg_preamble`, high then low byte | `0xEB90` |
| 5 | `rf_loopback_en` in bit 4, `rf_gain_ctrl` in bits 3:0 | 0 |
| 6 | `rf_bias_trim` | 0 |
| 8, 9 | `cnt_packets`, high then low byte, read-only | 0 |
| 10, 11 | `cnt_triggers` (counts `spec_trigger`), read-only | 0 |
| 12, 13 | `cnt_aborts`, read-only | 0 |
| 14, 15 | `cnt_hamming_fixes` (mode `10` only), read-only | 0 |
| 16, 17 | `ts_start`, read-only | 0 |
| 18, 19 | `ts_spec`, read-only | 0 |
| 20, 21 | `ts_commit`, read-only | 0 |

Timestamps count 16 ns clocks and wrap after about 1 ms. Stop the packets before reading a counter or timestamp: the two bytes are read separately and could change in between.

## Layout

| Item | Value |
|---|---|
| Size | 250 × 250 µm maximum |
| Metals | Metal1–Metal5, including power straps. TopMetal1 and TopMetal2 belong to the RF side |
| West edge | Everything from and to the RF side |
| East edge | Trigger outputs |
| South edge | Reset and SPI |
| North edge | Debug bus |

`dsp/pnr/config.yaml` and `dsp/pnr/pins.cfg` implement this.
