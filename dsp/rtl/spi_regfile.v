// spi_regfile: settings in, counters and timestamps out, over a slow 4-wire bus.
// TODO. The hardest block, so leave it until last.   Test: make test-spi_regfile
//
// One transfer = 16 bits while spi_cs_n is low, most significant bit first:
//     bit 15 = 1 to write, 0 to read;  bits 14:8 = address;  bits 7:0 = data
// Data is sampled on the rising edge of spi_sclk (SPI mode 0). The address map
// is in docs/interface.md.

module spi_regfile (
    input  wire        clk_dsp,
    input  wire        rst_n,

    input  wire        spi_sclk,
    input  wire        spi_cs_n,
    input  wire        spi_mosi,
    output wire        spi_miso,

    output reg  [1:0]  cfg_mode,
    output reg         cfg_chirp,      // 1 = packets start with a chirp word
    output reg  [2:0]  cfg_target_id,
    output reg  [7:0]  cfg_price_thresh,
    output reg  [15:0] cfg_preamble,
    output reg  [3:0]  rf_gain_ctrl,
    output reg  [7:0]  rf_bias_trim,
    output reg         rf_loopback_en,

    input  wire        inc_packets,    // each is high for one clock per event
    input  wire        inc_triggers,
    input  wire        inc_aborts,
    input  wire        inc_fixes,
    input  wire [15:0] ts_start,
    input  wire [15:0] ts_spec,
    input  wire [15:0] ts_commit
);
    // 1. Pass spi_sclk, spi_cs_n and spi_mosi through two registers each. Never
    //    write always @(posedge spi_sclk). A third register on sclk gives edges:
    //        sclk_rise =  sclk_2 && !sclk_3
    //        sclk_fall = !sclk_2 &&  sclk_3
    // 2. While cs_n is low: on sclk_rise shift mosi into a 16-bit register and
    //    count bits. While cs_n is high: clear the count.
    // 3. On the 16th bit of a write, update the register at that address.
    // 4. For a read, the address is complete after 8 bits. On the next sclk_fall
    //    load the byte into an output shift register; on later falls shift it
    //    left. spi_miso is its top bit.
    // 5. Four 16-bit counters, each adding its inc_ input every clock.

    // Placeholders so the design compiles. The reset values are the real ones.
    assign spi_miso = 1'b0;

    always @(posedge clk_dsp or negedge rst_n) begin
        if (!rst_n) begin
            cfg_mode         <= 2'b00;
            cfg_chirp        <= 1'b0;
            cfg_target_id    <= 3'd0;
            cfg_price_thresh <= 8'h7F;     // +127, the hardest price to reach
            cfg_preamble     <= 16'hEB90;
            rf_gain_ctrl     <= 4'd0;
            rf_bias_trim     <= 8'd0;
            rf_loopback_en   <= 1'b0;
        end else begin
        end
    end
endmodule
