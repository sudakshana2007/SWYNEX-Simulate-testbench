module logic_ctrl (
    input  wire clk,
    input  wire reset,     
    input  wire enable,
    input  wire input_a,
    input  wire input_b,
    output wire q_comb,    // truth-table output (next-state value)
    output reg  q_reg      // registered output
);
    assign q_comb = ~reset & enable & input_a & input_b;

    initial q_reg = 1'b0;

    always @(posedge clk) begin
        if (reset) q_reg <= 1'b0;
        else       q_reg <= q_comb;
    end
endmodule
