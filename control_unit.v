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
    localparam OP_MFHI = 4'b1010; // Move From HI
    localparam OP_MFLO = 4'b1011; // Move From LO

    wire is_mult = (ALU_Op == OP_MULT);
    wire is_div  = (ALU_Op == OP_DIV);
    wire is_mfhi = (ALU_Op == OP_MFHI);
    wire is_mflo = (ALU_Op == OP_MFLO);
    wire is_fast = (!is_mult && !is_div && !is_mfhi && !is_mflo);

    reg [31:0] HI;
    reg [31:0] LO;

    reg [31:0] op_A;
    reg [31:0] op_B;

    wire [31:0] fast_res;
    wire [63:0] mult_res;
    wire [31:0] div_quo, div_rem;
    
    wire mult_ready, div_ready, internal_div_zero;
    reg mult_start, div_start;
    
    reg bg_is_mult; 
    reg bg_is_div;

    fast_alu U_FAST (
        .A(A), .B(B), .ALU_Op(ALU_Op), .result(fast_res)
    );

    mul32 U_MULT (
        .clk(clk), .rst_n(rst_n), .start(mult_start),
        .multiplicand(op_A), .multiplier(op_B), 
        .product(mult_res), .ready(mult_ready)
    );

    div32 U_DIV (
        .clk(clk), .rst_n(rst_n), .start(div_start),
        .dividend(op_A), .divisor(op_B), 
        .quotient(div_quo), .remainder(div_rem), 
        .ready(div_ready), .div_by_zero(internal_div_zero)
    );

    localparam S_IDLE  = 2'b00;
    localparam S_START = 2'b01;
    localparam S_WAIT  = 2'b10;
    reg [1:0] state;

    wire bg_active = (state != S_IDLE);

    wire data_hazard       = valid_in && (is_mfhi || is_mflo) && bg_active;
    wire structural_hazard = valid_in && (is_mult || is_div) && bg_active;

    // The CPU pipeline stalls only if there is a detected hazard.
    assign Ready = !(data_hazard || structural_hazard);
    
    assign DivZero = internal_div_zero; // Only flag on division

    always @(*) begin
        if (is_mfhi)      Result = HI;
        else if (is_mflo) Result = LO;
        else              Result = fast_res; // Default for ADD, SUB, etc.
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= S_IDLE;
            mult_start <= 1'b0;
            div_start  <= 1'b0;
            bg_is_mult <= 1'b0;
            bg_is_div  <= 1'b0;
            HI <= 32'd0;
            LO <= 32'd0;
            op_A <= 32'd0;
            op_B <= 32'd0;
        end else begin
            case (state)
                S_IDLE: begin
                    mult_start <= 1'b0;
                    div_start  <= 1'b0;
                    
                    // Only start if we received a valid instruction AND we aren't stalling
                    if (valid_in && (is_mult || is_div) && Ready) begin
                        op_A <= A;
                        op_B <= B;
                        if (is_mult) begin 
                            mult_start <= 1'b1; 
                            bg_is_mult <= 1'b1; 
                            bg_is_div  <= 1'b0;
                        end
                        if (is_div) begin 
                            div_start  <= 1'b1; 
                            bg_is_div  <= 1'b1;
                            bg_is_mult <= 1'b0;
                        end
                        state <= S_START;
                    end
                end

                S_START: begin
                    mult_start <= 1'b0;
                    div_start  <= 1'b0;
                    state      <= S_WAIT;
                end

                S_WAIT: begin
                    // When the specific background unit finishes, latch results to HI/LO
                    if (bg_is_mult && mult_ready) begin
                        HI    <= mult_res[63:32];
                        LO    <= mult_res[31:0];
                        state <= S_IDLE;
                    end 
                    else if (bg_is_div && div_ready) begin
                        HI    <= div_rem;
                        LO    <= div_quo;
                        state <= S_IDLE;
                    end
                end
                
                default: state <= S_IDLE;
            endcase
        end
    end

endmodule