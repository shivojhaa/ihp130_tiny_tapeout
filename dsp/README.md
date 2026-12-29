# DSP

Owner: mono. `dsp_top`: 16 bits in per 62.5 MHz clock, a trading decision out.

Start with [`docs/interface.md`](../docs/interface.md). It defines every bit of the packet and what each mode must output.

```bash
make test                # one PASS or FAIL line per block
make test-hamming_dec    # one block, with the first failures explained
```

The top level is wired and every block has its ports, a list of steps and a test. A block that is not written yet says FAIL.

| Folder | Contents |
|---|---|
| `rtl/` | `dsp_top.v` and one file per block |
| `tb/` | One test per block, plus `tb_dsp_top.v` for the whole chip |
| `pnr/` | LibreLane settings |
| `release/` | The hardened block, written by `make gds` |

## Blocks, in the order to write them

| | Block | What it teaches | Status |
|---|---|---|---|
| 0 | `debug_mux`, `latency_timer`, `reset_sync` | How finished blocks look | Done |
| 1 | `hamming_dec` | Pure logic, no clock | To write |
| 2 | `trigger_engine` | One decision, then registers | To write |
| 3 | `crc16_checker` | A function and a running value | To write |
| 4 | `sync_aligner` | A sequence of steps | To write |
| 5 | `spi_regfile` | Signals from another clock | To write |
| 6 | `dsp_top` | Passes by itself when 1 to 5 are right | Wired |
| 7 | Layout | `make gds` ends with Antenna, LVS and DRC passed | |

Run `make check` before every push.

## Where to depart from the brief

- **Aligner.** Use `window >> (16 - 2*offset)`, taken the clock after the match. The brief's `window >> (offset*2)` fails for packets 1, 3 or 7 symbols late.
- **CRC in mode 2.** Run it over the corrected Word 1, or every packet Hamming repairs is aborted.
- **`trig_price`.** The port is no longer declared `signed`, because LibreLane's timing step rejects it. Inside, compare with `$signed()`.
- **Hardening.** Use `make gds`. The `ihp-sg13g2-librelane-template` repo in the brief builds a whole chip with pads.

## Looking at waveforms

Every test writes `build/<block>.vcd`. Open it with `gtkwave build/sync_aligner.vcd`. `hamming_dec` is the exception: it runs 280,000 cases, so its failures print the input word instead.

## Testing the hardened netlist

After `make gds`, run the whole-chip test against the gates instead of `rtl/`:

```bash
iverilog -g2005 -I dsp/tb -s tb -o build/gl.vvp dsp/tb/tb_dsp_top.v dsp/release/dsp_top_gl.v $PDKPATH/libs.ref/sg13g2_stdcell/verilog/*.v
vvp build/gl.vvp
```

In a testbench of your own, connect `dsp_top` by port name (`.clk_dsp(clk_dsp)`), never by position: the hardened netlist lists its ports in a different order.

## Room in the box

A complete trial design, built from these shells and hardened with `make gds`, filled 76% of the 250 × 250 µm box with 260 registers. It met timing with 6.0 ns to spare at the slow corner. The 16-bit timestamps matter: with 32-bit ones an earlier trial filled 82%.
