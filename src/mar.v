/*
 * 4-bit memory address register. Latches the low nibble of the bus on `load`;
 * its output addresses the RAM during instruction execution.
 *
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module mar (
    input  wire       clk,
    input  wire       rst,
    input  wire       load,
    input  wire [3:0] d,
    output reg  [3:0] q
);
  always @(posedge clk or posedge rst) begin
    if (rst)       q <= 4'd0;
    else if (load) q <= d;
  end
endmodule
