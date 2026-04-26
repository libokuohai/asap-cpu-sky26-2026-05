`default_nettype none
module register (
    input hlt, 
    input clk, 
    input rst, 
    input load_a,
    input load_b,
    input enable_a,
    input enable_b,
    input [7:0] data_in_a,
    input [7:0] data_in_b,
    output wire [7:0] out_a,
    output wire [7:0] out_b,
    output wire [7:0] alu_a,
    output wire [7:0] alu_b
);

    reg [7:0] a;
    reg [7:0] b;

always @(posedge clk) begin
    if (rst) begin
            a <= 8'b0;
            b <= 8'b0;
    end else if (!hlt) begin
        if (load_a) a <= data_in_a;
        if (load_b) b <= data_in_b;
    end
end

    assign out_a = (!hlt && enable_a) ? a : 8'bz;
    assign out_b = (!hlt && enable_b) ? b : 8'bz;

    assign alu_a = a;
    assign alu_b = b;

endmodule
