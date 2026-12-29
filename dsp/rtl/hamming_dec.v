// hamming_dec: repairs one flipped bit in the header, detects two.
// TODO. Combinational only: no clock in this block.   Test: make test-hamming_dec
//
// Each bit of the header has a position number (docs/interface.md):
//     position   0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15
//     word bit   0  1  2  5  3  6  7  8  4  9 10 11 12 13 14 15

module hamming_dec (
    input  wire [15:0] word_in,
    output wire [15:0] word_out,    // word_in with a single flip repaired
    output wire        single_err,  // exactly one bit was flipped
    output wire        double_err   // two bits were flipped, cannot repair
);
    // 1. Build the 4-bit syndrome. syndrome[0] is the XOR of every bit whose
    //    position is odd (1, 3, 5, ... 15). syndrome[1], [2] and [3] use the
    //    positions that contain a 2, a 4 and an 8.
    // 2. overall_parity is the XOR of all 16 bits:  ^word_in
    // 3. overall_parity = 1                  -> single_err
    //    overall_parity = 0, syndrome != 0   -> double_err
    // 4. On single_err, flip the word bit whose position equals the syndrome.
    //    A case statement with 16 entries does it. Syndrome 0 means word bit 0.

    // Placeholders so the design compiles. Replace all three.
    assign word_out   = word_in;
    assign single_err = 1'b0;
    assign double_err = 1'b0;
endmodule
