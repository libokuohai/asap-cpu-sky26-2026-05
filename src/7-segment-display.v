`default_nettype none
module display (
    input reg[7:0] binary, 
    input clk, 
    input hlt, 
    output ones_place, 
    output tens_place, 
    output hundreds_place
);

    wire [4:0] one;
    wire [4:0] ten;
    wire [4:0] hundred;

    reg [7:0] rest = binary;

    reg pass = 0;

    always @(posedge clk) begin
        if (!hlt) begin
            if ((rest - 100) > 0 && pass == 0) begin
                hundred <= hundred + 1;
                rest <= rest - 100;
            end
            else begin
                pass <= 1;
            end

            if (pass == 1 && (rest - 10) > 0) begin
                pass <= 0;
                ten <= ten + 1;
                rest <= rest - 10;
            end
            else begin
                pass <= 1;
            end

            if (pass == 1 && (rest - 1) > 0) begin
                one <= one + 1
                rest <= rest - 1;
            end
        end
    end

endmodule
