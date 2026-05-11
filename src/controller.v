/*
 * SAP-1 control unit.
 *
 * A mod-6 T-state counter feeds a hard-wired microcode lookup. Every
 * instruction takes 6 clock cycles: T0..T1 fetch, T2.. execute, the rest NOP.
 * While `freeze` is high (HLT executed, or the chip is in program mode) the
 * counter holds and every control line is forced low, i.e. a NOP -- so nothing
 * in the datapath changes.
 *
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module controller (
    input  wire       clk,
    input  wire       rst,
    input  wire       freeze,
    input  wire [3:0] opcode,
    output reg        o_hlt,   // halt
    output reg        o_mi,    // MAR  <- bus
    output reg        o_ro,    // RAM[MAR] -> bus
    output reg        o_io,    // IR operand -> bus
    output reg        o_ii,    // IR   <- bus
    output reg        o_ai,    // A    <- bus
    output reg        o_ao,    // A    -> bus
    output reg        o_eo,    // ALU result -> bus
    output reg        o_su,    // ALU subtract
    output reg        o_bi,    // B    <- bus
    output reg        o_oi,    // OUT  <- bus
    output reg        o_ce,    // PC   <- PC + 1
    output reg        o_co     // PC   -> bus
);

  localparam [3:0] OP_LDA = 4'h0,
                   OP_ADD = 4'h1,
                   OP_SUB = 4'h2,
                   OP_OUT = 4'hE,
                   OP_HLT = 4'hF;

  // -------------------------------------------------------------------------
  // T-state counter: 0 -> 1 -> 2 -> 3 -> 4 -> 5 -> 0
  // -------------------------------------------------------------------------
  reg [2:0] t;
  always @(posedge clk or posedge rst) begin
    if (rst)          t <= 3'd0;
    else if (!freeze) t <= (t == 3'd5) ? 3'd0 : t + 3'd1;
  end

  // -------------------------------------------------------------------------
  // Microcode
  // -------------------------------------------------------------------------
  always @(*) begin
    {o_hlt, o_mi, o_ro, o_io, o_ii, o_ai, o_ao, o_eo, o_su, o_bi, o_oi, o_ce, o_co} = 13'b0;

    if (!freeze) begin
      if (t == 3'd0) begin
        // fetch 1: MAR <- PC
        o_mi = 1'b1;
        o_co = 1'b1;
      end else if (t == 3'd1) begin
        // fetch 2: IR <- RAM[MAR]; PC++
        o_ro = 1'b1;
        o_ii = 1'b1;
        o_ce = 1'b1;
      end else begin
        // execute (t >= 2)
        case (opcode)
          OP_LDA: begin                       // A <- RAM[operand]
            if (t == 3'd2) begin o_io = 1'b1; o_mi = 1'b1; end   // MAR <- operand
            if (t == 3'd3) begin o_ro = 1'b1; o_ai = 1'b1; end   // A   <- RAM[MAR]
          end
          OP_ADD: begin                       // A <- A + RAM[operand]
            if (t == 3'd2) begin o_io = 1'b1; o_mi = 1'b1; end
            if (t == 3'd3) begin o_ro = 1'b1; o_bi = 1'b1; end   // B <- RAM[MAR]
            if (t == 3'd4) begin o_eo = 1'b1; o_ai = 1'b1; end   // A <- A + B
          end
          OP_SUB: begin                       // A <- A - RAM[operand]
            if (t == 3'd2) begin o_io = 1'b1; o_mi = 1'b1; end
            if (t == 3'd3) begin o_ro = 1'b1; o_bi = 1'b1; end
            if (t == 3'd4) begin o_eo = 1'b1; o_ai = 1'b1; o_su = 1'b1; end  // A <- A - B
          end
          OP_OUT: begin                       // OUT <- A
            if (t == 3'd2) begin o_ao = 1'b1; o_oi = 1'b1; end
          end
          OP_HLT: o_hlt = 1'b1;               // halt
          default: ;                          // unknown opcode -> NOP
        endcase
      end
    end
  end

endmodule
