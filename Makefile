# Run inside the tool container (see README.md).

.PHONY: check vectors rf-check gds

check: ## Test vectors are current and the RTL compiles
	python3 vectors/gen_packets.py --check
	iverilog -g2001 -Wall -t null -s dsp_top dsp/rtl/*.v
	@echo "rtl: OK"

vectors: ## Regenerate vectors/*.hex
	python3 vectors/gen_packets.py

rf-check: ## npn13G2 S-parameters: proves ngspice and the PDK models work
	cd rf/testbench && ngspice -b npn13g2_sparam.spice

gds: ## Harden dsp_top and copy the hand-off files to dsp/release/
	librelane --manual-pdk --pdk ihp-sg13g2 --save-views-to build/dsp dsp/pnr/config.yaml
	mkdir -p dsp/release
	cp build/dsp/gds/dsp_top.gds build/dsp/lef/dsp_top.lef build/dsp/lib/*/*.lib dsp/release/
	cp build/dsp/nl/dsp_top.nl.v dsp/release/dsp_top_gl.v
