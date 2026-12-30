# IHP's transistors for Keysight ADS

IHP's open kit has no ADS version. These files give ADS the three high-speed npn transistors, as Verilog-A, which ADS reads directly. Size, process corner, self-heating, the substrate connection and noise are all included.

| File | Transistor | Emitters `Nx` | Length `le` | V_CE up to |
|---|---|---|---|---|
| `npn13G2.va` | Fastest; use this one first | 1 to 10 | fixed, 0.9 µm | 1.6 V |
| `npn13G2l.va` | Same speed class, longer emitter | 1 to 4 | 1 to 2.5 µm | 1.6 V |
| `npn13G2v.va` | Higher voltage, for example for the PA | 1 to 4 | 1 to 5 µm | 2.2 V |

**Not tested in ADS itself.** The files were checked in two other simulators (below). Do the five-minute check in this page before you trust a design to them.

Not included: resizable layout cells, DRC and LVS, resistors, capacitors, MOS transistors, random mismatch, and the metal stack for Momentum. Those need IHP's own ADS kit, which must never be committed here, or KLayout with the open kit.

## Load one into ADS

From Keysight's manual [Using Verilog-A in ADS](https://edadownload.software.keysight.com/eedl/ads/2011/pdf/veriloga.pdf) (2011; menus may have moved since).

1. Copy the `.va` files into a folder named `veriloga` inside your workspace.
2. Make a new schematic named `HBT_13G2`. **Do not name it `npn13G2`**: with the same name as the module, ADS simulates the empty schematic instead of the model.
3. Place four pins, numbered in this order: 1 collector, 2 base, 3 emitter, 4 substrate.
4. In the symbol view, generate a symbol or copy a four-pin npn symbol.
5. Open File > Design Parameters. Set Model to *Built-in Component*, Simulate As to `npn13G2`, and Component Instance Name to `X`.
6. On the Parameters tab, add the parameters you want to change:

   | Parameter | Default | Meaning |
   |---|---|---|
   | `Nx` | 1 | Number of emitters |
   | `le` | 2.5e-6 | Emitter length in metres, only in the `l` and `v` devices |
   | `corner` | 0 | 0 typical, 1 best (fast), 2 worst (slow) |
   | `selft` | 1 | Self-heating on or off |
   | `trise` | 0 | Extra temperature in °C, for heat from neighbours |

7. Type `HBT_13G2` into the component box of your own schematic and place it. Connect the substrate pin to ground. The first simulation compiles the file.

## Five-minute check

Bias `npn13G2` with `Nx=4`, V_BE 0.90 V, V_CE 1.2 V, emitter and substrate grounded. **Set the simulation temperature to 27 °C**, because ADS starts at 25. Run DC and 1 to 400 GHz S-parameters. You should get:

| | Expected |
|---|---|
| Collector current | 6.372 mA |
| Base current | 12.80 µA |
| f_T | 337 GHz |
| f_max | 442 GHz |
| Gain at 82 GHz (maximum stable gain) | 13.0 dB |
| Minimum noise figure at 82 GHz | 2.5 dB |
| Noise figure in 50 Ω at 82 GHz | 3.2 dB |

`reference/npn13g2_nx4.s2p` and `reference/npn13g2_nx4_dc.txt` hold the full curves; put them on the same plot. The lines should lie on top of each other. If they do not, check temperature, pin order and `Nx` first. Noise figure may read up to 0.1 dB higher if your setup refers it to 290 K; these values are referred to 27 °C.

These are bare transistors with no wiring. A real stage gets less gain.

## How it was checked

```bash
make ads-check
```

compares the files with IHP's own model in ngspice over 35 combinations of size, corner and temperature (−40 to 125 °C), and prints the largest difference:

| | Largest difference |
|---|---|
| Collector current | 0.0002% |
| Base current | 0.1% |
| Y-parameters, 1 to 400 GHz | 0.01% |
| Noise, 10 Hz to 400 GHz, without `rbp` | 0.4% |
| Self-heating, against IHP's model held at the junction temperature | 0.05% |

All three files also compile with ADMS, a Verilog-A compiler unrelated to the one used for ngspice. `npn13G2.va` was run that way in Xyce, and gives the same currents to 0.0001% and the same Y-parameters from 10 to 400 GHz.

## Where ngspice is wrong

IHP's model uses the VBIC code built into ngspice. Version 47, the one in our tool container, has five errors there. The files here do not, so expect these differences from `make rf-check`:

| ngspice 47 | Evidence | Effect |
|---|---|---|
| Self-heating in AC has the wrong sign | At V_BE 0.92 V the DC curve has a slope of 0.111 S; AC at 1 kHz gives 0.067 S | Wrong gain and output resistance at baseband. Small at 82 GHz |
| Self-heating is wrong away from 27 °C | Differs from the same device held at its junction temperature | Currents off by up to 4% |
| Heats up too slowly | Acts like 1 pJ/K at `Nx=1`; IHP's file says 0.43 | Wrong thermal settling |
| Too much noise from `rbp` | Hundreds of times the value from the VBIC equations at 1 GHz | 50 Ω noise figure 3.35 dB instead of 3.15 dB |
| `xrb` and `xrc` reach only part of the resistances | The VBIC source applies them to all | Y-parameters off by up to 8% at 125 °C |

For noise, temperature or baseband work in ngspice, use the `.va` file there too. `reference.spice` shows how.

## Rebuild

`make_models.py` writes the three `.va` files from the open kit, so do not edit them by hand:

```bash
python3 rf/ads/make_models.py $PDK_ROOT/ihp-sg13g2
```

The equations are the Compact Model Coalition's VBIC 1.3 (`LICENSE-VBIC.txt`), the parameters are IHP's (`LICENSE-IHP.txt`, Apache 2.0). Each file's header lists what was changed.
