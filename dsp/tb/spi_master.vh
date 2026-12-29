// A slow SPI master for testbenches: 5 MHz, mode 0. Needs clk_dsp's module to
// declare spi_sclk, spi_cs_n, spi_mosi and spi_miso.

reg [7:0] spi_got;

// Send the first `bits` bits of a frame. A normal transfer is 16.
task spi_frame(input [15:0] frame, input integer bits);
    integer i;
    begin
        spi_cs_n = 0; #200;
        for (i = 15; i > 15 - bits; i = i - 1) begin
            spi_mosi = frame[i]; #100;
            spi_sclk = 1; if (i < 8) spi_got[i] = spi_miso;
            #100 spi_sclk = 0;
        end
        #200 spi_cs_n = 1; #200;
    end
endtask

task spi_write(input [6:0] addr, input [7:0] data); spi_frame({1'b1, addr, data}, 16); endtask
task spi_read(input [6:0] addr);                    spi_frame({1'b0, addr, 8'h00}, 16); endtask

// Read a 16-bit value: high byte at addr, low byte at addr + 1.
reg [15:0] spi_got16;
task spi_read16(input [6:0] addr);
    begin
        spi_read(addr);     spi_got16[15:8] = spi_got;
        spi_read(addr + 1); spi_got16[7:0]  = spi_got;
    end
endtask
