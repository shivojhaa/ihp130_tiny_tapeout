// dsp_top: digital half of the E-band trading link.
//
// The port list is frozen. The RF side and the chip assembly build against it,
// so change it only together with docs/interface.md, and only when both of us agree.

module dsp_top (
    // Single clean 62.5 MHz clock from the analog 1:8 deserializer (1.2 V domain)
    input  wire        clk_dsp,
    input  wire        rst_n,           // Active-low synchronous/async reset

    // Streaming 500 MBaud QPSK symbols demuxed 1:8 -> 16 bits every clock tick
    input  wire [7:0]  rx_i,            // 8 parallel In-Phase hard-sliced bits
    input  wire [7:0]  rx_q,            // 8 parallel Quadrature hard-sliced bits
    input  wire        rx_valid,        // 1 when radio front-end is active

    // Trading decision outputs (to chip output pads)
    output wire        spec_trigger,    // Fires at Cycle 1 (fast speculative path)
    output wire        commit_ok,       // Fires at Cycle 3 if CRC-16 passes
    output wire        abort_cancel,    // Fires at Cycle 3 if CRC-16 fails after trigger
    output wire [2:0]  trig_instr_id,   // Matched instrument ID
    output wire [7:0]  trig_price,      // Matched price delta (two's complement; a
                                        // `signed` port here breaks LibreLane's STA)

    // Slow SPI configuration bus (synchronize spi_sclk/cs_n/mosi into clk_dsp!)
    input  wire        spi_sclk,
    input  wire        spi_cs_n,
    input  wire        spi_mosi,
    output wire        spi_miso,

    // Static control knobs routed over to the RF front-end
    output wire [3:0]  rf_gain_ctrl,
    output wire [7:0]  rf_bias_trim,
    output wire        rf_loopback_en,

    // Raw debug / bypass port
    output wire [15:0] dbg_data,
    output wire        dbg_valid
);
    // Internal bit packing: interleave {rx_i[7], rx_q[7], ..., rx_i[0], rx_q[0]}
    // into a 16-bit symbol stream, then connect:
    //   1. spi_regfile    2. sync_aligner   3. hamming_dec
    //   4. trigger_engine 5. crc16_checker  6. latency_timer & debug_mux
endmodule
