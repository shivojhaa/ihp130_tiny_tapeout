// Feeds the sample packets. Packets 0 to 9 are clean; 10 to 19 have flipped bits,
// so the CRC over what was received must not match.
`timescale 1ns/1ps
`define NAME "crc16_checker"
module tb;
    `include "common.vh"
    reg [1:0] cfg_mode = 0, word_idx = 0; reg [15:0] word = 0; reg pending_trigger = 0;
    wire commit_ok, abort_cancel;
    reg [15:0] mem [0:79];
    integer p, w, mode, pend, good;

    crc16_checker dut (.clk_dsp(clk_dsp), .rst_n(rst_n), .cfg_mode(cfg_mode),
        .word_idx(word_idx), .word(word), .pending_trigger(pending_trigger),
        .commit_ok(commit_ok), .abort_cancel(abort_cancel));

    initial begin
        $readmemh("vectors/sample_packets.hex", mem);
        repeat (3) @(negedge clk_dsp); rst_n = 1;
        for (mode = 0; mode < 3; mode = mode + 1)
            for (pend = 0; pend < 2; pend = pend + 1)
                for (p = 0; p < 20; p = p + 1) begin
                    cfg_mode = mode; good = (p < 10);
                    for (w = 0; w < 4; w = w + 1) begin
                        // After word 3 the result is out during the next word 0.
                        word_idx = w; word = mem[4*p + w];
                        pending_trigger = (w > 1) ? pend : 0;
                        @(negedge clk_dsp);
                        if (w < 3) begin
                            expect_eq("commit_ok before word 3",    commit_ok, 0);
                            expect_eq("abort_cancel before word 3", abort_cancel, 0);
                        end
                    end
                    expect_eq(good ? "good packet: commit_ok" : "bad packet: commit_ok",
                              commit_ok, pend && good);
                    expect_eq(good ? "good packet: abort_cancel" : "bad packet: abort_cancel",
                              abort_cancel, pend && !good && mode != 1);
                end
        finish_test;
    end
endmodule
