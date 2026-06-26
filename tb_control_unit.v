`timescale 1ns/1ps

module tb_control_unit();

    reg         clk;
    reg         rst_n;
    
    reg  [31:0] A;
    reg  [31:0] B;
    reg  [3:0]  ALU_Op;
    reg         valid_in;
    
    wire [63:0] Result;
    wire        Ready;
    wire        DivZero;

    // Instantiate
    control_unit dut (
        .clk(clk),
        .rst_n(rst_n),
        .A(A),
        .B(B),
        .ALU_Op(ALU_Op),
        .valid_in(valid_in),
        .Result(Result),
        .Ready(Ready),
        .DivZero(DivZero)
    );

    // 100MHz Clock
    always #5 clk = ~clk;

    task issue_instruction;
        input [31:0] test_a;
        input [31:0] test_b;
        input [3:0]  test_op;
        input [8*4:1] op_name;
        begin
            // 1. Issue the instruction (Setup on negedge)
            @(negedge clk);
            A        = test_a;
            B        = test_b;
            ALU_Op   = test_op;
            valid_in = 1'b1; // Assert Issue Strobe

            // 2. Wait for the posedge so the Master FSM latches it
            @(posedge clk);
            
            // 3. THE FIX: Drop valid_in immediately so we don't infinitely re-trigger
            @(negedge clk);
            valid_in = 1'b0; 

            // 4. Hazard Logic: If the FSM pulled Ready low, stall the pipeline
            if (Ready == 1'b0) begin
                wait(Ready == 1'b1);
                @(posedge clk); // Align perfectly for the result print
            end

            // 5. Print the correctly latched Result
            if (ALU_Op == 4'b1001) begin
                if (DivZero)
                    $display("[%s] EXCEPTION: Divide by Zero! A: %10d | Q: %h, R: %h", 
                             op_name, test_a, Result[31:0], Result[63:32]);
                else
                    $display("[%s] A: %10d, B: %10d | Q: %10d, R: %10d", 
                             op_name, test_a, test_b, Result[31:0], Result[63:32]);
            end 
            else if (ALU_Op == 4'b1000) begin
                $display("[%s] A: %10d, B: %10d | Product: %16h", op_name, test_a, test_b, Result);
            end 
            else begin
                $display("[%s] A: %10d, B: %10d | Result:  %16h", op_name, test_a, test_b, Result[31:0]);
            end
        end
    endtask

    // --------------------------------------------------------
    // TEST VECTORS
    // --------------------------------------------------------
    initial begin
        // System Reset
        clk      = 0;
        rst_n    = 0;
        A        = 0;
        B        = 0;
        ALU_Op   = 0;
        valid_in = 0;
        
        #25 rst_n = 1; // Release reset async to clock

        $display("\n=== FAST PATH TESTS ===");
        issue_instruction(32'd100, 32'd25, 4'b0000, "ADD ");
        issue_instruction(32'd100, 32'd25, 4'b0001, "SUB ");
        issue_instruction(32'hFFFFFFFF, 32'h0000000F, 4'b0010, "AND ");

        $display("\n=== MULTIPLIER TESTS ===");
        issue_instruction(32'd10,  32'd15, 4'b1000, "MULT"); // Normal
        issue_instruction(32'd999, 32'd0,  4'b1000, "MULT"); // Multiply by zero
        issue_instruction(32'hFFFFFFFF, 32'd2, 4'b1000, "MULT"); // Large number * 2

        $display("\n=== DIVIDER TESTS ===");
        issue_instruction(32'd105, 32'd10, 4'b1001, "DIV "); // Normal (Q:10, R:5)
        issue_instruction(32'd10,  32'd105, 4'b1001, "DIV "); // Divisor larger than dividend (Q:0, R:10)
        
        $display("\n=== EXCEPTIONS ===");
        issue_instruction(32'd42,  32'd0,  4'b1001, "DIV0"); // Divide by Zero

        $display("\n=== BACK-TO-BACK ===");
        // Testing that the FSM recovers cleanly and allows fast ops immediately 
        // after a slow op without accidentally swallowing cycles.
        issue_instruction(32'd5,   32'd5,  4'b0000, "ADD ");
        issue_instruction(32'd12,  32'd12, 4'b1000, "MULT");
        issue_instruction(32'd20,  32'd10, 4'b0001, "SUB ");
        issue_instruction(32'd100, 32'd3,  4'b1001, "DIV ");
        issue_instruction(32'hFF,  32'd4,  4'b0101, "SLL "); // Fast shift right after DIV

        $display("\n=== All Tests Complete ===");
        $finish;
    end

    // VCD Dump for waveform viewing
    initial begin
        $dumpfile("build/waves.vcd");
        $dumpvars(0, tb_control_unit);
    end

endmodule