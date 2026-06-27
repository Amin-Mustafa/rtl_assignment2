`timescale 1ns/1ps

module tb_control_unit();

    reg         clk;
    reg         rst_n;
    
    reg  [31:0] A;
    reg  [31:0] B;
    reg  [3:0]  ALU_Op;
    reg         valid_in;
    
    wire [31:0] Result;
    wire        Ready;
    wire        DivZero;

    // --------------------------------------------------------
    // OPCODE DEFINITIONS (For Testbench Readability)
    // --------------------------------------------------------
    localparam OP_ADD  = 4'b0000;
    localparam OP_SUB  = 4'b0001;
    localparam OP_AND  = 4'b0010;
    localparam OP_XOR  = 4'b0100;
    localparam OP_SLL  = 4'b0101;
    
    localparam OP_MULT = 4'b1000;
    localparam OP_DIV  = 4'b1001;
    localparam OP_MFHI = 4'b1010;
    localparam OP_MFLO = 4'b1011;

    // Instantiate the DUT
    control_unit dut (
        .clk(clk), .rst_n(rst_n), .A(A), .B(B), .ALU_Op(ALU_Op),
        .valid_in(valid_in), .Result(Result), .Ready(Ready), .DivZero(DivZero)
    );

    // 100MHz Clock
    always #5 clk = ~clk;

    // --------------------------------------------------------
    // PIPELINE SIMULATOR & ANNOTATOR TASK
    // --------------------------------------------------------
    task issue_instruction;
        input [31:0] test_a;
        input [31:0] test_b;
        input [3:0]  test_op;
        input [8*6:1] op_name; 
        begin
            // Setup on the falling edge (mimics physical setup time)
            @(negedge clk);
            A        = test_a;
            B        = test_b;
            ALU_Op   = test_op;
            valid_in = 1'b1;

            // WAIT for the combinational hazard logic to settle
            #1; 

            // Hazard Detection (Evaluated cleanly before the posedge)
            if (Ready == 1'b0) begin
                $display("   >>> [PIPELINE STALL] Hazard detected! Freezing CPU for %s...", op_name);
                
                // The CPU freezes. Wait until the background unit finishes and Ready goes high.
                wait(Ready == 1'b1);
            end

            @(posedge clk);

            // Wait 1ns to ensure the DUT's FSM safely captured valid_in=1
            #1; 

            // 6. Formatted Output Annotation
            case (test_op)
                OP_MULT: 
                    $display("[BG LAUNCH] %s : %10d * %10d (Calculating in background...)", op_name, test_a, test_b);
                OP_DIV:  
                    $display("[BG LAUNCH] %s : %10d / %10d (Calculating in background...)", op_name, test_a, test_b);
                OP_MFHI: 
                    if (DivZero)
                        $display("[FETCH HI ] %s : REMAINDER = %10d (EXCEPTION: Div By Zero!)", op_name, Result);
                    else
                        $display("[FETCH HI ] %s : Read HI   = %10d (Hex: %8h)", op_name, Result, Result);
                OP_MFLO: 
                    $display("[FETCH LO ] %s : Read LO   = %10d (Hex: %8h)", op_name, Result, Result);
                default: 
                    $display("[FAST EXEC] %s : A=%8h, B=%8h | Result = %8h", op_name, test_a, test_b, Result);
            endcase
            
            // Clear the bus for the next cycle
            valid_in = 1'b0;
        end
    endtask

    // --------------------------------------------------------
    // TEST VECTORS
    // --------------------------------------------------------
    initial begin
        clk = 0; rst_n = 0; A = 0; B = 0; ALU_Op = 0; valid_in = 0;
        #25 rst_n = 1; 

        // Issue MULT (100 * 5). Does not stall.
        issue_instruction(32'd100, 32'd5, OP_MULT, "MULT  ");
        
        // Fast ops run instantly while MULT computes
        issue_instruction(32'd10,  32'd10, OP_ADD, "ADD   ");
        issue_instruction(32'd50,  32'd25, OP_SUB, "SUB   ");
        
        // Attempt to read result. Stalls pipeline until MULT finishes.
        issue_instruction(32'd0,   32'd0,  OP_MFLO, "MFLO  ");


        // Max 32-bit uint * 2. 
        // Expected 64-bit Product: 0x00000001_FFFFFFFE
        issue_instruction(32'hFFFFFFFF, 32'd2, OP_MULT, "MULT  ");
        
        // Do some independent bitwise work
        issue_instruction(32'hFFFF0000, 32'h0000FFFF, OP_AND, "AND   ");
        
        // Fetch lower 32 bits (Stalls here)
        issue_instruction(32'd0, 32'd0, OP_MFLO, "MFLO  ");
        // Fetch upper 32 bits (Instantly prints, as MULT is already done)
        issue_instruction(32'd0, 32'd0, OP_MFHI, "MFHI  ");

        // Issue Division by Zero (42 / 0)
        issue_instruction(32'd42, 32'd0, OP_DIV, "DIV   ");
        
        // We can execute a fast shift before fetching the answer
        issue_instruction(32'h00000001, 32'd4, OP_SLL, "SLL   ");

        // Fetch quotient (Fallback for Div0 is 0xFFFFFFFF)
        issue_instruction(32'd0, 32'd0, OP_MFLO, "MFLO  ");
        // Fetch remainder (For Div0, remainder = original dividend = 42)
        issue_instruction(32'd0, 32'd0, OP_MFHI, "MFHI  ");

        // Launch a MULT
        issue_instruction(32'd12, 32'd12, OP_MULT, "MULT  ");
        
        // Immediately try to launch a DIV before the MULT finishes.
        // The Hazard Unit MUST stall this second launch!
        issue_instruction(32'd100, 32'd2, OP_DIV, "DIV   ");
        
        // Retrieve the DIV answer once it finally runs
        issue_instruction(32'd0, 32'd0, OP_MFLO, "MFLO  ");

        $display("\n=== All Tests Complete ===");
        $finish;
    end

    initial begin 
        $dumpfile("build/control_waves.vcd");
        $dumpvars(0, tb_control_unit);
    end

endmodule