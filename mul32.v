`timescale 1ns / 1ps

module mult32 (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    input  wire [31:0] multiplicand,
    input  wire [31:0] multiplier,
    
    output reg  [63:0] product,
    output reg         ready
);

    localparam IDLE = 2'b00;
    localparam MULT = 2'b01;
    localparam DONE = 2'b10;

    reg [1:0] state;
    reg [5:0] count; // 6-bit counter for the 32 cycles


    reg [31:0] A;
    reg [31:0] B;
    reg [63:0] P;


    wire [32:0] adder_out;
    assign adder_out = P[63:32] + A; 
    
    wire b0 = B[0];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state   <= IDLE;
            ready   <= 1'b1; // Default state is ready to accept operations
            A       <= 32'd0;
            B       <= 32'd0;
            P       <= 64'd0;
            count   <= 6'd0;
            product <= 64'd0;
        end else begin
            case (state)
                IDLE: begin
                    ready <= 1'b1;
                    if (start) begin
                        ready <= 1'b0; // Busy! Pull ready low.
                        A     <= multiplicand;
                        B     <= multiplier;
                        P     <= 64'd0;       
                        count <= 6'd32;   
                        state <= MULT;
                    end
                end

                MULT: begin
                    count <= count - 6'd1;
                    B     <= {1'b0, B[31:1]};
                    
                    if (b0 == 1'b1) begin
                        P <= {adder_out, P[31:1]};
                    end else begin
                        P <= {1'b0, P[63:1]};
                    end

                    if (count == 6'd1) begin
                        state <= DONE;
                    end
                end

                DONE: begin
                    product <= P;
                    ready   <= 1'b1; // Calculation complete
                    state   <= IDLE;
                end
                
                default: state <= IDLE;
            endcase
        end
    end

endmodule