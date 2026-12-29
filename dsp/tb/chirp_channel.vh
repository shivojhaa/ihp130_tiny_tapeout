// What the radio does to a word: turn the constellation and arrive late.

function [15:0] turned(input [15:0] word, input integer quarters);
    integer q;
    begin
        turned = word;
        for (q = 0; q < quarters; q = q + 1)
            turned = ((turned & 16'h5555) << 1) | ((~turned >> 1) & 16'h5555);
    end
endfunction

// The 16 bits received in the clock where `now` is sent, `late` symbols late.
function [15:0] channel(input [15:0] before, input [15:0] now, input integer late,
                        input integer quarters);
    reg [31:0] both;
    begin
        both    = {turned(before, quarters), turned(now, quarters)};
        channel = both >> (2 * late);
    end
endfunction

function integer distance(input [15:0] a, input [15:0] b);
    integer q;
    begin
        distance = 0;
        for (q = 0; q < 16; q = q + 1) distance = distance + (a[q] ^ b[q]);
    end
endfunction
