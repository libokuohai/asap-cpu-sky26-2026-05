# Tang Nano 9K parallel build

This directory holds an FPGA build flow that is **independent of the TinyTapeout
ASIC pipeline**, but reuses the same RTL in `../src`. It exists so you can flash
your design to a Tang Nano 9K (Gowin GW1NR-9C) and exercise it on real silicon
while the LibreLane / sky130 flow runs in CI.

## Files

| File | Purpose |
| --- | --- |
| `top.v` | Board wrapper. Maps the `tt_um_*` interface to physical pins, divides the 27 MHz clock, and tri-states the `uio` bus. |
| `tang_nano_9k.cst` | Pin constraints. |
| `Makefile` | yosys → nextpnr-himbaechel → gowin_pack → openFPGALoader. |

## Build

```sh
make            # produce build/top.fs
make flash      # load bitstream into SRAM (volatile)
make flash-perm # write to onboard SPI flash (persists)
make clean
```

If your OSS CAD Suite is not at `/home/lbkh/opt/oss-cad-suite`, override:

```sh
OSS_BIN=/path/to/oss-cad-suite/bin make
```

## Pin map (default)

| Tang Nano 9K | tt_um signal | Notes |
| --- | --- | --- |
| pin 52 | `clk` (divided) | 27 MHz crystal, divide-by-32 → ~843 kHz by default |
| pin 4 (S1) | `rst_n` | Active-low button |
| pins 25–32 | `ui_in[7:0]` | RAM data input (program mode) |
| pins 33–40 | `uo_out[7:0]` | 7 segments + segment-select 1 |
| pins 41, 42, 51, 53, 54, 55, 57, 68 | `uio[7:0]` | Bidirectional bus |
| pins 10, 11, 13, 14, 15, 16 | onboard LEDs | Mirror `uo_out[5:0]` (active-low) for live debug |

The 6 onboard LEDs mirror the low six segment lines so you can see activity
without external hardware. To attach the three discrete single-digit 7-segment
displays (segments bussed in parallel, one select line each), follow the mapping
in `info.yaml` against pins 33–42.

> The CPU targets 1 MHz per `info.yaml`. The default divider yields ~843 kHz —
> close enough for hardware verification. For visual single-stepping change
> `CLK_DIV_BITS` in `top.v` to ~22 (~6.4 Hz).

## Keeping FPGA and ASIC in sync

* `info.yaml` lists the canonical source files for the ASIC flow. The
  `Makefile` here mirrors that list as `TT_SRCS`. When you add a new file in
  `../src` **and** instantiate it from `project.v`, append it to *both* places.
* The wrapper instantiates `tt_um_libokuohai_asap_cpu_v2`. If you rename the
  top module in `info.yaml`, update `top.v` to match.
* The cocotb testbench in `../test` continues to drive `tb.v`; nothing here
  affects it.

## RTL status

`project.v` now implements the full SAP-1 CPU and instantiates every module in
`src/` (`controller`, `pc`, `mar`, `ir`, `out_reg`, `register`, `alu`, `ram`,
`display`). `TT_SRCS` in the `Makefile` mirrors `info.yaml`'s `source_files`.
The shared internal bus is a priority mux — there are no internal tri-states —
so the same RTL synthesizes cleanly for both the Tang Nano (yosys/nextpnr) and
the sky130 ASIC (LibreLane). At the default divider (`CLK_DIV_BITS = 5`) the
core runs at ~843 kHz, close to the 1 MHz target in `info.yaml`; the multiplexed
display stays steady at that rate. Drop `CLK_DIV_BITS` to ~22 if you want to
single-step it (the display will then visibly flicker, since it shares the one
clock).

## Verifying pins on your board revision

The clock, reset button, and onboard LED pins are stable across all Tang Nano
9K revisions. The GPIO header pins (25–42, 51–57, 68) are the standard Sipeed
mapping, but if a header pin floats or shorts, double-check against the
schematic for your board revision and edit `tang_nano_9k.cst`.
