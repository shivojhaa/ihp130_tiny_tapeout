# E-band trading link

A radio receiver chip for trading data at 80–84 GHz, designed in IHP's open SG13G2 130 nm SiGe process. The radio delivers 1 Gb/s of QPSK. The digital half acts on a trade as soon as the packet's first word arrives, because that word is a chirp that names the instrument and says "big move". The header and the checksum then confirm or cancel.

This is a design for a conference paper; no fabrication is planned.

## Who owns what

| Folder | Owner | Contents |
|---|---|---|
| [`rf/`](rf/README.md) | shivojhaa | 80–84 GHz front end, slicers, deserializer |
| [`dsp/`](dsp/README.md) | mono | `dsp_top` Verilog, tests, hardening. Your own experiments go in `dsp/practice/` |
| [`vectors/`](vectors/README.md) | shivojhaa | Test packets and expected results |
| [`chip/`](chip/README.md) | both, shivojhaa leads | Full-chip assembly |
| [`paper/`](paper/README.md) | both, mono first author | The paper |
| [`docs/interface.md`](docs/interface.md) | both | The contract between the two halves |
| [`docs/decisions.md`](docs/decisions.md) | both | What is still open, and choices already made |

## Setup

Both of us use the same container, so tools and PDK are the same version. You need [Docker](https://docs.docker.com/get-docker/), Git and about 20 GB of disk.

1. Get this repo and the container's start scripts:

   ```bash
   git clone https://github.com/shivojhaa/ihp130_tiny_tapeout
   git clone --depth 1 https://github.com/iic-jku/iic-osic-tools
   ```

2. Start the container. The first start downloads about 4 GB.

   ```bash
   cd iic-osic-tools
   DESIGNS="$PWD/../ihp130_tiny_tapeout" DOCKER_TAG=2026.12 ./start_vnc.sh
   ```

   On Windows, set `DESIGNS` and `DOCKER_TAG` with `SET`, then run `start_vnc.bat`.

3. Open the address the script prints (normally <http://localhost>, password `abc123`). In a terminal there:

   ```bash
   cd /foss/designs
   make check test rf-check
   ```

   You should see `vectors: OK`, `rtl: OK`, a PASS or FAIL line for each DSP block, and an f_T near 338 GHz. Blocks that are not written yet say FAIL.

The container has Xschem, ngspice, Xyce, KLayout, openEMS, Palace, Icarus Verilog, Verilator, GTKWave and LibreLane, with the IHP PDK already selected. ADS is the one tool it lacks.

## Working together

- Work on a branch such as `rf/lna` or `dsp/hamming`, then open a pull request into `main`. Use Git outside the container.
- Merge your own folder when you are ready. Changes to `docs/interface.md`, the `dsp_top` ports or the vector format need both of us.
- Stay with container version `2026.12`. If we upgrade, we upgrade together.
- This repo is public. Never commit IHP's ADS kit or anything else covered by an agreement.
