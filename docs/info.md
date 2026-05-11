<!---
This file is the project datasheet. Keep it in sync with the RTL.
-->

## How it works

ASAP CPU v2 is a SAP-1-style 8-bit computer, in the spirit of Ben Eater's
breadboard CPU. It contains:

- a 4-bit **program counter** (`pc.v`),
- a 4-bit **memory address register** (`mar.v`),
- a 16 x 8 **RAM** (`ram.v`),
- an 8-bit **instruction register** (`ir.v`),
- an **A** and a **B** register (`register.v`),
- an 8-bit **adder/subtractor** ALU (`alu.v`),
- an 8-bit **output register** (`out_reg.v`),
- a 3-digit decimal **7-segment display driver** (`display.v`),
- and a hard-wired **control unit** (`controller.v`) driven by a 6-step T-state
  ring counter.

All blocks exchange data over a single 8-bit bus (a priority mux in
`project.v` — no internal tri-states). Every instruction runs in 6 clock
cycles: `T0`–`T1` fetch the instruction (`MAR ← PC`, then `IR ← RAM[MAR]` and
`PC ← PC+1`), `T2`… execute, and any leftover steps are NOPs.

### Instruction set

Each RAM byte is an instruction: opcode in bits `[7:4]`, a 4-bit RAM address in
bits `[3:0]`.

| Opcode | Mnemonic | Operation             |
|:------:|:---------|:----------------------|
| `0x0`  | `LDA n`  | `A ← RAM[n]`          |
| `0x1`  | `ADD n`  | `A ← A + RAM[n]`      |
| `0x2`  | `SUB n`  | `A ← A − RAM[n]`      |
| `0xE`  | `OUT`    | `OUT register ← A`    |
| `0xF`  | `HLT`    | stop the CPU          |

Any other opcode behaves as a NOP. `HLT` latches the CPU into a halted state
until reset; the display keeps refreshing.

### Output / display

The OUT register is shown as a 3-digit decimal number (0–255) on three external
7-segment displays. `display.v` converts the value to BCD (double-dabble) and
time-multiplexes the three digits:

- `uo[6:0]` — segment lines `a`…`g`, active high (`uo[0]` = `a` = "SEG 1", …,
  `uo[6]` = `g` = "SEG 7").
- `uo[7]` — digit select 1 (**ones**), active high.
- `uio[0]` — digit select 2 (**tens**), active high.
- `uio[1]` — digit select 3 (**hundreds**), active high.

Exactly one digit-select line is high at a time and it advances every clock, so
at the rated 1 MHz all three digits look rock-steady. (`uio_oe` is `0x03`: only
`uio[1:0]` are driven as outputs.)

### Programming the RAM

`uio[6]` is the mode pin: **0 = RUN**, **1 = PROGRAM**.

- In **PROGRAM** mode the CPU is frozen. The RAM is written from the pins:
  `uio[5:2]` is the address, `ui[7:0]` is the data byte, and a rising clock
  edge while `uio[7]` is high writes `RAM[uio[5:2]] ← ui[7:0]`.
- In **RUN** mode `uio[7]` is a synchronous reset (clears the PC and registers;
  RAM keeps its contents). The external `rst_n` pin resets in either mode.

## How to test

1. Hold `uio[6] = 1` (PROGRAM mode), pulse `rst_n` low then high.
2. For each program byte: put the address on `uio[5:2]` and the data on
   `ui[7:0]`, raise `uio[7]`, give one clock edge, lower `uio[7]`.
3. Set `uio[6] = 0` (RUN mode) and pulse `uio[7]` high then low — this resets
   the PC to 0 and the CPU starts running.
4. Clock the design and watch the result on the 7-segment displays.

Example: program `LDA 14 ; ADD 15 ; OUT ; HLT` at addresses 0–3, with
`RAM[14] = 5` and `RAM[15] = 3`. After ~24 clocks the display reads `008`.
The cocotb testbench in `test/` exercises exactly this kind of sequence
(add, subtract, chained add, and that `HLT` freezes the output).

## External hardware

Three 7-segment displays, common-cathode style: connect each digit-select line
(`uo[7]`, `uio[0]`, `uio[1]`) to one display's common cathode through a driver
transistor, and tie the seven segment lines (`uo[6:0]`) to all three displays
in parallel; segments and selects are active high. With no external hardware
you can still watch the multiplexed segment pattern on the GPIO, or wire LEDs.
To drive the program-mode inputs you also need eight data switches (`ui[7:0]`),
four address switches (`uio[5:2]`), and the mode / write-reset switches
(`uio[6]`, `uio[7]`).
