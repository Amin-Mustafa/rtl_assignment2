`timescale 1ns/1ps

module tb_mult32 ();

    reg         clk;
    reg         rst_n;
    reg         start;
    reg  [31:0] multiplicand;
    reg  [31:0] multiplier;
    
    wire [63:0] product;
    wire        ready;

    // Instantiate the Device Under Test (DUT)
    mult32 dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .multiplicand(multiplicand),
        .multiplier(multiplier),
        .product(product),
        .ready(ready)
    );

    // 100MHz Clock Generation
    always #5 clk = ~clk;

    // Test execution task
    task run_test;
        input [31:0] t_multiplicand;
        input [31:0] t_multiplier;
        begin
            // Wait for ALU to be ready
            wait(ready == 1'b1);
            @(posedge clk);

            // Apply inputs and pulse start
            multiplicand <= t_multiplicand;
            multiplier   <= t_multiplier;
            start        <= 1'b1;

            @(posedge clk);
            start        <= 1'b0;

            // Wait for ready to drop (busy) and then come back up (done)
            wait(ready == 1'b0);
            wait(ready == 1'b1);

            @(posedge clk);

            // Display formatted results
            $display("[TEST] %10d * %10d | Product: %20d (Hex: %16h)", 
                     t_multiplicand, t_multiplier, product, product);

            @(posedge clk);
        end
    endtask

    initial begin
        // Initialize signals
        clk          = 0;
        rst_n        = 0;
        start        = 0;
        multiplicand = 0;
        multiplier   = 0;

        // Release reset
        #20 rst_n = 1;
        #10;

        run_test(32'd105, 32'd5);                 // Simple multiplication
        run_test(32'd1000, 32'd3000);             // Larger numbers
        run_test(32'd0, 32'd42);                  // Multiply by zero
        run_test(32'd42, 32'd0);                  // Multiply by zero (reversed)
        run_test(32'hFFFFFFFF, 32'd2);            // Max 32-bit uint * 2
        run_test(32'hFFFFFFFF, 32'hFFFFFFFF);     // Max * Max (should yield 0xFFFFFFFE00000001)

        $finish;
    end

    // VCD Dump for waveform viewing
    initial begin
        $dumpfile("build/waves_mult.vcd");
        $dumpvars(0, tb_mult32);
    end

endmodule