# Cocotb tests for the ASAP CPU v2 (SAP-1).
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, RisingEdge, Timer

# --- opcodes (high nibble of an instruction byte) ---
LDA = 0x0
ADD = 0x1
SUB = 0x2
OUT = 0xE
HLT = 0xF


def insn(op, operand=0):
    """Assemble a one-byte instruction: opcode in [7:4], 4-bit address in [3:0]."""
    return ((op & 0xF) << 4) | (operand & 0xF)


# --- 7-segment decode (active-high, seg[0]=a .. seg[6]=g) ---
_SEG_TO_DIGIT = {
    0b0111111: 0,
    0b0000110: 1,
    0b1011011: 2,
    0b1001111: 3,
    0b1100110: 4,
    0b1101101: 5,
    0b1111101: 6,
    0b0000111: 7,
    0b1111111: 8,
    0b1101111: 9,
}


def _start_clock(dut):
    cocotb.start_soon(Clock(dut.clk, 10, unit="us").start())


async def reset(dut):
    """Pulse reset and leave the core frozen in program mode."""
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0x40            # MODE=1 (program) -> core stays frozen after reset
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 5)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 3)      # let the input synchronizers see PROGRAM mode


async def program_byte(dut, addr, byte):
    """Write one byte in PROGRAM mode using the synchronized WRITE rising edge."""
    base = 0x40 | ((addr & 0xF) << 2)
    dut.ui_in.value = byte & 0xFF
    dut.uio_in.value = base             # MODE=1, WRITE=0, address stable
    await ClockCycles(dut.clk, 3)
    dut.uio_in.value = base | 0x80      # WRITE rising edge after address/data settled
    await ClockCycles(dut.clk, 3)
    dut.uio_in.value = base             # re-arm WRITE edge detector
    await ClockCycles(dut.clk, 3)


async def start_cpu(dut):
    """Leave program mode, pulse the synchronized run-mode reset, then start at PC=0."""
    dut.ui_in.value = 0
    dut.uio_in.value = 0x00            # MODE=0, RESET=0
    await ClockCycles(dut.clk, 3)
    dut.uio_in.value = 0x80            # MODE=0, RESET=1
    await ClockCycles(dut.clk, 3)
    dut.uio_in.value = 0x00            # RESET=0 -> CPU runs from the next rising edge
    await ClockCycles(dut.clk, 3)


async def load_program(dut, image):
    """Write {addr: byte, ...} into RAM (program mode), then start the CPU at PC=0."""
    for addr, byte in image.items():
        await program_byte(dut, addr, byte)
    await start_cpu(dut)


def _lit_digit(dut):
    """Return (place, digit) for whichever 7-seg digit is currently driven, else None."""
    uo = int(dut.uo_out.value)
    uio = int(dut.uio_out.value)
    seg = uo & 0x7F
    sel = ((uio & 0x3) << 1) | ((uo >> 7) & 0x1)        # {sel3, sel2, sel1}
    place = {0b001: 0, 0b010: 1, 0b100: 2}.get(sel)
    if place is None or seg not in _SEG_TO_DIGIT:
        return None
    return place, _SEG_TO_DIGIT[seg]


async def read_display(dut):
    """Sample the multiplexed display across enough cycles to see all three digits."""
    digits = {}
    for _ in range(12):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")      # let the combinational display logic settle
        hit = _lit_digit(dut)
        if hit is not None:
            digits[hit[0]] = hit[1]
    assert set(digits) == {0, 1, 2}, f"did not observe all three digits, saw {digits}"
    return 100 * digits[2] + 10 * digits[1] + digits[0]


@cocotb.test()
async def test_reset(dut):
    """After reset the OUT register is 0 and only uio[1:0] are configured as outputs."""
    _start_clock(dut)
    await reset(dut)
    assert int(dut.uio_oe.value) == 0x03, "uio_oe should drive only uio[1:0]"
    # still frozen in program mode, so RAM garbage can't reach the OUT register
    assert await read_display(dut) == 0


