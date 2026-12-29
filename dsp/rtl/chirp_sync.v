// chirp_sync: learns alignment and rotation from the idle words, then follows packets.
// TODO. Like sync_aligner, but it remembers.         Test: make test-chirp_sync
//
// In chirp mode the sender fills idle time with cfg_preamble (EB90), over and
// over, and never puts it at the start of a packet. The receiver does not know
// where a word starts (8 places) or how far the constellation is turned (4
// quarter turns). Both stay the same while the link is up, so learn them once.
//
// A quarter turn sends the bit pair {I, Q} to {Q, not I}. To undo one, send
// {a, b} back to {not b, a}, in all 8 pairs at once.

module chirp_sync (
    input  wire        clk_dsp,
    input  wire        rst_n,
    input  wire [15:0] rx_word,       // bit 15 is the oldest
    input  wire        rx_valid,
    input  wire [15:0] cfg_preamble,  // the idle word
    output wire [15:0] aligned_word,  // lined up and turned back; valid when locked
    output reg  [1:0]  word_idx,      // which word aligned_word is; 0 = chirp or idle
    output wire        packet_start,  // high in the clock a chirp word completes
    output reg         locked
);
    // 1. prev_word and window, exactly as in sync_aligner.
    // 2. reg [4:0] place: which of the 32 settings is in use.
    //        aligned_word = window >> (2 * place[2:0]), then undo place[4:3]
    //        quarter turns.
    // 3. While not locked, compare aligned_word with cfg_preamble, all 16 bits.
    //        Not equal: place <= place + 1, to try the next setting.
    //        Equal: stay. Equal twice in a row: locked <= 1. One match can be
    //        chance, two in a row hardly ever are.
    // 4. idle = aligned_word is within 4 flips of cfg_preamble.
    //    packet_start = locked AND rx_valid AND word_idx == 0 AND not idle.
    // 5. After packet_start, word_idx counts 1, 2, 3, then 0.
    // 6. Count packets since the last idle word (4 bits). If 15 have gone by and
    //    another one starts, clear locked: the signal is lost or has turned. The
    //    sender promises an idle word at least every 15 packets.
    // 7. When rx_valid is low, clear locked too. Not locked means word_idx is 0.

    // Placeholders so the design compiles. Replace all of this.
    assign aligned_word = 16'h0000;
    assign packet_start = 1'b0;

    always @(posedge clk_dsp or negedge rst_n) begin
        if (!rst_n) begin
            word_idx <= 2'd0;
            locked   <= 1'b0;
        end else begin
            word_idx <= 2'd0;
            locked   <= 1'b0;
        end
    end
endmodule
