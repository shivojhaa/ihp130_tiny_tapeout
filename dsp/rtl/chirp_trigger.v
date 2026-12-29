// chirp_trigger: fires on the chirp word, one clock before the header is checked.
// TODO. Count flips, compare, then registers.        Test: make test-chirp_trigger
//
// The chirp says "this instrument, big move". The header arrives one clock later
// and has the last word: if it disagrees, the trade is cancelled at once.

module chirp_trigger (
    input  wire        clk_dsp,
    input  wire        rst_n,
    input  wire [1:0]  cfg_mode,       // fire only in modes 0 and 2
    input  wire [15:0] target_word,    // the chirp word we are waiting for
    input  wire [15:0] aligned_word,
    input  wire        packet_start,   // aligned_word is a chirp word this clock
    input  wire [1:0]  word_idx,       // 1 = the header is being checked this clock
    input  wire        header_hit,     // the header is worth trading on
    output reg         fire,           // high for one clock
    output reg         cancel,         // high for one clock
    output reg         fired           // stays until the next packet_start
);
    // 1. Count the bits where aligned_word and target_word differ (0 to 16).
    // 2. match = packet_start AND at most 2 differ AND the mode is 0 or 2.
    // 3. fire <= match. On packet_start, fired <= match.
    // 4. cancel <= the header is being checked, AND fired, AND not header_hit.

    // Placeholder so the design compiles. Fill in the else branch.
    always @(posedge clk_dsp or negedge rst_n) begin
        if (!rst_n) begin
            fire   <= 1'b0;
            cancel <= 1'b0;
            fired  <= 1'b0;
        end else begin
        end
    end
endmodule
