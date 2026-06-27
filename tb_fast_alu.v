`timescale 1ns/1ps

module tb_fast_alu();

    reg  [31:0] A;
    reg  [31:0] B;
    reg  [3:0]  ALU_Op;
    
    wire [31:0] result;

    // Instantiate the Device Under Test (DUT)
    fast_alu dut (
        .A(A),
        .B(B),
        .ALU_Op(ALU_Op),
        .result(result)
    );

    // Helper task to run a test and format the output
    task run_test;
        input [31:0] test_a;
        input [31:0] test_b;
        input [3:0]  test_op;
        input [8*4:1] op_name; // 4-character string for printing
        begin
            A      = test_a;
            B      = test_b;
            ALU_Op = test_op;
            
            #10; // Wait for combinational logic to settle
            
            $display("[TEST %s] A: %h, B: %h | result: %h", op_name, A, B, result);
        end
    endtask

    initial begin
        // Initialize inputs
        A      = 32'd0;
        B      = 32'd0;
        ALU_Op = 4'b0000;
        
        #20;
        
        // Addition & Subtraction Tests
        run_test(32'h00000010, 32'h00000005, 4'b0000, "ADD "); // 16 + 5 = 21 (0x15)
        run_test(32'h00000010, 32'h00000005, 4'b0001, "SUB "); // 16 - 5 = 11 (0x0B)
        run_test(32'h00000005, 32'h00000010, 4'b0001, "SUB "); // 5 - 16 = -11 (0xFFFFFFF5)

        // Logical Tests
        run_test(32'hFFFF0000, 32'h0F0F0F0F, 4'b0010, "AND "); // Masking
        run_test(32'hFFFF0000, 32'h0000FFFF, 4'b0011, "OR  "); // Should yield 0xFFFFFFFF
        run_test(32'hAAAAAAAA, 32'hFFFFFFFF, 4'b0100, "XOR "); // Bit inversion (0x55555555)

        // Shift Tests
        run_test(32'h00000001, 32'h00000004, 4'b0101, "SLL "); // 1 << 4 = 16 (0x10)
        run_test(32'h00000010, 32'h00000002, 4'b0110, "SRL "); // 16 >> 2 = 4 (0x04)
        
        // Arithmetic Shift Test (Sign Extension)
        // Shift 0x80000000 right by 4. 
        // Logical shift yields 0x08000000. Arithmetic yields 0xF8000000.
        run_test(32'h80000000, 32'h00000004, 4'b0111, "SRA "); 

        $display("--- Tests Complete ---");
        $finish;
    end

    // VCD dump for waveform viewing
    initial begin
        $dumpfile("build/fast_waves.vcd");
        $dumpvars(0, tb_fast_alu);
    end

endmodule