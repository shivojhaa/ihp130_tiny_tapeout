// Shared by every testbench: a clock, a reset and a check that counts failures.
// Set NAME before including it.

reg clk_dsp = 1'b0;
reg rst_n   = 1'b0;
always #8 clk_dsp = ~clk_dsp;   // 16 ns period = 62.5 MHz

integer checks = 0, failures = 0;

// Record one result. Prints the first five failures in full.
task check(input ok, input [8*60:1] what, input [31:0] got, input [31:0] want);
    begin
        checks = checks + 1;
        if (!ok) begin
            failures = failures + 1;
            if (failures <= 5)
                $display("  %0t ns  %0s: got %0d (0x%0h), want %0d (0x%0h)",
                         $time, what, got, got, want, want);
        end
    end
endtask

task expect_eq(input [8*60:1] what, input [31:0] got, input [31:0] want);
    check(got === want, what, got, want);
endtask

task finish_test;
    begin
        if (failures == 0) $display("PASS  %0s  (%0d checks)", `NAME, checks);
        else $display("FAIL  %0s  (%0d of %0d checks)", `NAME, failures, checks);
        $finish(0);
    end
endtask

initial begin
    $timeformat(-9, 0, "", 0);
    $dumpfile({"build/", `NAME, ".vcd"});
    $dumpvars;
end
