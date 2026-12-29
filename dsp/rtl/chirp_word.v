// chirp_word: the 16-bit word that announces one instrument and one kind of move.
// COMPLETE. Pure logic, no clock.                    Test: make test-chirp_word
//
// The word is 8 QPSK symbols. Symbol n turns by k*k quarter turns, or k*k - k
// for a big move, where k is the number of 1 bits in n. A phase that follows a
// quadratic is a chirp. The instrument ID adds half turns, which keeps any two
// instruments 8 flips apart. gen_packets.py builds the same words.

module chirp_word (
    input  wire [2:0]  instr_id,
    input  wire        big,          // 1 = the sender calls this a big move
    output reg  [15:0] word
);
    localparam [15:0] MASK = 16'h2BC6;   // keeps every word 8 flips from EB90

    integer n;
    reg [2:0] id_bits;
    reg [1:0] k, phase;                  // both count modulo 4

    always @(*) begin
        for (n = 0; n < 8; n = n + 1) begin
            id_bits = instr_id & n[2:0];
            k       = n[0] + n[1] + n[2];
            phase   = k * k - (big ? k : 2'd0) + {^id_bits, 1'b0};
            // Quarter turns 0, 1, 2, 3 are the bit pairs 00, 01, 11, 10.
            word[15 - 2*n -: 2] = {phase[1], phase[1] ^ phase[0]};
        end
        word = word ^ MASK;
    end
endmodule
