# Decisions

## Open

Listed in the order they block work.

### 1. Who recovers the carrier and the symbol clock? (RF, before the LO chain is specified)

The brief goes straight from the I/Q mixer to the slicers, and its ÷8 divider needs a 500 MHz symbol clock that no block produces. A receiver LO that is 10 ppm off at 82 GHz is off by 820 kHz. The constellation then turns 45°, enough to make every decision wrong, in about 150 ns: just over two packets.

- **State it as an assumption.** Both ends share one reference, so carrier and clock are locked. Simple, and honest if the paper says so.
- **Build it.** A Costas loop and clock recovery on the RF side. The LO chain then needs a tuning input.

Suggested: the assumption, unless the loop is meant to be part of the paper.

### 2. Who resolves the 90° phase ambiguity? (both, after 1)

A locked QPSK receiver can still settle 0°, 90°, 180° or 270° out, which swaps or inverts I and Q. Three of the four never match the preamble. **Chirp mode solves this:** `chirp_sync` learns the rotation from the idle words. For modes 0 to 2 without chirp it is still open. `sync_aligner` could test all four rotations: 32 comparators instead of 8, no added latency. Avoid differential coding, because one symbol error would become two and defeat the Hamming corrector.

### 3. What feeds the PA? (RF)

The brief includes a PA and `rf_loopback_en`, but there is no serializer, modulator or transmit port on `dsp_top`. Either the chip is receive-only and the PA is a separate test structure, or a transmit path has to be added.

### 4. No-fab or Tiny Tapeout? (both)

The brief says no-fab; the repository description says Tiny Tapeout. This repo follows the brief. Tiny Tapeout could take the DSP but not the radio:

- Its analog pins go through a switch. The figures it publishes, for SKY130, are up to 500 Ω and 5 pF, and 5 pF is about 0.4 Ω at 82 GHz.
- `dsp_top` has 67 signals. A Tiny Tapeout design gets 24 I/O pins plus clock and reset, so it would need a wrapper.

### 5. Which latency goes in the paper? (mono)

The brief counts 32 ns to `spec_trigger`. That holds only when a packet starts exactly on a deserializer boundary, 1 case in 8. Otherwise the header ends one clock later. Measured from a packet's first symbol:

| | On the boundary | 1 to 7 symbols late |
|---|---|---|
| `spec_trigger` | 32 ns | 46 down to 34 ns |
| `commit_ok` / `abort_cancel` | 64 ns | 78 down to 66 ns |

Chirp mode triggers one clock sooner: 16 ns on the boundary, 30 down to 18 ns otherwise. Its commit times are the same, and a header that disagrees cancels at 32 ns.

These are DSP-only and assume match, correct and compare all fit in one clock. Every case is still under 100 ns.

### 6. What counts as a big move? (both, before the paper's experiment)

In chirp mode the sender decides. The simplest rule is that both ends use the same price threshold, which the error rates in `paper/error_rates.py` assume. If the sender's threshold is lower than the receiver's, the chip fires more often and cancels at the header. If it is higher, some trades only commit, late.

## Made while setting up this repo

The brief leaves these open or gets them wrong. Each is easy to change now and hard to change later.

| Choice | Why |
|---|---|
| Design band 80–84 GHz, carrier 82 GHz | The brief says 71–76 / 81–86. The signal itself spans 81.5–82.5 GHz, inside the 81–86 GHz fixed-link band. 80–81 GHz is radar spectrum, so do not move the carrier below 81.5 |
| `trig_price` port is not declared `signed` | LibreLane's timing step cannot read `signed` ports. Same 8 wires; use `$signed()` inside |
| Aligned word is `window >> (16 - 2*offset)`, taken the clock after the match | The brief's `window >> (offset*2)` fails for packets 1, 3 or 7 symbols late |
| Hamming bit positions, CRC-16 variant | The brief names neither. See `interface.md` |
| CRC uses the corrected Word 1 in mode `10` | Otherwise every repaired packet is aborted |
| Trigger is `>=`, signed; mode `01` never raises `abort_cancel` | The brief is ambiguous on both |
| Power straps on Metal4/Metal5 | The PDK default puts them on the top metals |
| Three 16-bit timestamps: start, trigger, commit | With the brief's single `ts_event`, `commit_ok` overwrites the trigger time. Three 16-bit ones also take fewer registers than two 32-bit ones |
| SPI transfer format and addresses | The brief names the registers but no format. See `interface.md` |
| `reset_sync` block added | Reset comes from a pad and must be released in step with the clock |
| Blocks are written simplest first, SPI last | The brief starts with SPI, which is the hardest one for a first block |
| Chirp mode added; the original modes stay | It is the paper's main claim, and the original modes are the baselines to compare it with |
| Chirps use only the four QPSK phases, without a Hamming window | With four phases the window lowers the side peaks by less than 1 dB, and it costs 1.4 to 1.8 dB of signal |
| In chirp mode the header cannot fire, only confirm or cancel | Otherwise the header path's false triggers, about 300 times more at 1 bad bit in 100, would come back |
| `chirp_sync` tries one alignment and rotation per clock | Testing all 32 at once takes 3.6 times the area. The idle word repeats, so there is time |
| `dsp_top` grows from 250 × 250 to 270 × 270 µm | Room for the two chirp blocks |
| `dsp_top` is hardened with plain LibreLane | The brief's `ihp-sg13g2-librelane-template` builds a whole chip with a pad ring. Use it for `chip/` |
