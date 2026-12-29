// The chirp stream at all 8 alignments and 4 rotations, then the lock rules.
`timescale 1ns/1ps
`define NAME "chirp_sync"
module tb;
    `include "common.vh"
    reg [15:0] rx_word = 0, cfg_preamble = 16'hEB90; reg rx_valid = 1;
    wire [15:0] aligned_word; wire [1:0] word_idx; wire packet_start, locked;
    reg [19:0] mem [0:149];                  // word, then an output digit (not used here)
    reg [15:0] w; reg [1:0] idx; reg start;
    integer words, n, i, late, turn, flips, found, before;

    chirp_sync dut (.clk_dsp(clk_dsp), .rst_n(rst_n), .rx_word(rx_word),
        .rx_valid(rx_valid), .cfg_preamble(cfg_preamble), .aligned_word(aligned_word),
        .word_idx(word_idx), .packet_start(packet_start), .locked(locked));

    `include "chirp_channel.vh"

    // Send one word and stop just before the next clock edge.
    task send(input [15:0] word); begin rx_word = word; #4; end endtask
    task send_many(input [15:0] word, input integer count);
        repeat (count) begin send(word); @(negedge clk_dsp); end
    endtask
    task restart; begin rst_n = 0; rx_word = 0; repeat (2) @(negedge clk_dsp); rst_n = 1; end endtask

    // 40 idle words to learn from, then the whole stream. Word n is complete in
    // clock n, or n + 1 if late.
    task play(input integer sh, input integer t);
        begin
            before = failures; found = 0; idx = 0;
            restart; send_many(channel(16'hEB90, 16'hEB90, sh, t), 40);
            for (n = 0; n <= words; n = n + 1) begin
                rx_word = channel(n > 0 ? mem[n-1][19:4] : 16'hEB90,
                                  n < words ? mem[n][19:4] : 16'hEB90, sh, t);
                #4;
                i = (sh == 0) ? n : n - 1;   // the stream word that is complete now
                if (i >= 0 && i < words) begin
                    w = mem[i][19:4]; flips = distance(w, 16'hEB90);
                    start = (idx == 0) && (flips > 4);
                    expect_eq("locked after the idle words", locked, 1);
                    expect_eq("aligned_word", aligned_word, w);
                    expect_eq("word_idx", word_idx, idx);
                    expect_eq("packet_start", packet_start, start);
                    found = found + (packet_start === 1);
                    idx = (start || idx != 0) ? idx + 1 : 0;
                end
                @(negedge clk_dsp);
            end
            expect_eq("packets found", found, 26);
            if (failures != before) $display("  ... with %0d symbols late, turned %0d quarters", sh, t);
        end
    endtask

    initial begin
        for (n = 0; n < 150; n = n + 1) mem[n] = 20'hx;
        $readmemh("vectors/sample_chirp.hex", mem);
        words = 0; while (mem[words] !== 20'hx) words = words + 1;

        for (late = 0; late < 8; late = late + 1)
            for (turn = 0; turn < 4; turn = turn + 1) play(late, turn);

        // Before any idle word, nothing may start, whatever arrives.
        restart;
        for (n = 0; n < 200; n = n + 1) begin
            send(16'h14C5 ^ (n * 16'h1D3B));
            expect_eq("no lock without idle words", {locked, packet_start}, 0);
            @(negedge clk_dsp);
        end
        // Single idle words, however many, are not enough.
        for (n = 0; n < 200; n = n + 1) begin
            send(n % 3 == 0 ? 16'hEB90 : 16'h14C5);
            expect_eq("single idle words: no lock", {locked, packet_start}, 0);
            @(negedge clk_dsp);
        end
        // A row of them is.
        send_many(16'hEB90, 40);
        send(16'h14C5); expect_eq("locked, and a chirp starts a packet", {locked, packet_start}, 2'b11);
        @(negedge clk_dsp);
        // The payload may equal the idle word. The packet must carry on.
        send(16'h65B7); expect_eq("header", {word_idx, aligned_word}, {2'd1, 16'h65B7}); @(negedge clk_dsp);
        send(16'hEB90); expect_eq("idle word inside a packet", {word_idx, aligned_word}, {2'd2, 16'hEB90}); @(negedge clk_dsp);
        send(16'h1234); expect_eq("word 3", {word_idx, aligned_word}, {2'd3, 16'h1234}); @(negedge clk_dsp);
        // Idle words with up to 4 flips are still idle; 5 are not.
        send(16'hEB90 ^ 16'h1111); expect_eq("4 flips: idle", packet_start, 0); @(negedge clk_dsp);
        send(16'hEB90 ^ 16'h1113); expect_eq("5 flips: a packet", packet_start, 1); @(negedge clk_dsp);
        send_many(16'h0000, 3);

        // 15 packets without an idle word are fine. An idle word restarts the count.
        send_many(16'hEB90, 2);
        for (n = 0; n < 15; n = n + 1) begin
            send(16'h14C5); expect_eq("15 packets back to back", {locked, packet_start}, 2'b11);
            @(negedge clk_dsp); send_many(16'h0000, 3);
        end
        send_many(16'hEB90, 1);
        for (n = 0; n < 15; n = n + 1) begin
            send(16'h14C5); expect_eq("15 more after an idle word", {locked, packet_start}, 2'b11);
            @(negedge clk_dsp); send_many(16'h0000, 3);
        end
        send_many(16'h14C5, 1);
        send(16'h0000); expect_eq("the 16th drops the lock", locked, 0);
        @(negedge clk_dsp); send_many(16'hEB90, 40);
        send(16'hEB90); expect_eq("idle words bring it back", locked, 1); @(negedge clk_dsp);

        // The carrier slips by a quarter turn. The receiver must notice and relearn.
        send_many(turned(16'hEB90, 1), 110);
        send(turned(16'hEB90, 1)); expect_eq("after a slip: idle again", {locked, aligned_word}, {1'b1, 16'hEB90});
        @(negedge clk_dsp);
        send(turned(16'h14C5, 1)); expect_eq("after a slip: chirp", {packet_start, aligned_word}, {1'b1, 16'h14C5});
        @(negedge clk_dsp); send_many(16'h0000, 3);

        // No signal, no lock.
        rx_valid = 0; send(16'h14C5); expect_eq("rx_valid low: no packet", packet_start, 0);
        @(negedge clk_dsp); @(negedge clk_dsp); rx_valid = 1;
        send(16'h14C5); expect_eq("lock is forgotten", {locked, packet_start}, 0); @(negedge clk_dsp);
        // The idle word is a setting, not a constant.
        cfg_preamble = 16'hD21E;
        send_many(16'hD21E, 40);
        send(16'h14C5); expect_eq("different idle word", {locked, packet_start}, 2'b11);
        finish_test;
    end
endmodule
