`timescale 1ns/1ps

module div32(
    input            clk,
    input            rst_n,
    input            start,
    input[31:0]      dividend,
    input[31:0]      divisor,
    output reg[31:0] quotient,
    output reg[31:0] remainder,
    output reg       ready,
    output reg       div_by_zero
);

    localparam IDLE = 1'b0;
    localparam CALC = 1'b1;

    reg         state;
    reg[5:0]    count;
    reg[31:0]   divisor_reg;
    reg[63:0]   working_reg;

    wire[32:0]  sub_result;
    assign sub_result = working_reg[63:31] - divisor_reg;

    always @(posedge clk, negedge rst_n) begin
        if(!rst_n) begin
            state       <= IDLE;
            count       <= 6'd0;
            divisor_reg <= 32'd0;
            working_reg <= 64'd0;
            quotient    <= 32'd0;
            remainder   <= 32'd0;
            ready       <= 1'b1;
            div_by_zero <= 1'b0;
        end else begin
            case(state)
                IDLE: begin
                    ready <= 1'b1;
                    if(start) begin 
                        ready <= 1'b0;
                        if(divisor == 32'd0) begin
                            div_by_zero <= 1'b1;
                            quotient    <= 32'hFFFFFFFF;
                            remainder   <= dividend;
                            state       <= IDLE;
                        end else begin
                            div_by_zero <= 1'b0;
                            divisor_reg <= divisor;
                            working_reg <= {32'd0, dividend};
                            count       <= 6'd32;
                            state       <= CALC;
                        end
                    end
                end

                CALC: begin
                    if(count > 0) begin
                        count <= count - 1'b1;
                        if(sub_result[32] == 1'b0) begin
                            // Divisor fits
                            working_reg <= {sub_result[31:0], working_reg[30:0], 1'b1};
                        end else begin
                            // Divisor doesn't fit, keep previous remainder value and shift in zero
                            working_reg <= working_reg << 1;
                        end
                    end else begin
                        quotient    <= working_reg[31:0];
                        remainder   <= working_reg[63:32];
                        ready       <= 1'b1;
                        state       <= IDLE;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule