/*
 * Instruction register. Latches a byte off the bus on `load`. The high nibble
 * is the opcode (to the control unit); the low nibble is the operand -- a 4-bit
 * RAM address -- which is driven back onto the bus during execute.
 *
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module ir (
    input  wire       clk,
    input  wire       rst,
    input  wire       load,
    input  wire [7:0] d,
    output wire [3:0] opcode,
    output wire [3:0] operand
);
  reg [7:0] q;
  always @(posedge clk or posedge rst) begin
    if (rst)       q <= 8'd0;
    else if (load) q <= d;
  end
  assign opcode  = q[7:4];
  assign operand = q[3:0];
endmodule
