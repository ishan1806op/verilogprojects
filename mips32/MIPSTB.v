module tb_MIPS;

    // Testbench signals
    reg CLK;
    reg RST;
    wire CS;
    wire WE;
    wire [31:0] ADDR;
    wire [31:0] Mem_Bus;

    // Instantiate the MIPS Processor (DUT)
    MIPS mips_processor (
        .CLK(CLK), .RST(RST), .CS(CS), .WE(WE), .ADDR(ADDR), .Mem_Bus(Mem_Bus)
    );

    // Instantiate the Memory
    Memory main_memory (
        .CS(CS), .WE(WE), .CLK(CLK), .ADDR(ADDR), .Mem_Bus(Mem_Bus)
    );

    // Clock generator
    always #5 CLK = ~CLK;

    // Main test sequence
    initial begin
        CLK = 0;
        RST = 1;
        #20;
        RST = 0;

        // Load test program into memory
        $display("Loading program into memory...");
        main_memory.RAM[0]  = 32'h20010006; // addi $1, $0, 6
        main_memory.RAM[1]  = 32'h20020012; // addi $2, $0, 18
        main_memory.RAM[2]  = 32'h00221820; // add  $3, $1, $2
        main_memory.RAM[3]  = 32'h00412022; // sub  $4, $2, $1
        main_memory.RAM[4]  = 32'h0022282a; // slt  $5, $1, $2
        main_memory.RAM[5]  = 32'h00223026; // xor  $6, $1, $2
        main_memory.RAM[6]  = 32'h20070001; // addi $7, $0, 1
        main_memory.RAM[7]  = 32'h20080120; // addi $8, $0, 288
        main_memory.RAM[8]  = 32'h20090003; // addi $9, $0, 3
        
        // FIX: Corrected SW instructions to use $0 as base for standard addressing
        main_memory.RAM[9]  = 32'hac010064; // sw $1, 100($0) -> addr 100, mem[25]
        main_memory.RAM[10] = 32'hac020068; // sw $2, 104($0) -> addr 104, mem[26]
        main_memory.RAM[11] = 32'hac03006c; // sw $3, 108($0) -> addr 108, mem[27]
        main_memory.RAM[12] = 32'hac040070; // sw $4, 112($0) -> addr 112, mem[28]
        main_memory.RAM[13] = 32'hac050074; // sw $5, 116($0) -> addr 116, mem[29]
        
        $display("Program loaded. Starting simulation.");

        #2000; // Let the simulation run

        // Verification
        $display("Simulation finished. Verifying final register and memory states...");
        
        // Expected Register Values
        if (mips_processor.regfile[1] == 6) $display("SUCCESS: $1 = 6"); else $error("FAILURE: $1 is %d", mips_processor.regfile[1]);
        if (mips_processor.regfile[2] == 18) $display("SUCCESS: $2 = 18"); else $error("FAILURE: $2 is %d", mips_processor.regfile[2]);
        if (mips_processor.regfile[3] == 24) $display("SUCCESS: $3 = 24"); else $error("FAILURE: $3 is %d", mips_processor.regfile[3]);
        if (mips_processor.regfile[4] == 12) $display("SUCCESS: $4 = 12"); else $error("FAILURE: $4 is %d", mips_processor.regfile[4]);
        if (mips_processor.regfile[5] == 1) $display("SUCCESS: $5 = 1"); else $error("FAILURE: $5 is %d", mips_processor.regfile[5]);
        if (mips_processor.regfile[6] == 20) $display("SUCCESS: $6 = 20"); else $error("FAILURE: $6 is %d", mips_processor.regfile[6]);
        if (mips_processor.regfile[7] == 1) $display("SUCCESS: $7 = 1"); else $error("FAILURE: $7 is %d", mips_processor.regfile[7]);
        if (mips_processor.regfile[8] == 288) $display("SUCCESS: $8 = 288"); else $error("FAILURE: $8 is %d", mips_processor.regfile[8]);
        if (mips_processor.regfile[9] == 3) $display("SUCCESS: $9 = 3"); else $error("FAILURE: $9 is %d", mips_processor.regfile[9]);

        // Expected Memory Values
        if (main_memory.RAM[25] == 6) $display("SUCCESS: mem[100] = 6"); else $error("FAILURE: mem[100] is %d", main_memory.RAM[25]);
        if (main_memory.RAM[26] == 18) $display("SUCCESS: mem[104] = 18"); else $error("FAILURE: mem[104] is %d", main_memory.RAM[26]);
        if (main_memory.RAM[27] == 24) $display("SUCCESS: mem[108] = 24"); else $error("FAILURE: mem[108] is %d", main_memory.RAM[27]);
        if (main_memory.RAM[28] == 12) $display("SUCCESS: mem[112] = 12"); else $error("FAILURE: mem[112] is %d", main_memory.RAM[28]);
        if (main_memory.RAM[29] == 1) $display("SUCCESS: mem[116] = 1"); else $error("FAILURE: mem[116] is %d", main_memory.RAM[29]);

        $finish;
    end

endmodule