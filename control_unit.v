`timescale 1ns / 1ps

module control_unit (
    input  wire        clk,
    input  wire        rst_n,
    
    input  wire [31:0] A,
    input  wire [31:0] B,
    input  wire [3:0]  ALU_Op,
    input  wire        valid_in, 
    
    output reg  [63:0] Result,
    output wire        Ready, 
    output wire        DivZero
);

    localparam OP_MULT = 4'b1000;
    localparam OP_DIV  = 4'b1001;

    wire is_mult = (ALU_Op == OP_MULT);
    wire is_div  = (ALU_Op == OP_DIV);
    wire is_fast = (!is_mult && !is_div);

    wire [31:0] fast_res;
    wire [63:0] mult_res;
    wire [31:0] div_quo, div_rem;
    
    wire mult_ready, div_ready, internal_div_zero;
    reg mult_start, div_start;

    fast_alu U_FAST (
        .A(A), .B(B), .ALU_Op(ALU_Op), .result(fast_res)
    );

    mul32 U_MULT (
        .clk(clk), .rst_n(rst_n), .start(mult_start),
        .multiplicand(A), .multiplier(B), 
        .product(mult_res), .ready(mult_ready)
    );

    div32 U_DIV (
        .clk(clk), .rst_n(rst_n), .start(div_start),
        .dividend(A), .divisor(B), 
        .quotient(div_quo), .remainder(div_rem), 
        .ready(div_ready), .div_by_zero(internal_div_zero)
    );

    localparam S_IDLE  = 2'b00;
    localparam S_START = 2'b01;
    localparam S_WAIT  = 2'b10;
    reg [1:0] state;

    wire busy = (state != S_IDLE) || (valid_in && !is_fast);
    
    assign Ready   = !busy;
    assign DivZero = is_div ? internal_div_zero : 1'b0;

    always @(*) begin
        if (is_mult)      Result = mult_res;
        else if (is_div)  Result = {div_rem, div_quo};
        else              Result = {32'd0, fast_res}; 
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= S_IDLE;
            mult_start <= 1'b0;
            div_start  <= 1'b0;
        end else begin
            case (state)
                S_IDLE: begin
                    mult_start <= 1'b0;
                    div_start  <= 1'b0;
                    
                    if (valid_in && !is_fast) begin
                        if (is_mult) mult_start <= 1'b1;
                        if (is_div)  div_start  <= 1'b1;
                        state <= S_START;
                    end
                end

                S_START: begin
                    mult_start <= 1'b0;
                    div_start  <= 1'b0;
                    state      <= S_WAIT;
                end

                S_WAIT: begin
                    // Wait for the specific sub-module to finish its calculation
                    if ((is_mult && mult_ready) || (is_div && div_ready)) begin
                        state <= S_IDLE;
                    end
                end
                
                default: state <= S_IDLE;
            endcase
        end
    end

endmodule