`timescale 1ns/1ps
`define NAME "spi_regfile"
module tb;
    `include "common.vh"
    reg spi_sclk = 0, spi_cs_n = 1, spi_mosi = 0; wire spi_miso;
    `include "spi_master.vh"
    wire [1:0] cfg_mode; wire [2:0] cfg_target_id; wire [7:0] cfg_price_thresh;
    wire [15:0] cfg_preamble; wire [3:0] rf_gain_ctrl; wire [7:0] rf_bias_trim;
    wire rf_loopback_en, cfg_chirp;
    reg inc_packets = 0, inc_triggers = 0, inc_aborts = 0, inc_fixes = 0;
    integer n;

    spi_regfile dut (.clk_dsp(clk_dsp), .rst_n(rst_n), .spi_sclk(spi_sclk),
        .spi_cs_n(spi_cs_n), .spi_mosi(spi_mosi), .spi_miso(spi_miso),
        .cfg_mode(cfg_mode), .cfg_chirp(cfg_chirp), .cfg_target_id(cfg_target_id),
        .cfg_price_thresh(cfg_price_thresh), .cfg_preamble(cfg_preamble),
        .rf_gain_ctrl(rf_gain_ctrl), .rf_bias_trim(rf_bias_trim),
        .rf_loopback_en(rf_loopback_en), .inc_packets(inc_packets),
        .inc_triggers(inc_triggers), .inc_aborts(inc_aborts), .inc_fixes(inc_fixes),
        .ts_start(16'h1122), .ts_spec(16'h3344), .ts_commit(16'h5566));

    task read_is(input [8*60:1] what, input [6:0] addr, input [7:0] want);
        begin spi_read(addr); expect_eq({"read ", what}, spi_got, want); end
    endtask

    initial begin
        repeat (3) @(negedge clk_dsp); rst_n = 1; #100;

        // Values straight after reset
        expect_eq("reset: cfg_mode", cfg_mode, 0);
        expect_eq("reset: cfg_chirp", cfg_chirp, 0);
        expect_eq("reset: cfg_price_thresh", cfg_price_thresh, 8'h7F);
        expect_eq("reset: cfg_preamble", cfg_preamble, 16'hEB90);
        expect_eq("reset: RF controls", {rf_loopback_en, rf_gain_ctrl, rf_bias_trim}, 0);

        // Write every setting and look at the output ports
        spi_write(0, 8'h02); expect_eq("write cfg_mode", cfg_mode, 2);
        expect_eq("cfg_mode leaves cfg_chirp off", cfg_chirp, 0);
        spi_write(0, 8'h06); expect_eq("write cfg_chirp and cfg_mode", {cfg_chirp, cfg_mode}, 6);
        read_is("cfg_chirp and cfg_mode", 0, 8'h06);
        spi_write(0, 8'h02); expect_eq("clear cfg_chirp", cfg_chirp, 0);
        spi_write(1, 8'h05); expect_eq("write cfg_target_id", cfg_target_id, 5);
        spi_write(2, 8'h96); expect_eq("write cfg_price_thresh", cfg_price_thresh, 8'h96);
        spi_write(3, 8'hA5); spi_write(4, 8'hC3);
        expect_eq("write cfg_preamble", cfg_preamble, 16'hA5C3);
        spi_write(5, 8'h1B);
        expect_eq("write loopback and gain", {rf_loopback_en, rf_gain_ctrl}, 5'h1B);
        spi_write(6, 8'h6D); expect_eq("write rf_bias_trim", rf_bias_trim, 8'h6D);

        // Read them all back
        read_is("cfg_mode", 0, 8'h02);         read_is("cfg_target_id", 1, 8'h05);
        read_is("cfg_price_thresh", 2, 8'h96); read_is("cfg_preamble high", 3, 8'hA5);
        read_is("cfg_preamble low", 4, 8'hC3); read_is("loopback and gain", 5, 8'h1B);
        read_is("rf_bias_trim", 6, 8'h6D);
        expect_eq("reading does not write", cfg_mode, 2);

        // A transfer cut short must change nothing, and the next one must work.
        spi_frame({1'b1, 7'd0, 8'h01}, 12);
        expect_eq("a 12-bit transfer is ignored", cfg_mode, 2);
        spi_write(0, 8'h01); expect_eq("the next transfer works", cfg_mode, 1);

        // Counters: different counts, so that mixed-up addresses show
        for (n = 0; n < 300; n = n + 1) begin
            @(negedge clk_dsp);
            inc_packets = 1; inc_triggers = (n < 7); inc_aborts = (n < 5); inc_fixes = (n < 3);
        end
        @(negedge clk_dsp); inc_packets = 0;
        spi_read16(8);  expect_eq("cnt_packets",       spi_got16, 300);
        spi_read16(10); expect_eq("cnt_triggers",      spi_got16, 7);
        spi_read16(12); expect_eq("cnt_aborts",        spi_got16, 5);
        spi_read16(14); expect_eq("cnt_hamming_fixes", spi_got16, 3);
        spi_write(9, 8'h00);
        spi_read16(8);  expect_eq("counters are read-only", spi_got16, 300);

        spi_read16(16); expect_eq("ts_start",  spi_got16, 16'h1122);
        spi_read16(18); expect_eq("ts_spec",   spi_got16, 16'h3344);
        spi_read16(20); expect_eq("ts_commit", spi_got16, 16'h5566);
        finish_test;
    end
endmodule
