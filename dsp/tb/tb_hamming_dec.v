// Every header, with no flip, every single flip and every pair of flips.
`timescale 1ns/1ps
`define NAME "hamming_dec"
module tb;
    `include "common.vh"
    reg [15:0] word_in, good; wire [15:0] word_out; wire single_err, double_err;
    integer data, a, b;

    hamming_dec dut (.word_in(word_in), .word_out(word_out),
                     .single_err(single_err), .double_err(double_err));

    // The sender's side: add the check bits p8 p4 p2 p1 p0 to 11 data bits.
    function [15:0] encode(input [10:0] d);
        reg p1, p2, p4, p8;
        begin
            p1 = d[0] ^ d[1] ^ d[3] ^ d[4] ^ d[6] ^ d[8] ^ d[10];
            p2 = d[0] ^ d[2] ^ d[3] ^ d[5] ^ d[6] ^ d[9] ^ d[10];
            p4 = d[1] ^ d[2] ^ d[3] ^ d[7] ^ d[8] ^ d[9] ^ d[10];
            p8 = d[4] ^ d[5] ^ d[6] ^ d[7] ^ d[8] ^ d[9] ^ d[10];
            encode = {d, p8, p4, p2, p1, ^d ^ p1 ^ p2 ^ p4 ^ p8};
        end
    endfunction

    task expect_w(input [8*60:1] what, input [15:0] got, input [15:0] want);
        begin
            if (got !== want && failures < 5) $display("  word_in = %b (0x%h)", word_in, word_in);
            expect_eq(what, got, want);
        end
    endtask

    initial begin
        for (data = 0; data < 2048; data = data + 1) begin
            good = encode(data);
            word_in = good; #1;
            expect_w("no flip: word_out",     word_out, good);
            expect_w("no flip: {single_err, double_err}", {single_err, double_err}, 0);
            for (a = 0; a < 16; a = a + 1) begin
                word_in = good ^ (16'd1 << a); #1;
                expect_w("one flip: word_out", word_out, good);
                expect_w("one flip: {single_err, double_err}", {single_err, double_err}, 2);
                for (b = 0; b < a; b = b + 1) begin
                    word_in = good ^ (16'd1 << a) ^ (16'd1 << b); #1;
                    expect_w("two flips: {single_err, double_err}", {single_err, double_err}, 1);
                end
            end
        end
        finish_test;
    end
    initial $dumpoff;   // half a million steps: too big to be a useful waveform
endmodule
