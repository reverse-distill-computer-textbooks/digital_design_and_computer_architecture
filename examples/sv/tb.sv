`timescale 1ns/1ps
module tb;
    logic clk = 0;
    always #5 clk = ~clk;
    logic reset = 1, en = 0;
    logic [1:0] count;
    logic [3:0] x, y, sum;
    logic carry, overflow;
    logic [31:0] pc, instr, data_addr, store_data, load_data, probe_value;
    logic [4:0] probe_reg;
    logic instr_ok, data_ok, stopped, fault, store_en;
    logic [31:0] imem [0:20];
    logic [31:0] dmem [0:31];
    logic [31:0] exp_regs [0:10];
    integer cycles, i, j;
    integer raw_sum, signed_sum;

    dd_add adder(.a(x), .b(y), .sum(sum), .carry(carry), .overflow(overflow));
    dd_counter counter(.clk, .reset, .en, .count);
    dd_core core(.clk, .reset, .pc, .instr, .instr_ok, .data_addr, .store_data, .store_en,
                 .load_data, .data_ok, .probe_reg, .probe_value, .stopped, .fault);
    assign instr_ok = (pc < 32'd84);
    assign instr = instr_ok ? imem[pc[6:2]] : 32'b0;
    assign data_ok = (data_addr < 32'd128);
    assign load_data = data_ok ? dmem[data_addr[6:2]] : 32'b0;

    always @(posedge clk) if (store_en) dmem[data_addr[6:2]] <= store_data;

    // Exhaustive datapath checks while the CPU is held in reset.
    initial begin
        $readmemh("examples/program.hex", imem);
        for (i = 0; i < 32; i = i+1) dmem[i] = 0;
        probe_reg = 0;
        for (i = 0; i < 16; i = i+1) begin
            for (j = 0; j < 16; j = j+1) begin
                x = i[3:0]; y = j[3:0]; #1;
                raw_sum = i + j;
                signed_sum = (i < 8 ? i : i-16) + (j < 8 ? j : j-16);
                if ({carry, sum} !== raw_sum[4:0] || overflow !== (signed_sum < -8 || signed_sum > 7))
                    $fatal(1, "adder mismatch for %0d,%0d", i, j);
            end
        end
        @(negedge clk);
        if (count !== 0) $fatal(1, "synchronous reset");
        reset = 0;
        en = 1;
        for (cycles = 1; cycles <= 27; cycles = cycles+1) begin
            @(negedge clk);
            if (count !== cycles[1:0]) $fatal(1, "counter cycle %0d", cycles);
            if (fault !== 0 || stopped !== (cycles == 27)) $fatal(1, "stop/fault cycle %0d", cycles);
        end
        en = 0;
        @(negedge clk);
        if (count !== 3 || pc !== 80 || dmem[2] !== 4 || dmem[3] !== 12)
            $fatal(1, "architectural memory/PC mismatch or counter hold failure");

        exp_regs[0] = 0; exp_regs[1] = 6; exp_regs[2] = 32'hfffffffe;
        exp_regs[3] = 4; exp_regs[4] = 4; exp_regs[5] = 0; exp_regs[6] = 12;
        exp_regs[7] = 1; exp_regs[8] = 5; exp_regs[9] = 4; exp_regs[10] = 8;
        for (i = 0; i < 11; i = i+1) begin
            probe_reg = i[4:0]; #1;
            if (probe_value !== exp_regs[i]) $fatal(1, "r%0d mismatch", i);
        end

        @(negedge clk); reset = 1; dmem[0] = 32'h87654321; imem[0] = 32'hac010002; // misaligned store
        @(negedge clk); reset = 0;
        @(negedge clk);
        if (fault !== 1 || stopped !== 0 || pc !== 0 || dmem[0] !== 32'h87654321)
            $fatal(1, "bad store must fault without side effects");
        @(negedge clk); reset = 1; imem[0] = 32'hfc000000; // unsupported opcode
        @(negedge clk); reset = 0;
        @(negedge clk);
        if (fault !== 1 || stopped !== 0 || pc !== 0)
            $fatal(1, "unsupported opcode must fault");
        $display("adder (256 vectors), counter, MIPS state and rejects: ok");
        $finish;
    end
endmodule
