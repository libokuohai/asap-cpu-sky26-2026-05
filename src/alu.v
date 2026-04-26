`default_nettype none
module alu (
    input hlt, 
    input [7:0] a, 
    input [7:0] b, 
    input enable, 
    input sub, 
    output wire [7:0] alu_out, 
    output wire carry_flag, 
    output wire zero_flag
);

    wire [8:0] result;

    assign result = sub ? a - b : a + b; 

    assign alu_out = (enable && !hlt) ? result[7:0] : 8'bz;
    assign carry_flag = sub ? (a < b) : result[8];
    assign zero_flag = (result[7:0] == 8'b0) ? 1'b1 : 1'b0;

endmodule
