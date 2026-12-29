`timescale 1ns/1ps
`define NAME "latency_timer"
module tb;
    `include "common.vh"
    reg sync_found = 0, spec_trigger = 0, commit_ok = 0;
    wire [15:0] ts_start, ts_spec, ts_commit;
    integer n;

    latency_timer dut (.clk_dsp(clk_dsp), .rst_n(rst_n), .sync_found(sync_found),
        .spec_trigger(spec_trigger), .commit_ok(commit_ok),
        .ts_start(ts_start), .ts_spec(ts_spec), .ts_commit(ts_commit));

    initial begin
        repeat (3) @(negedge clk_dsp); rst_n = 1;
        // The second pass runs across the point where the counter wraps.
        for (n = 0; n < 2; n = n + 1) begin
            @(negedge clk_dsp) sync_found = 1;
            @(negedge clk_dsp) sync_found = 0;
            @(negedge clk_dsp) spec_trigger = 1;
            @(negedge clk_dsp) spec_trigger = 0;
            @(negedge clk_dsp) commit_ok = 1;
            @(negedge clk_dsp) commit_ok = 0;
            expect_eq("ts_spec - ts_start",   (ts_spec - ts_start) & 16'hFFFF,   2);
            expect_eq("ts_commit - ts_start", (ts_commit - ts_start) & 16'hFFFF, 4);
            if (n == 0) while (dut.now != 16'hFFFC) @(negedge clk_dsp);
        end
        finish_test;
    end
endmodule
