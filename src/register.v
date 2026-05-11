/*
 * The A and B accumulator registers. Both load from the bus. A also feeds the
 * bus (via the top-level mux) and, together with B, the ALU.
 *
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module register (
    input  wire       clk,
    input  wire       rst,
    input  wire       load_a,
    input  wire       load_b,
    input  wire [7:0] data_in,
    output reg  [7:0] a,
    output reg  [7:0] b
);
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      a <= 8'd0;
      b <= 8'd0;
    end else begin
      if (load_a) a <= data_in;
      if (load_b) b <= data_in;
    end
  end
endmodule
