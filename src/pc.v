/*
 * 4-bit program counter. Increments on `inc`; cleared on `rst`. The classic
 * SAP-1 instruction set has no jumps, so there is no load path.
 *
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module pc (
    input  wire       clk,
    input  wire       rst,
    input  wire       inc,
    output reg  [3:0] q
);
  always @(posedge clk or posedge rst) begin
    if (rst)      q <= 4'd0;
    else if (inc) q <= q + 4'd1;
  end
endmodule
