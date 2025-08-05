`timescale 1ns / 1ps

module MIPS(
    input CLK,
    input RST,
    output reg CS,
    output reg WE,
    output reg [31:0] ADDR,
    inout [31:0] Mem_Bus
);

    reg [31:0] pc;
    reg [31:0] instr;
    reg [31:0] regfile[0:31];
    reg [31:0] alu_result;
    reg [3:0] state;
    reg [5:0] op;
    reg [31:0] readreg1, readreg2;
    reg alu_uses_imm;
    reg mem_read;

    reg [4:0] dest_reg_addr_piped;
    reg reg_write_en_piped;
    reg mem_to_reg_piped;

    wire [5:0] opcode = instr[31:26];
    wire [4:0] rs_addr = instr[25:21];
    wire [4:0] rt_addr = instr[20:16];
    wire [4:0] rd_addr = instr[15:11];
    wire [15:0] immediate = instr[15:0];
    wire [31:0] sign_ext_imm = {{16{immediate[15]}}, immediate};
    wire [31:0] alu_input2 = alu_uses_imm ? sign_ext_imm : readreg2;

    assign Mem_Bus = (mem_read == 1'b1) ? 32'bz : readreg2;

    always @(posedge CLK or posedge RST) begin
        if (RST) begin
            state <= 0;
            pc <= 0;
            CS <= 0;
            WE <= 0;
            ADDR <= 0;
            instr <= 0;
            mem_read <= 1;
            reg_write_en_piped <= 0;
            for (integer i = 0; i < 32; i = i + 1) begin
                regfile[i] <= 0;
            end
        end else begin
            case (state)
                3'd0: begin
                    CS <= 1;
                    WE <= 0;
                    ADDR <= pc;
                    mem_read <= 1;
                    state <= 3'd1;
                end

                3'd1: begin
                    instr <= Mem_Bus;
                    state <= 3'd2;
                end

                3'd2: begin
                    readreg1 <= regfile[rs_addr];
                    readreg2 <= regfile[rt_addr];

                    if (opcode == 6'b000000) begin
                        op <= instr[5:0];
                        alu_uses_imm <= 0;
                        dest_reg_addr_piped <= rd_addr;
                        reg_write_en_piped <= 1;
                        mem_to_reg_piped <= 0;
                    end else begin
                        case(opcode)
                            6'b100011, 6'b101011, 6'b001000: op <= 6'b100000;
                            6'b001100: op <= 6'b100100;
                            6'b001101: op <= 6'b100101;
                            6'b000100, 6'b000101: op <= 6'b100010;
                            default: op <= 6'b000000;
                        endcase
                        alu_uses_imm <= 1;
                        dest_reg_addr_piped <= rt_addr;
                        
                        if (opcode == 6'b101011 || opcode == 6'b000100 || opcode == 6'b000101) begin
                            reg_write_en_piped <= 0;
                        end else begin
                            reg_write_en_piped <= 1;
                        end
                        mem_to_reg_piped <= (opcode == 6'b100011);
                    end
                    state <= 3'd3;
                end

                3'd3: begin
                    case (op)
                        6'b100000: alu_result <= readreg1 + alu_input2;
                        6'b100010: alu_result <= readreg1 - alu_input2;
                        6'b100100: alu_result <= readreg1 & alu_input2;
                        6'b100101: alu_result <= readreg1 | alu_input2;
                        6'b100110: alu_result <= readreg1 ^ alu_input2;
                        6'b101010: alu_result <= ($signed(readreg1) < $signed(readreg2)) ? 32'd1 : 32'd0;
                        default: alu_result <= 0;
                    endcase
                    state <= 3'd4;
                end

                3'd4: begin
                    case (opcode)
                        6'b100011: begin
                            CS <= 1; WE <= 0; ADDR <= alu_result; mem_read <= 1; state <= 3'd5;
                        end
                        6'b101011: begin
                            CS <= 1; WE <= 1; ADDR <= alu_result; mem_read <= 0; state <= 3'd6;
                        end
                        6'b000100: begin
                            if (readreg1 == readreg2) pc <= pc + 4 + (sign_ext_imm << 2);
                            else pc <= pc + 4;
                            state <= 3'd0;
                        end
                        6'b000101: begin
                            if (readreg1 != readreg2) pc <= pc + 4 + (sign_ext_imm << 2);
                            else pc <= pc + 4;
                            state <= 3'd0;
                        end
                        default: state <= 3'd5;
                    endcase
                end

                3'd5: begin
                    if (reg_write_en_piped) begin
                        if (mem_to_reg_piped) begin
                            regfile[dest_reg_addr_piped] <= Mem_Bus;
                        end else begin
                            regfile[dest_reg_addr_piped] <= alu_result;
                        end
                    end
                    pc <= pc + 4;
                    state <= 3'd0;
                end

                3'd6: begin
                    CS <= 0; WE <= 0; mem_read <= 1; pc <= pc + 4; state <= 3'd0;
                end
            endcase
        end
    end
endmodule


module Memory(
    input CS,
    input WE,
    input CLK,
    input [31:0] ADDR,
    inout [31:0] Mem_Bus
);
    reg [31:0] RAM[0:1023];

    assign Mem_Bus = (CS && !WE) ? RAM[ADDR[11:2]] : 32'bz;

    always @(posedge CLK) begin
        if (CS && WE) begin
            RAM[ADDR[11:2]] <= Mem_Bus;
        end
    end
endmodule