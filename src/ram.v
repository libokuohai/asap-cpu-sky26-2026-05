`default_nettype none
module ram (
    input wire clk, 
    input wire hlt, 
    input wire enable, 
    input wire write,  
    input wire [3:0] addr, 
    input wire [7:0] data_in,
    output wire [7:0] data_out
);

    reg [7:0] memory [0:15];

    always @(posedge clk) begin
        if (!hlt && write) begin
            memory[addr] <= data_in;
        end
    end

    assign data_out = (enable && !hlt) ? memory[addr] : 8'bz;

endmodule