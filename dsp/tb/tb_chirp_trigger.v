// Every possible 16-bit word against one target, then the rules around it.
`timescale 1ns/1ps
`define NAME "chirp_trigger"
module tb;
    `include "common.vh"
    reg [1:0] cfg_mode = 2, word_idx = 0; reg [15:0] aligned_word = 0;
    reg [15:0] target_word = 16'h14C5;       // instrument 3, big move
    reg packet_start = 0, header_hit = 0; wire fire, cancel, fired;
    integer n, i, flips;

    chirp_trigger dut (.clk_dsp(clk_dsp), .rst_n(rst_n), .cfg_mode(cfg_mode),
        .target_word(target_word), .aligned_word(aligned_word),
        .packet_start(packet_start), .word_idx(word_idx), .header_hit(header_hit),
        .fire(fire), .cancel(cancel), .fired(fired));

    // One packet: a chirp word, a header that hits or not, and two more words.
    task packet(input [8*60:1] what, input [1:0] mode, input [15:0] w, input hit, input want);
        begin
            cfg_mode = mode; aligned_word = w; packet_start = 1; word_idx = 0; header_hit = 0;
            @(negedge clk_dsp);
            expect_eq({what, ": fire"}, fire, want);
            expect_eq({what, ": fired"}, fired, want);
            expect_eq({what, ": no cancel yet"}, cancel, 0);
            // From here on the words equal the target and must be ignored.
            aligned_word = target_word; packet_start = 0; word_idx = 1; header_hit = hit;
            @(negedge clk_dsp);
            expect_eq({what, ": fire lasts one clock"}, fire, 0);
            expect_eq({what, ": cancel"}, cancel, want && !hit);
            word_idx = 2; header_hit = 0;
            @(negedge clk_dsp);
            expect_eq({what, ": cancel lasts one clock"}, cancel, 0);
            word_idx = 3;
            @(negedge clk_dsp);
            expect_eq({what, ": fired is kept"}, fired, want);
            expect_eq({what, ": nothing on words 2 and 3"}, {fire, cancel}, 0);
        end
    endtask

    initial begin
        repeat (2) @(negedge clk_dsp); rst_n = 1;
        packet("exact, header agrees",       2, 16'h14C5, 1, 1);
        packet("exact, header disagrees",    2, 16'h14C5, 0, 1);
        packet("2 flips",                    2, 16'h94C4, 1, 1);
        packet("3 flips",                    2, 16'h94D4, 1, 0);
        packet("same instrument, not big",   2, 16'h03BB, 0, 0);
        packet("other instrument, big",      2, 16'h1BCA, 0, 0);
        packet("mode 0 fires",               0, 16'h14C5, 1, 1);
        packet("mode 1 never fires",         1, 16'h14C5, 1, 0);
        packet("mode 3 never fires",         3, 16'h14C5, 1, 0);

        // The target is an input, not a constant.
        target_word = 16'h3F87;
        packet("another target",             2, 16'h3F87, 1, 1);
        packet("the old target",             2, 16'h14C5, 1, 0);
        target_word = 16'h14C5;

        // Every word, one per clock
        cfg_mode = 2; word_idx = 0; header_hit = 0; packet_start = 1;
        for (n = 0; n < 65536; n = n + 1) begin
            aligned_word = n; flips = 0;
            for (i = 0; i < 16; i = i + 1) flips = flips + (n[i] ^ target_word[i]);
            @(negedge clk_dsp);
            expect_eq("every word: fires at 2 flips or fewer", fire, flips <= 2);
        end
        packet_start = 0;
        @(negedge clk_dsp); expect_eq("no packet_start, no fire", fire, 0);
        finish_test;
    end
endmodule
