# deser

1:8 demultiplexer, ÷8 clock divider and CML-to-CMOS conversion. This block is the edge of the RF side; its outputs are the inputs of `dsp_top`.

| Fixed by the link | Value |
|---|---|
| Input | 500 Mb/s CML on each of I and Q, 500 MHz clock |
| Outputs | `clk_dsp` (62.5 MHz), `rx_i[7:0]`, `rx_q[7:0]`, `rx_valid`, all 1.2 V CMOS |
| Bit order | Bit 7 is the oldest symbol |
| Timing | Data changes on the falling edge of `clk_dsp` |
| Position | Faces the west edge of `dsp_top` |

| To choose | Target | Post-layout result |
|---|---|---|
| Latency through the demux | TBD | |
| Load each output can drive | TBD | |
| Source of `rx_valid` | TBD | |

The demux waits for 8 symbols (16 ns) before it can hand over a word. Count that in the end-to-end latency.

Blocked by [decision 1](../../docs/decisions.md): the 500 MHz clock has no source yet.
