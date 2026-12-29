// reset_sync: makes the reset from the pad safe to use. COMPLETE, nothing to do.
//
// Going into reset can happen at any moment. Coming out must happen in step
// with the clock, or some registers would start one clock before others.

module reset_sync (
    input  wire clk_dsp,
    input  wire rst_n,       // from the pad, any time
    output wire rst_sync_n   // to every block
);
    reg [1:0] sync;

    always @(posedge clk_dsp or negedge rst_n)
        if (!rst_n) sync <= 2'b00;
        else        sync <= {sync[0], 1'b1};

    assign rst_sync_n = sync[1];
endmodule
