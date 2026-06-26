`timescale 1ns / 1ps

module fast_alu (
    input  wire [31:0] A,
    input  wire [31:0] B,
    input  wire [3:0]  ALU_Op,
    
    output reg  [31:0] result
);

    // Opcodes
    localparam OP_ADD = 4'b0000;
    localparam OP_SUB = 4'b0001;
    localparam OP_AND = 4'b0010;
    localparam OP_OR  = 4'b0011;
    localparam OP_XOR = 4'b0100;
    localparam OP_SLL = 4'b0101; // Shift Left Logical
    localparam OP_SRL = 4'b0110; // Shift Right Logical
    localparam OP_SRA = 4'b0111; // Shift Right Arithmetic

    // Adder-subtractor
    wire        is_sub      = (ALU_Op == OP_SUB);
    wire [31:0] b_mux       = is_sub ? ~B : B;
    wire [31:0] add_sub_res = A + b_mux + is_sub;

    // Logic operations
    wire [31:0] and_res = A & B;
    wire [31:0] or_res  = A | B;
    wire [31:0] xor_res = A ^ B;

    // Shift operations
    wire [31:0] sll_res = A << B[4:0];
    wire [31:0] srl_res = A >> B[4:0];
    wire [31:0] sra_res = $signed(A) >>> B[4:0];

    // Output selection mux
    always @(*) begin
        case (ALU_Op)
            OP_ADD: result = add_sub_res;
            OP_SUB: result = add_sub_res;
            OP_AND: result = and_res;
            OP_OR:  result = or_res;
            OP_XOR: result = xor_res;
            OP_SLL: result = sll_res;
            OP_SRL: result = srl_res;
            OP_SRA: result = sra_res;
            default: result = 32'd0;
        endcase
    end
endmodule