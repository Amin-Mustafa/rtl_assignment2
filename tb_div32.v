`timescale 1ns/1ps

module tb_div32 ();

    reg         clk;
    reg         rst_n;
    reg         start;
    reg  [31:0] dividend;
    reg  [31:0] divisor;
    
    wire [31:0] quotient;
    wire [31:0] remainder;
    wire        ready;
    wire        div_by_zero;

    div32 dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .dividend(dividend),
        .divisor(divisor),
        .quotient(quotient),
        .remainder(remainder),
        .ready(ready),
        .div_by_zero(div_by_zero)
    );

    always #5 clk = ~clk;

    task run_test;
        input[31:0] t_dividend;
        input[31:0] t_divisor;
        begin
            wait(ready == 1'b1);
            @(posedge clk);

            dividend <= t_dividend;
            divisor  <= t_divisor;
            start    <= 1'b1;

            @(posedge clk);
            start    <= 1'b0;

            wait(ready == 1'b0);
            wait(ready == 1'b1);

            @(posedge clk);

            if (div_by_zero) begin
                $display("[TEST] %10d / %10d | DIV_BY_ZERO | Q: %h, R: %d", 
                         t_dividend, t_divisor, quotient, remainder);
            end else begin
                $display("[TEST] %10d / %10d | Q: %10d, R: %10d", 
                         t_dividend, t_divisor, quotient, remainder);
            end

            @(posedge clk);
        end
    endtask

    initial begin
        clk      = 0;
        rst_n    = 0;
        start    = 0;
        dividend = 0;
        divisor  = 0;

        #20 rst_n = 1;
        #10;

        run_test(32'd105, 32'd5);
        run_test(32'd100, 32'd3);
        run_test(32'd10, 32'd50);
        run_test(32'hFFFFFFFF, 32'd1);
        run_test(32'd0, 32'd42);
        run_test(32'hFFFFFFFF, 32'h0000FFFF);

        $finish;
    end

    initial begin
        $dumpfile("build/div_waves.vcd");
        $dumpvars(0, tb_div32);
    end

endmodule