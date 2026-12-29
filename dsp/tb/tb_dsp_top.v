// The whole chip: settings over SPI, 20 packets, every mode, every shift, then the
// chirp stream at 4 shifts and 4 rotations. Checks that each output is right and
// that it comes on the right clock.
`timescale 1ns/1ps
`define NAME "dsp_top"
module tb;
    `include "common.vh"
    reg spi_sclk = 0, spi_cs_n = 1, spi_mosi = 0; wire spi_miso;
    `include "spi_master.vh"
    `include "chirp_channel.vh"
    reg [7:0] rx_i = 0, rx_q = 0; reg rx_valid = 0;
    wire spec_trigger, commit_ok, abort_cancel; wire [2:0] trig_instr_id; wire [7:0] trig_price;
    wire [3:0] rf_gain_ctrl; wire [7:0] rf_bias_trim; wire rf_loopback_en;
    wire [15:0] dbg_data; wire dbg_valid;

    dsp_top dut (.clk_dsp(clk_dsp), .rst_n(rst_n), .rx_i(rx_i), .rx_q(rx_q),
        .rx_valid(rx_valid), .spec_trigger(spec_trigger), .commit_ok(commit_ok),
        .abort_cancel(abort_cancel), .trig_instr_id(trig_instr_id), .trig_price(trig_price),
        .spi_sclk(spi_sclk), .spi_cs_n(spi_cs_n), .spi_mosi(spi_mosi), .spi_miso(spi_miso),
        .rf_gain_ctrl(rf_gain_ctrl), .rf_bias_trim(rf_bias_trim),
        .rf_loopback_en(rf_loopback_en), .dbg_data(dbg_data), .dbg_valid(dbg_valid));

    reg [15:0] mem [0:95], w; reg [11:0] want [0:19]; reg [2:0] e;
    integer mode, shift, n, s, p, late, specs, commits, aborts, before;
    reg [19:0] cmem [0:149]; integer words;      // chirp stream: word, output digit

    task load(input integer sh);
        begin
            for (n = 0; n < 96; n = n + 1) mem[n] = 16'h0000;
            case (sh)
                0: $readmemh("vectors/sample_packets.hex",        mem, 0, 79);
                1: $readmemh("vectors/sample_packets_shift1.hex", mem, 0, 80);
                3: $readmemh("vectors/sample_packets_shift3.hex", mem, 0, 80);
                7: $readmemh("vectors/sample_packets_shift7.hex", mem, 0, 80);
            endcase
        end
    endtask

    task run(input integer m, input integer sh);
        begin
            before = failures; specs = 0; commits = 0; aborts = 0;
            load(sh); late = (sh != 0);   // a shifted packet ends one clock later
            rst_n = 0; rx_valid = 0; #100 rst_n = 1; #100;
            spi_write(0, m); spi_write(1, 3); spi_write(2, 20);
            @(negedge clk_dsp); rx_valid = 1;
            for (n = 0; n < 96; n = n + 1) begin
                w = mem[n];
                for (s = 0; s < 8; s = s + 1) begin rx_i[s] = w[2*s+1]; rx_q[s] = w[2*s]; end
                #1 if (m == 3) expect_eq("bypass: dbg_data", dbg_data, w);
                @(negedge clk_dsp);
                // Word n has now been clocked in. Which word of which packet is it?
                p = (n - late) / 4; s = (n - late) % 4;
                e = (m < 3 && n >= late && p < 20) ? want[p] >> (4*m) : 0;
                expect_eq("spec_trigger, right packet and clock", spec_trigger, e[2] && s == 1);
                expect_eq("commit_ok, right packet and clock",    commit_ok,    e[1] && s == 3);
                expect_eq("abort_cancel, right packet and clock", abort_cancel, e[0] && s == 3);
                specs = specs + spec_trigger; commits = commits + commit_ok;
                aborts = aborts + abort_cancel;
                if (spec_trigger === 1) expect_eq("trig_instr_id", trig_instr_id, 3);
            end
            rx_valid = 0; rx_i = 0; rx_q = 0;
            if (m < 3) begin
                spi_read16(8);  expect_eq("cnt_packets",  spi_got16, 20);
                spi_read16(10); expect_eq("cnt_triggers", spi_got16, specs);
                spi_read16(12); expect_eq("cnt_aborts",   spi_got16, aborts);
                spi_read16(14); expect_eq("cnt_hamming_fixes", spi_got16, m == 2 ? 6 : 0);
            end
            $display("  mode %0d, %0d late: %2d triggers %2d commits %2d aborts  %0s",
                     m, sh, specs, commits, aborts, failures == before ? "ok" : "WRONG");
        end
    endtask

    // Chirp mode. The first idle words teach alignment and rotation.
    task run_chirp(input integer sh, input integer turn);
        begin
            before = failures; specs = 0; commits = 0; aborts = 0; late = (sh != 0);
            rst_n = 0; rx_valid = 0; #100 rst_n = 1; #100;
            spi_write(0, 8'h06); spi_write(1, 3); spi_write(2, 20);
            @(negedge clk_dsp); rx_valid = 1;
            w = channel(16'hEB90, 16'hEB90, sh, turn);    // 40 idle words
            for (s = 0; s < 8; s = s + 1) begin rx_i[s] = w[2*s+1]; rx_q[s] = w[2*s]; end
            repeat (40) @(negedge clk_dsp);
            for (n = 0; n < words + 2; n = n + 1) begin
                w = channel(n > 0 ? cmem[n-1][19:4] : 16'hEB90,
                            n < words ? cmem[n][19:4] : 16'hEB90, sh, turn);
                if (n == words + 1) w = channel(16'hEB90, 16'hEB90, sh, turn);
                for (s = 0; s < 8; s = s + 1) begin rx_i[s] = w[2*s+1]; rx_q[s] = w[2*s]; end
                @(negedge clk_dsp);
                e = (n >= late && n - late < words) ? cmem[n - late][2:0] : 3'd0;
                expect_eq("chirp: spec_trigger, right word",  spec_trigger, e[2]);
                expect_eq("chirp: commit_ok, right word",     commit_ok,    e[1]);
                expect_eq("chirp: abort_cancel, right word",  abort_cancel, e[0]);
                specs = specs + spec_trigger; commits = commits + commit_ok;
                aborts = aborts + abort_cancel;
                if (spec_trigger === 1) expect_eq("chirp: trig_instr_id", trig_instr_id, 3);
            end
            rx_valid = 0; rx_i = 0; rx_q = 0;
            spi_read16(8);  expect_eq("chirp: cnt_packets",  spi_got16, 26);
            spi_read16(10); expect_eq("chirp: cnt_triggers", spi_got16, specs);
            spi_read16(12); expect_eq("chirp: cnt_aborts",   spi_got16, aborts);
            spi_read16(16); s = spi_got16;
            spi_read16(18); expect_eq("chirp: ticks from packet start to trigger", spi_got16 - s, 1);
            spi_read16(20); expect_eq("chirp: ticks from packet start to commit",  spi_got16 - s, 4);
            $display("  chirp, %0d late, turned %0d: %2d triggers %2d commits %2d aborts  %0s",
                     sh, turn, specs, commits, aborts, failures == before ? "ok" : "WRONG");
        end
    endtask

    initial begin
        $readmemh("vectors/sample_expected.hex", want);
        for (n = 0; n < 150; n = n + 1) cmem[n] = 20'hx;
        $readmemh("vectors/sample_chirp.hex", cmem);
        words = 0; while (cmem[words] !== 20'hx) words = words + 1;
        for (mode = 0; mode < 4; mode = mode + 1) begin
            run(mode, 0); run(mode, 1); run(mode, 3); run(mode, 7);
        end
        for (shift = 0; shift < 4; shift = shift + 1)
            for (mode = 0; mode < 4; mode = mode + 1)
                run_chirp(shift == 0 ? 0 : 2*shift + 1, mode);
        finish_test;
    end
endmodule
