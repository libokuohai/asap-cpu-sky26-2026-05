/*
 * 16 x 8 RAM. Written from the address/data pins while the chip is in program
 * mode (`we` strobed by uio[7]); read combinationally by the CPU. Not cleared
 * on reset, so a loaded program survives a reset.
 *
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module ram (
    input  wire       clk,
    input  wire       we,
    input  wire [3:0] addr,
    input  wire [7:0] data_in,
    output wire [7:0] data_out
);
  reg [7:0] mem [0:15];

  always @(posedge clk) begin
    if (we) mem[addr] <= data_in;
  end

  assign data_out = mem[addr];
endmodule
