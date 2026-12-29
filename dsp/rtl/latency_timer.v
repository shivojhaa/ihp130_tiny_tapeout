// latency_timer: a stopwatch that counts clock ticks (16 ns each).
// COMPLETE. Worked example of sequential logic: registers that change only on
// the rising edge of the clock.
//
// Subtract two timestamps to get a latency:
//     ts_spec   - ts_start = 2 ticks = 32 ns
//     ts_commit - ts_start = 4 ticks = 64 ns
// The counter wraps after about 1 ms. A 16-bit subtraction is still right
// across the wrap.

module latency_timer (
    input  wire        clk_dsp,
    input  wire        rst_n,
    input  wire        sync_found,
    input  wire        spec_trigger,
    input  wire        commit_ok,
    output reg  [15:0] ts_start,
    output reg  [15:0] ts_spec,
    output reg  [15:0] ts_commit
);
    reg [15:0] now;

    always @(posedge clk_dsp or negedge rst_n) begin
        if (!rst_n) begin
            now       <= 16'd0;
            ts_start  <= 16'd0;
            ts_spec   <= 16'd0;
            ts_commit <= 16'd0;
        end else begin
            now <= now + 16'd1;
            if (sync_found)   ts_start  <= now;
            if (spec_trigger) ts_spec   <= now;
            if (commit_ok)    ts_commit <= now;
        end
    end
endmodule
