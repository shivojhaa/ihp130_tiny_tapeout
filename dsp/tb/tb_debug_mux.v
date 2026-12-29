`timescale 1ns/1ps
`define NAME "debug_mux"
module tb;
    `include "common.vh"
    reg [1:0] cfg_mode; reg [15:0] rx_word; reg rx_valid;
    wire [15:0] dbg_data; wire dbg_valid;
    integer n;

    debug_mux dut (.cfg_mode(cfg_mode), .rx_word(rx_word), .rx_valid(rx_valid),
                   .dbg_data(dbg_data), .dbg_valid(dbg_valid));

    initial begin
        for (n = 0; n < 64; n = n + 1) begin
            cfg_mode = n; rx_valid = n >> 2; rx_word = $random;
            #1;
            expect_eq("dbg_data",  dbg_data,  cfg_mode == 3 ? rx_word : 0);
            expect_eq("dbg_valid", dbg_valid, cfg_mode == 3 ? rx_valid : 0);
        end
        finish_test;
    end
endmodule
