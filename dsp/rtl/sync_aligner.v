// sync_aligner: finds the preamble and lines the packet up with the clock.
// TODO. The first block with a sequence to follow.   Test: make test-sync_aligner
//
// window holds the last 32 bits, oldest on the left. A packet can start at any
// of 8 places, so the preamble can end at any of 8 places in the window:
//     offset 8: window[15:0]     the preamble is exactly the current word
//     offset 7: window[17:2]     it started one symbol earlier
//     ...
//     offset 1: window[29:14]

module sync_aligner (
    input  wire        clk_dsp,
    input  wire        rst_n,
    input  wire [15:0] rx_word,       // bit 15 is the oldest
    input  wire        rx_valid,
    input  wire [15:0] cfg_preamble,
    output wire [15:0] aligned_word,  // valid while word_idx is 1, 2 or 3
    output reg  [1:0]  word_idx,      // 0 = no packet word this clock
    output wire        sync_found     // high in the clock the preamble completes
);
    // 1. reg [15:0] prev_word: the previous rx_word.
    //    wire [31:0] window = {prev_word, rx_word};
    // 2. Compare all 8 positions with cfg_preamble at once. window[31-2*k -: 16]
    //    is the 16 bits for offset k.
    // 3. sync_found = a match, AND rx_valid, AND word_idx == 0. While word_idx
    //    is 1, 2 or 3 the window holds packet data, which can look like a
    //    preamble by chance.
    // 4. On sync_found: save the offset in a register, word_idx <= 1.
    //    Otherwise: word_idx counts 1, 2, 3, then 0.
    // 5. aligned_word = window >> (16 - 2*offset), with the SAVED offset.

    // Placeholders so the design compiles. Replace all of this.
    assign aligned_word = 16'h0000;
    assign sync_found   = 1'b0;

    always @(posedge clk_dsp or negedge rst_n) begin
        if (!rst_n) word_idx <= 2'd0;
        else        word_idx <= 2'd0;
    end
endmodule
