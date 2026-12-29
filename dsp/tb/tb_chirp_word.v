// All 16 chirp words against the ones gen_packets.py makes.
`timescale 1ns/1ps
`define NAME "chirp_word"
module tb;
    `include "common.vh"
    reg [2:0] instr_id = 0; reg big = 0; wire [15:0] word;
    reg [15:0] want [0:15]; integer n;

    chirp_word dut (.instr_id(instr_id), .big(big), .word(word));

    initial begin
        $readmemh("vectors/chirp_words.hex", want);
        for (n = 0; n < 16; n = n + 1) begin
            {big, instr_id} = n;
            #1 expect_eq("word", word, want[n]);
        end
        finish_test;
    end
endmodule
