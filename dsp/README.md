# DSP

Owner: mono. `dsp_top`: 16 bits in per 62.5 MHz clock, a trading decision out.

Start with [`docs/interface.md`](../docs/interface.md). It defines every bit of the packet and what each mode must output.

| Folder | Contents |
|---|---|
| `rtl/` | `dsp_top.v` and one file per module |
| `tb/` | Testbenches |
| `pnr/` | LibreLane settings |
| `release/` | The hardened block, written by `make gds` |

## Steps

| Step | Write | Done when |
|---|---|---|
| 1 | `spi_regfile.v`, `debug_mux.v` | A value written over SPI reads back, and mode `11` copies the input to `dbg_data` |
| 2 | `sync_aligner.v`, `trigger_engine.v` | Mode 0 `spec_trigger` matches `sample_expected.hex` for shifts 0, 1, 3 and 7 |
| 3 | `hamming_dec.v`, `crc16_checker.v`, `latency_timer.v` | All three modes match for all four shifts |
| 4 | Nothing new | `make gds` ends with Antenna, LVS and DRC passed, and the gate-level netlist passes the same tests |

Run `make check` before every push. It compiles everything in `rtl/`.

## Where to depart from the brief

- **Aligner.** Use `window >> (16 - 2*offset)`, taken the clock after the match. The brief's `window >> (offset*2)` fails for packets 1, 3 or 7 symbols late.
- **CRC in mode 2.** Run it over the corrected Word 1, or every packet Hamming repairs is aborted.
- **`trig_price`.** The port is no longer declared `signed`, because LibreLane's timing step rejects it. Inside, compare with `$signed()`.
- **Hardening.** Use `make gds`. The `ihp-sg13g2-librelane-template` repo in the brief builds a whole chip with pads.

## Feeding the vectors into a testbench

```verilog
reg [15:0] mem [0:83];
integer n, s;

initial begin
    for (n = 0; n < 84; n = n + 1) mem[n] = 16'h0000;
    $readmemh("vectors/sample_packets.hex", mem);
    // ... release reset, set cfg_mode over SPI ...
    for (n = 0; n < 84; n = n + 1) begin
        @(negedge clk_dsp);
        for (s = 0; s < 8; s = s + 1) begin
            rx_i[s] = mem[n][2*s+1];
            rx_q[s] = mem[n][2*s];
        end
    end
end
```

Run the simulation from the top folder of the repo, so the path resolves. Icarus warns that the file has fewer words than the array; that is expected.

## Testing the hardened netlist

After `make gds`, compile the same testbench against the gates instead of `rtl/`:

```bash
iverilog -g2005 -o build/gl.vvp dsp/tb/<your_testbench>.v dsp/release/dsp_top_gl.v $PDKPATH/libs.ref/sg13g2_stdcell/verilog/*.v
```

Connect `dsp_top` by port name (`.clk_dsp(clk_dsp)`), never by position: the hardened netlist lists its ports in a different order.

## Room in the box

A throwaway design with all six modules and 32-bit timestamps filled 82% of the 250 × 250 µm box and met timing with 5.5 ns to spare at the slow corner. Use 32-bit timestamps. 64-bit ones probably will not fit.
