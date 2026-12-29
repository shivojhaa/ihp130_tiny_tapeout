`timescale 1ns/1ps
`define NAME "trigger_engine"
module tb;
    `include "common.vh"
    reg [1:0] cfg_mode = 0; reg [2:0] cfg_target_id = 3; reg [7:0] cfg_price_thresh = 20;
    reg [1:0] word_idx = 0; reg [15:0] header = 0; reg double_err = 0;
    wire hit, spec_trigger, pending_trigger; wire [2:0] trig_instr_id; wire [7:0] trig_price;

    trigger_engine dut (.clk_dsp(clk_dsp), .rst_n(rst_n), .cfg_mode(cfg_mode),
        .cfg_target_id(cfg_target_id), .cfg_price_thresh(cfg_price_thresh),
        .word_idx(word_idx), .header(header), .double_err(double_err),
        .hit(hit), .spec_trigger(spec_trigger), .pending_trigger(pending_trigger),
        .trig_instr_id(trig_instr_id), .trig_price(trig_price));

    // Send one packet's worth of word_idx and check both trigger outputs.
    task try(input [8*60:1] what, input [1:0] mode, input [2:0] id,
             input signed [7:0] price, input signed [7:0] thresh, input derr,
             input want_spec, input want_pending);
        begin
            cfg_mode = mode; cfg_price_thresh = thresh; double_err = derr;
            header = {id, price, 5'b00000}; word_idx = 1;
            #1 expect_eq({what, ": hit, in the same clock"}, hit, want_pending);
            @(negedge clk_dsp);
            expect_eq({what, ": spec_trigger"},    spec_trigger,    want_spec);
            expect_eq({what, ": pending_trigger"}, pending_trigger, want_pending);
            if (want_pending) begin
                expect_eq({what, ": trig_instr_id"}, trig_instr_id, id);
                expect_eq({what, ": trig_price"},    trig_price, price & 8'hFF);
            end
            // Words 2 and 3 look like a hit but must be ignored.
            header = {3'd3, 8'd127, 5'd0}; double_err = 0; word_idx = 2;
            @(negedge clk_dsp);
            expect_eq({what, ": spec_trigger lasts one clock"}, spec_trigger, 0);
            expect_eq({what, ": pending_trigger holds"}, pending_trigger, want_pending);
            word_idx = 3; @(negedge clk_dsp);
            expect_eq({what, ": no trigger on word 3"}, spec_trigger, 0);
            word_idx = 0; @(negedge clk_dsp);
            expect_eq({what, ": no trigger when idle"}, spec_trigger, 0);
        end
    endtask

    initial begin
        repeat (3) @(negedge clk_dsp); rst_n = 1;
        //                          mode id price thresh derr  spec pending
        try("above threshold",        0,  3,   45,   20,  0,    1,  1);
        try("exactly at threshold",   0,  3,   20,   20,  0,    1,  1);
        try("one below threshold",    0,  3,   19,   20,  0,    0,  0);
        try("wrong instrument",       0,  5,   90,   20,  0,    0,  0);
        try("negative price",         0,  3,   -1,   20,  0,    0,  0);
        try("negative threshold hit", 0,  3,    0,  -10,  0,    1,  1);
        try("negative threshold miss",0,  3,  -11,  -10,  0,    0,  0);
        try("most negative price",    0,  3, -128, -128,  0,    1,  1);
        try("mode 0 ignores double_err", 0, 3, 45,   20,  1,    1,  1);
        try("mode 1 only pends",      1,  3,   45,   20,  0,    0,  1);
        try("mode 1 miss",            1,  3,   19,   20,  0,    0,  0);
        try("mode 1 ignores double_err", 1, 3, 45,   20,  1,    0,  1);
        try("mode 2 hit",             2,  3,   45,   20,  0,    1,  1);
        try("mode 2 with double_err", 2,  3,   45,   20,  1,    0,  0);
        try("mode 3 never triggers",  3,  3,   45,   20,  0,    0,  0);
        finish_test;
    end
endmodule
