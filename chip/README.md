# Chip assembly

Joint work, led by shivojhaa. Starts when both `rf/release/` and `dsp/release/` have a block in them.

Pad ring, guard rings, separate RF and digital supplies, dummy fill, then DRC, density and LVS on the whole chip.

- Start from [ihp-sg13g2-librelane-template](https://github.com/IHP-GmbH/ihp-sg13g2-librelane-template), which builds the pad ring, seal ring and fill, and place `dsp_top` and the RF block in it as macros.
- Keep dummy fill away from inductors and transmission lines, and run the EM simulation with the fill that remains.
