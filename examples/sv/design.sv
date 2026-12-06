// Original educational RTL. All modules here are synthesizable.
module dd_add #(parameter W = 4)(
    input logic [W-1:0] a, b,
    output logic [W-1:0] sum,
    output logic carry, overflow
);
    assign {carry, sum} = {1'b0, a} + {1'b0, b};
    assign overflow = (a[W-1] == b[W-1]) && (a[W-1] != sum[W-1]);
endmodule

module dd_counter(input logic clk, reset, en, output logic [1:0] count);
    always_ff @(posedge clk)
        if (reset) count <= 2'b0;
        else if (en) count <= count + 2'b01;
endmodule

module dd_core(
    input logic clk, reset,
    output logic [31:0] pc,
    input logic [31:0] instr,
    input logic instr_ok,
    output logic [31:0] data_addr, store_data,
    output logic store_en,
    input logic [31:0] load_data,
    input logic data_ok,
    input logic [4:0] probe_reg,
    output logic [31:0] probe_value,
    output logic stopped, fault
);
    logic [31:0] regs [0:31];
    logic [31:0] pc_next, a, b, imm, write_value;
    logic [4:0] rs, rt, rd, write_reg;
    logic [5:0] op;
    logic write_en, do_stop, do_fault;
    integer i;

    assign op = instr[31:26];
    assign rs = instr[25:21];
    assign rt = instr[20:16];
    assign rd = instr[15:11];
    assign a = (rs == 5'd0) ? 32'd0 : regs[rs];
    assign b = (rt == 5'd0) ? 32'd0 : regs[rt];
    assign imm = {{16{instr[15]}}, instr[15:0]};
    assign data_addr = a + imm;
    assign store_data = b;
    assign probe_value = (probe_reg == 5'd0) ? 32'd0 : regs[probe_reg];

    always_comb begin
        pc_next = pc + 32'd4;
        write_value = 32'b0;
        write_reg = 5'b0;
        write_en = 1'b0;
        do_stop = 1'b0;
        do_fault = 1'b0;
        store_en = 1'b0;
        if (!reset && !stopped && !fault) begin
            if (!instr_ok || (pc[1:0] != 2'b0)) do_fault = 1'b1;
            else if (instr == 32'hffffffff) do_stop = 1'b1;
            else if (instr != 32'b0) begin
                case (op)
                    6'd0: begin
                        write_reg = rd;
                        write_en = 1'b1;
                        if (instr[10:6] != 5'b0) do_fault = 1'b1;
                        case (instr[5:0])
                            6'd33: write_value = a + b;
                            6'd35: write_value = a - b;
                            6'd36: write_value = a & b;
                            6'd37: write_value = a | b;
                            6'd42: write_value = {31'b0, $signed(a) < $signed(b)};
                            default: do_fault = 1'b1;
                        endcase
                    end
                    6'd9: begin
                        write_reg = rt;
                        write_value = a + imm;
                        write_en = 1'b1;
                    end
                    6'd35: begin
                        if (!data_ok || (data_addr[1:0] != 2'b0)) do_fault = 1'b1;
                        else begin
                            write_reg = rt;
                            write_value = load_data;
                            write_en = 1'b1;
                        end
                    end
                    6'd43: begin
                        if (!data_ok || (data_addr[1:0] != 2'b0)) do_fault = 1'b1;
                        else store_en = 1'b1;
                    end
                    6'd4: if (a == b) pc_next = pc + 32'd4 + (imm << 2);
                    default: do_fault = 1'b1;
                endcase
            end
        end
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            pc <= 32'b0;
            stopped <= 1'b0;
            fault <= 1'b0;
            for (i = 0; i < 32; i = i+1) regs[i] <= 32'b0;
        end else if (!stopped && !fault) begin
            if (do_fault) fault <= 1'b1;
            else if (do_stop) stopped <= 1'b1;
            else begin
                pc <= pc_next;
                if (write_en && (write_reg != 5'b0)) regs[write_reg] <= write_value;
            end
        end
    end
endmodule
