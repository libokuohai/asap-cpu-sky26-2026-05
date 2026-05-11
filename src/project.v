/*
 * ASAP CPU v2 -- a SAP-1-style 8-bit CPU for Tiny Tapeout.
 *
 * Copyright (c) 2026 Aaron Libokuohai Bovensiepen
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_libokuohai_asap_cpu_v2 (
    input  wire [7:0] ui_in,    // RAM data byte (program mode)
    output wire [7:0] uo_out,   // [6:0] = 7-seg {a..g}, [7] = digit select 1 (ones)
    input  wire [7:0] uio_in,   // [7] = WRITE/RESET, [6] = MODE, [5:2] = RAM addr (program mode)
    output wire [7:0] uio_out,  // [1] = digit select 3 (hundreds), [0] = digit select 2 (tens)
    output wire [7:0] uio_oe,   // 1 = drive; only [1:0] are outputs here
    input  wire       ena,      // always 1 when powered (unused)
    input  wire       clk,      // clock
    input  wire       rst_n     // active-low reset
);

  // -------------------------------------------------------------------------
  // Reset
  // -------------------------------------------------------------------------
  wire ext_reset = ~rst_n;                                // raw async external reset

  // Reset synchronizer: assert asynchronously the instant rst_n drops, but
  // deassert synchronously so no flop in the design sees a recovery/removal
  // violation when rst_n is released near a clock edge. Everything below uses
  // rst_sync (or rst, derived from it) -- never the raw ext_reset.
  reg rst_meta, rst_sync;
  always @(posedge clk or posedge ext_reset) begin
    if (ext_reset) begin
      rst_meta <= 1'b1;
      rst_sync <= 1'b1;
    end else begin
      rst_meta <= 1'b0;
      rst_sync <= rst_meta;
    end
  end

  // -------------------------------------------------------------------------
  // Mode / control pins
  // -------------------------------------------------------------------------
  // Synchronize external programming pins into the CPU clock domain. The UI/UIO
  // pins may be driven by switches or another board clock, so the CPU only uses
  // the synchronized copies below.
  reg [7:0] ui_meta;
  reg [7:0] ui_sync;
  reg [7:0] uio_meta;
  reg [7:0] uio_sync;
  always @(posedge clk or posedge rst_sync) begin
    if (rst_sync) begin
      ui_meta  <= 8'd0;
      ui_sync  <= 8'd0;
      uio_meta <= 8'd0;
      uio_sync <= 8'd0;
    end else begin
      ui_meta  <= ui_in;
      ui_sync  <= ui_meta;
      uio_meta <= uio_in;
      uio_sync <= uio_meta;
    end
  end

  wire        program_mode = uio_sync[6];                 // 0 = run, 1 = program RAM
  wire [3:0]  prog_addr    = uio_sync[5:2];               // RAM address while programming
  wire [7:0]  prog_data    = ui_sync;                     // RAM data while programming
  wire        write_reset  = uio_sync[7];                 // WRITE in program mode, RESET in run mode

  // Program writes are edge-captured so holding WRITE high cannot repeatedly
  // rewrite RAM every CPU clock.
  reg write_reset_d;
  always @(posedge clk or posedge rst_sync) begin
    if (rst_sync) write_reset_d <= 1'b0;
    else          write_reset_d <= write_reset;
  end
  wire write_reset_rise = write_reset & ~write_reset_d;

  wire prog_write = program_mode & write_reset_rise;

  // Run-mode reset: pulsing uio[7] while MODE=0 restarts the core. Register it
  // so the internal reset (rst) stays clean and glitch-free with synchronous
  // deassertion even though the datapath consumes it on async-reset ports. It
  // clears only on the external reset, never on rst itself (no feedback loop).
  reg run_reset;
  always @(posedge clk or posedge rst_sync) begin
    if (rst_sync) run_reset <= 1'b0;
    else          run_reset <= (~program_mode) & write_reset;
  end
  wire rst = rst_sync | run_reset;                        // active-high internal reset

  // -------------------------------------------------------------------------
  // Halt: the HLT instruction latches `halted`; programming also freezes the
  // core. When frozen the control unit emits an all-zero (NOP) control word.
  // -------------------------------------------------------------------------
  reg  halted;
  wire freeze = halted | program_mode;

  // -------------------------------------------------------------------------
  // Inter-module signals
  // -------------------------------------------------------------------------
  wire [3:0] pc_q;
  wire [3:0] mar_q;
  wire [3:0] opcode;
  wire [3:0] operand;
  wire [7:0] a_q;
  wire [7:0] b_q;
  wire [7:0] out_q;
  wire [7:0] alu_result;
  wire       alu_carry;
  wire       alu_zero;
  wire [7:0] ram_dout;
  wire [6:0] seg;
  wire [2:0] digit_sel;          // [0]=ones, [1]=tens, [2]=hundreds (active high)

  // control word
  wire c_hlt;  // halt
  wire c_mi;   // MAR <- bus
  wire c_ro;   // RAM[MAR] -> bus
  wire c_io;   // IR operand -> bus
  wire c_ii;   // IR <- bus
  wire c_ai;   // A <- bus
  wire c_ao;   // A -> bus
  wire c_eo;   // ALU result -> bus
  wire c_su;   // ALU subtract
  wire c_bi;   // B <- bus
  wire c_oi;   // OUT <- bus
  wire c_ce;   // PC <- PC + 1
  wire c_co;   // PC -> bus

  // -------------------------------------------------------------------------
  // Shared 8-bit bus: a priority mux over the "drive the bus" controls. The
  // microcode only ever asserts one at a time; the priority order just gives a
  // defined value if something ever went wrong, and keeps the design ASIC-
  // friendly (no internal tri-states).
  // -------------------------------------------------------------------------
  wire [7:0] bus = c_co ? {4'b0000, pc_q}
                 : c_ro ? ram_dout
                 : c_io ? {4'b0000, operand}
                 : c_ao ? a_q
                 : c_eo ? alu_result
                 :        8'h00;

  // RAM is addressed by the MAR while running, by the address pins while programming.
  wire [3:0] ram_addr = program_mode ? prog_addr : mar_q;

  // -------------------------------------------------------------------------
  // Control unit
  // -------------------------------------------------------------------------
  controller u_ctl (
      .clk    (clk),
      .rst    (rst),
      .freeze (freeze),
      .opcode (opcode),
      .o_hlt  (c_hlt),
      .o_mi   (c_mi),
      .o_ro   (c_ro),
      .o_io   (c_io),
      .o_ii   (c_ii),
      .o_ai   (c_ai),
      .o_ao   (c_ao),
      .o_eo   (c_eo),
      .o_su   (c_su),
      .o_bi   (c_bi),
      .o_oi   (c_oi),
      .o_ce   (c_ce),
      .o_co   (c_co)
  );

  always @(posedge clk or posedge rst) begin
    if (rst) halted <= 1'b0;
    else     halted <= halted | c_hlt;
  end

  // -------------------------------------------------------------------------
  // Datapath
  // -------------------------------------------------------------------------
  pc u_pc (
      .clk (clk),
      .rst (rst),
      .inc (c_ce),
      .q   (pc_q)
  );

  mar u_mar (
      .clk  (clk),
      .rst  (rst),
      .load (c_mi),
      .d    (bus[3:0]),
      .q    (mar_q)
  );

  ir u_ir (
      .clk     (clk),
      .rst     (rst),
      .load    (c_ii),
      .d       (bus),
      .opcode  (opcode),
      .operand (operand)
  );

  register u_reg (
      .clk     (clk),
      .rst     (rst),
      .load_a  (c_ai),
      .load_b  (c_bi),
      .data_in (bus),
      .a       (a_q),
      .b       (b_q)
  );

  alu u_alu (
      .a      (a_q),
      .b      (b_q),
      .sub    (c_su),
      .result (alu_result),
      .carry  (alu_carry),
      .zero   (alu_zero)
  );

  out_reg u_out (
      .clk  (clk),
      .rst  (rst),
      .load (c_oi),
      .d    (bus),
      .q    (out_q)
  );

  ram u_ram (
      .clk      (clk),
      .we       (prog_write),
      .addr     (ram_addr),
      .data_in  (prog_data),
      .data_out (ram_dout)
  );

  display u_disp (
      .clk       (clk),
      .rst       (rst),
      .binary    (out_q),
      .seg       (seg),
      .digit_sel (digit_sel)
  );

  // -------------------------------------------------------------------------
  // Pin outputs
  // -------------------------------------------------------------------------
  assign uo_out  = {digit_sel[0], seg};                     // [7]=sel1(ones), [6:0]=segments
  assign uio_out = {6'b000000, digit_sel[2], digit_sel[1]}; // [1]=sel3(hundreds), [0]=sel2(tens)
  assign uio_oe  = 8'b0000_0011;                            // only uio[1:0] are driven

  // -------------------------------------------------------------------------
  // Unused inputs / outputs (keep the linter quiet)
  // -------------------------------------------------------------------------
  wire _unused = &{ena, uio_sync[1:0], alu_carry, alu_zero, 1'b0};

endmodule
