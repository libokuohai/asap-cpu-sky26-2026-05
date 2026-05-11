/*
 * 8-bit adder / subtractor.
 *
 * `carry` and `zero` are computed and exposed for a possible future
 * conditional-jump extension; the current SAP-1 instruction set leaves them
 * unconnected.
 *
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module alu (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire       sub,
    output wire [7:0] result,
    output wire       carry,
    output wire       zero
);
  wire [8:0] sum  = {1'b0, a} + {1'b0, b};
  wire [7:0] diff = a - b;

  assign result = sub ? diff : sum[7:0];
  assign carry  = sub ? (a < b) : sum[8];   // borrow on subtract, carry-out on add
  assign zero   = (result == 8'd0);
endmodule
