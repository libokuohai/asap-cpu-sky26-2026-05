/*
 * Decimal display driver for the OUT register.
 *
 *   binary (0..255) --double-dabble--> packed BCD --time-multiplex--> 3 digits
 *
 * Drives three discrete single-digit 7-segment displays (NOT one 3-digit
 * module). The seven `seg[6:0]` lines {a..g} are wired in parallel to the
 * segment pins of all three displays; `digit_sel` is a one-hot pick of which
 * display is lit this cycle ([0]=ones, [1]=tens, [2]=hundreds). Segments and
 * selects are active high (assumes a low-side driver transistor on each
 * display's common-cathode pin). The lit display advances every clock, so at
 * the rated 1 MHz all three look steady to the eye.
 *
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module display (
    input  wire       clk,
    input  wire       rst,
    input  wire [7:0] binary,
    output reg  [6:0] seg,        // {g,f,e,d,c,b,a} -> seg[0]=a ... seg[6]=g
    output reg  [2:0] digit_sel   // one-hot: [0]=ones, [1]=tens, [2]=hundreds
);

  // ---- binary -> BCD (combinational double-dabble) ----------------------
  reg [11:0] bcd;
  integer i;
  always @(*) begin
    bcd = 12'd0;
    for (i = 0; i < 8; i = i + 1) begin
      if (bcd[3:0]  >= 4'd5) bcd[3:0]  = bcd[3:0]  + 4'd3;
      if (bcd[7:4]  >= 4'd5) bcd[7:4]  = bcd[7:4]  + 4'd3;
      if (bcd[11:8] >= 4'd5) bcd[11:8] = bcd[11:8] + 4'd3;
      bcd = {bcd[10:0], binary[7-i]};
    end
  end

  // ---- refresh phase: 0 -> 1 -> 2 -> 0, advances every clock ------------
  reg [1:0] phase;
  always @(posedge clk or posedge rst) begin
    if (rst)                phase <= 2'd0;
    else if (phase == 2'd2) phase <= 2'd0;
    else                    phase <= phase + 2'd1;
  end

  // ---- pick the active digit -------------------------------------------
  reg [3:0] nibble;
  always @(*) begin
    case (phase)
      2'd0:    begin nibble = bcd[3:0];   digit_sel = 3'b001; end  // ones
      2'd1:    begin nibble = bcd[7:4];   digit_sel = 3'b010; end  // tens
      default: begin nibble = bcd[11:8];  digit_sel = 3'b100; end  // hundreds
    endcase
  end

  // ---- 7-segment decode ------------------------------------------------
  always @(*) begin
    case (nibble)
      //               gfedcba
      4'd0:    seg = 7'b0111111;
      4'd1:    seg = 7'b0000110;
      4'd2:    seg = 7'b1011011;
      4'd3:    seg = 7'b1001111;
      4'd4:    seg = 7'b1100110;
      4'd5:    seg = 7'b1101101;
      4'd6:    seg = 7'b1111101;
      4'd7:    seg = 7'b0000111;
      4'd8:    seg = 7'b1111111;
      4'd9:    seg = 7'b1101111;
      default: seg = 7'b1000000;  // '-' (shouldn't happen: nibbles are 0..9)
    endcase
  end

endmodule
