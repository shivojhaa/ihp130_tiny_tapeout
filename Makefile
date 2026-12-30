# Run inside the tool container (see README.md).

.PHONY: check test vectors rf-check ads-check gds

# In the order they are easiest to write
BLOCKS = debug_mux latency_timer hamming_dec trigger_engine crc16_checker sync_aligner spi_regfile chirp_word chirp_trigger chirp_sync dsp_top

check: ## Test vectors are current and the RTL compiles
	python3 vectors/gen_packets.py --check
	iverilog -g2001 -Wall -t null -s dsp_top dsp/rtl/*.v
	@echo "rtl: OK"

test: $(BLOCKS:%=build/%.vvp) ## Run every DSP test
	@for b in $(BLOCKS); do vvp build/$$b.vvp | grep -E '^(PASS|FAIL)'; done

test-%: build/%.vvp ## Run one test and show its details, e.g. make test-hamming_dec
	@vvp $< | grep -v '^VCD\|finish called\|Not enough words'

build/%.vvp: dsp/tb/tb_%.v dsp/tb/*.vh dsp/rtl/*.v
	@mkdir -p build
	iverilog -g2005 -Wall -Wno-timescale -I dsp/tb -s tb -o $@ $< dsp/rtl/*.v

vectors: ## Regenerate vectors/*.hex
	python3 vectors/gen_packets.py

rf-check: ## npn13G2 S-parameters: proves ngspice and the PDK models work
	cd rf/testbench && ngspice -b npn13g2_sparam.spice

ads-check: ## Verilog-A transistors for ADS: reference numbers, then compare with IHP's models
	mkdir -p build
	openvaf-r rf/ads/npn13G2.va -o build/npn13G2.osdi
	cd rf/ads && ngspice -b reference.spice
	python3 rf/ads/check.py

gds: ## Harden dsp_top and copy the hand-off files to dsp/release/
	librelane --manual-pdk --pdk ihp-sg13g2 --save-views-to build/dsp dsp/pnr/config.yaml
	mkdir -p dsp/release
	cp build/dsp/gds/dsp_top.gds build/dsp/lef/dsp_top.lef build/dsp/lib/*/*.lib dsp/release/
	cp build/dsp/nl/dsp_top.nl.v dsp/release/dsp_top_gl.v
