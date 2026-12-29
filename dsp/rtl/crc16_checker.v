// crc16_checker: checks the whole packet, then confirms or cancels the trade.
// TODO. A function, one 16-bit register, a compare.  Test: make test-crc16_checker
//
// CRC-16/CCITT-FALSE: polynomial 16'h1021, start value 16'hFFFF.

module crc16_checker (
    input  wire        clk_dsp,
    input  wire        rst_n,
    input  wire [1:0]  cfg_mode,
    input  wire [1:0]  word_idx,
    input  wire [15:0] word,
    input  wire        pending_trigger,
    output reg         commit_ok,     // high for one clock
    output reg         abort_cancel   // high for one clock, never in mode 1
);
    // 1. Write a function that takes the CRC so far and one 16-bit word:
    //        crc = crc ^ word
    //        16 times: if the top bit is 1, shift left by one and XOR 16'h1021;
    //                  otherwise just shift left by one.
    //    The for loop is unrolled into gates. It does not take 16 clocks.
    // 2. word_idx == 1: crc <= function(16'hFFFF, word)
    //    word_idx == 2: crc <= function(crc, word)
    // 3. word_idx == 3: word is the CRC the sender computed. Compare with crc.
    //    pending and equal     -> commit_ok
    //    pending and different -> abort_cancel, except in mode 1
    //    Both outputs go back to 0 on the next clock.

    // Placeholder so the design compiles. Fill in the else branch.
    always @(posedge clk_dsp or negedge rst_n) begin
        if (!rst_n) begin
            commit_ok    <= 1'b0;
            abort_cancel <= 1'b0;
        end else begin
        end
    end
endmodule