@cocotb.test()
async def test_add(dut):
    """LDA 14 ; ADD 15 ; OUT ; HLT  with RAM[14]=5, RAM[15]=3  ->  008"""
    _start_clock(dut)
    await reset(dut)
    await load_program(dut, {
        0x0: insn(LDA, 14),
        0x1: insn(ADD, 15),
        0x2: insn(OUT),
        0x3: insn(HLT),
        14:  5,
        15:  3,
    })
    await ClockCycles(dut.clk, 6 * 4 + 6)
    assert await read_display(dut) == 8


@cocotb.test()
async def test_sub(dut):
    """LDA 14 ; SUB 15 ; OUT ; HLT  with RAM[14]=200, RAM[15]=58  ->  142"""
    _start_clock(dut)
    await reset(dut)
    await load_program(dut, {
        0x0: insn(LDA, 14),
        0x1: insn(SUB, 15),
        0x2: insn(OUT),
        0x3: insn(HLT),
        14:  200,
        15:  58,
    })
    await ClockCycles(dut.clk, 6 * 4 + 6)
    assert await read_display(dut) == 142


@cocotb.test()
async def test_chained_add(dut):
    """LDA 13 ; ADD 14 ; ADD 15 ; OUT ; HLT  with 100, 50, 9  ->  159"""
    _start_clock(dut)
    await reset(dut)
    await load_program(dut, {
        0x0: insn(LDA, 13),
        0x1: insn(ADD, 14),
        0x2: insn(ADD, 15),
        0x3: insn(OUT),
        0x4: insn(HLT),
        13:  100,
        14:  50,
        15:  9,
    })
    await ClockCycles(dut.clk, 6 * 5 + 6)
    assert await read_display(dut) == 159


@cocotb.test()
async def test_halt_holds_output(dut):
    """After HLT the output stays put no matter how long the clock keeps running."""
    _start_clock(dut)
    await reset(dut)
    await load_program(dut, {
        0x0: insn(LDA, 15),
        0x1: insn(OUT),
        0x2: insn(HLT),
        15:  99,
    })
    await ClockCycles(dut.clk, 6 * 3 + 6)
    first = await read_display(dut)
    assert first == 99
    await ClockCycles(dut.clk, 100)
    assert await read_display(dut) == first, "output changed after HLT"


@cocotb.test()
async def test_program_write_is_edge_triggered(dut):
    """Holding WRITE high does not repeatedly rewrite RAM if ui_in changes."""
    _start_clock(dut)
    await reset(dut)
    await program_byte(dut, 0x0, insn(LDA, 14))
    await program_byte(dut, 0x1, insn(OUT))
    await program_byte(dut, 0x2, insn(HLT))

    addr = 14
    base = 0x40 | (addr << 2)
    dut.ui_in.value = 5
    dut.uio_in.value = base
    await ClockCycles(dut.clk, 3)
    dut.uio_in.value = base | 0x80
    await ClockCycles(dut.clk, 3)
    dut.ui_in.value = 99
    await ClockCycles(dut.clk, 6)
    dut.uio_in.value = base
    await ClockCycles(dut.clk, 3)

    await start_cpu(dut)
    await ClockCycles(dut.clk, 6 * 3 + 6)
    assert await read_display(dut) == 5


@cocotb.test()
async def test_external_reset_is_asynchronous(dut):
    """rst_n clears the public display state before another clock edge arrives."""
    _start_clock(dut)
    await reset(dut)
    await load_program(dut, {
        0x0: insn(LDA, 15),
        0x1: insn(OUT),
        0x2: insn(HLT),
        15:  99,
    })
    await ClockCycles(dut.clk, 6 * 3 + 6)
    assert await read_display(dut) == 99

    await RisingEdge(dut.clk)
    await Timer(1, unit="us")
    dut.rst_n.value = 0
    await Timer(100, unit="ns")
    assert int(dut.uo_out.value) == 0xBF
    assert int(dut.uio_out.value) & 0x03 == 0
