// The 20 sample packets arriving 0, 1, 3 and 7 symbols late, then special cases.
`timescale 1ns/1ps
`define NAME "sync_aligner"
module tb;
    `include "common.vh"
    reg [15:0] rx_word = 0, cfg_preamble = 16'hEB90; reg rx_valid = 1;
    wire [15:0] aligned_word; wire [1:0] word_idx; wire sync_found;
    reg [15:0] want [0:79], mem [0:89];
    integer found, seen, n, next_idx;

    sync_aligner dut (.clk_dsp(clk_dsp), .rst_n(rst_n), .rx_word(rx_word),
        .rx_valid(rx_valid), .cfg_preamble(cfg_preamble),
        .aligned_word(aligned_word), .word_idx(word_idx), .sync_found(sync_found));

    task clear; begin
        for (n = 0; n < 90; n = n + 1) mem[n] = 16'h0000;
        found = 0; seen = 0; next_idx = 0;
    end endtask

    // Drive mem[] and compare every aligned word with want[].
    task run(input [8*60:1] what, input integer packets);
        begin
            rst_n = 0; rx_word = 0; repeat (2) @(negedge clk_dsp); rst_n = 1;
            for (n = 0; n < 90; n = n + 1) begin
                rx_word = mem[n];
                #4;
                if (word_idx != 0) begin
                    expect_eq({what, ": word_idx order"}, word_idx, seen % 3 + 1);
                    expect_eq({what, ": aligned_word"}, aligned_word,
                              want[4*(seen/3) + seen%3 + 1]);
                    seen = seen + 1;
                end
                if (sync_found) found = found + 1;
                @(negedge clk_dsp);
            end
            expect_eq({what, ": packets found"}, found, packets);
            expect_eq({what, ": words delivered"}, seen, 3 * packets);
        end
    endtask

    initial begin
        $readmemh("vectors/sample_packets.hex", want);
        clear; $readmemh("vectors/sample_packets.hex", mem, 0, 79);
        run("0 symbols late", 20);
        clear; $readmemh("vectors/sample_packets_shift1.hex", mem, 0, 80);
        run("1 symbol late", 20);
        clear; $readmemh("vectors/sample_packets_shift3.hex", mem, 0, 80);
        run("3 symbols late", 20);
        clear; $readmemh("vectors/sample_packets_shift7.hex", mem, 0, 80);
        run("7 symbols late", 20);

        // The same bits, but the radio says they are not valid.
        rx_valid = 0; found = 0; seen = 0;
        run("rx_valid low", 0);
        rx_valid = 1;

        // A payload that happens to equal the preamble must not restart the packet.
        clear;
        mem[2] = 16'hEB90; mem[3] = 16'h1234; mem[4] = 16'hEB90; mem[5] = 16'h5678;
        want[1] = 16'h1234; want[2] = 16'hEB90; want[3] = 16'h5678;
        run("preamble inside payload", 1);

        // The same, split across words 2 and 3.
        clear;
        mem[2] = 16'hEB90; mem[3] = 16'h1234; mem[4] = 16'h56EB; mem[5] = 16'h9078;
        want[1] = 16'h1234; want[2] = 16'h56EB; want[3] = 16'h9078;
        run("preamble across payload and CRC", 1);

        // The preamble is a setting, not a constant.
        clear; cfg_preamble = 16'hA5C3;
        mem[2] = 16'hA5C3; mem[3] = 16'h1234; mem[4] = 16'hEB90; mem[5] = 16'h5678;
        want[1] = 16'h1234; want[2] = 16'hEB90; want[3] = 16'h5678;
        run("different preamble", 1);
        finish_test;
    end
endmodule
