// trigger_engine: decides whether the header is worth trading on.
// TODO. One comparison, then registers.              Test: make test-trigger_engine
//
// The header is on the input only while word_idx == 1.
//     header[15:13] = instrument ID,  header[12:5] = price change (signed)

module trigger_engine (
    input  wire        clk_dsp,
    input  wire        rst_n,
    input  wire [1:0]  cfg_mode,
    input  wire [2:0]  cfg_target_id,
    input  wire [7:0]  cfg_price_thresh,  // signed
    input  wire [1:0]  word_idx,
    input  wire [15:0] header,
    input  wire        double_err,
    output wire        hit,               // this clock's header is worth trading on
    output reg         spec_trigger,      // high for one clock
    output reg         pending_trigger,   // stays until the next header
    output reg  [2:0]  trig_instr_id,
    output reg  [7:0]  trig_price
);
    // 1. assign hit = this is the header, AND the ID matches, AND
    //    price >= threshold, AND not (mode 2 with double_err), AND mode is not 3.
    //    Both prices are signed: $signed(a) >= $signed(b). Without $signed,
    //    -1 looks like 255 and triggers.
    // 2. On each clock: spec_trigger <= hit, except in mode 1, where it stays 0.
    // 3. When word_idx == 1: pending_trigger <= hit.
    // 4. On a hit, save the ID and price for the output pins.

    // Placeholders so the design compiles. Replace the assign and fill in the
    // else branch.
    assign hit = 1'b0;

    always @(posedge clk_dsp or negedge rst_n) begin
        if (!rst_n) begin
            spec_trigger    <= 1'b0;
            pending_trigger <= 1'b0;
            trig_instr_id   <= 3'd0;
            trig_price      <= 8'd0;
        end else begin
        end
    end
endmodule
