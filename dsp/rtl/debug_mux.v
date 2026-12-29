// debug_mux: copies the raw radio bits to the debug pins in bypass mode.
// COMPLETE. Worked example of combinational logic: no clock, no memory. The
// outputs depend only on the inputs right now.

module debug_mux (
    input  wire [1:0]  cfg_mode,
    input  wire [15:0] rx_word,
    input  wire        rx_valid,
    output wire [15:0] dbg_data,
    output wire        dbg_valid
);
    wire bypass = (cfg_mode == 2'b11);

    assign dbg_data  = bypass ? rx_word : 16'h0000;  // "? :" is a multiplexer
    assign dbg_valid = bypass && rx_valid;
endmodule
