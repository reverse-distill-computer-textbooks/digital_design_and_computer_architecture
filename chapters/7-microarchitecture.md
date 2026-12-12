# 7. Microarchitecture

*2007 first edition · MIPS track · Independent notes*

## Learning goals

After working through this chapter you should be able to:

- Build the single-cycle MIPS datapath one instruction at a time (lw, sw, R-type, beq, then addi and j) and fill in the main decoder and ALU decoder truth tables from memory.
- Find the critical path of a single-cycle, multicycle or pipelined design from a table of component delays, and compare designs with execution time = instruction count × CPI × Tc.
- Design the multicycle controller as a finite state machine: list every state, its control outputs and its transitions, and compute an average CPI from an instruction mix.
- Draw a pipeline timing diagram, find every data and control hazard, and write out the forwarding, load-use stall, branch stall and flush equations.
- Explain how MIPS handles an exception (EPC, Cause, handler address 0x80000180) and what hardware the datapath needs for it.
- Describe deep pipelines, branch prediction (trace a 2-bit predictor), superscalar issue, out-of-order execution, register renaming, SIMD, multithreading and multiprocessors, and place the IA-32 generations on that map.

Notation: `x[31:28]` is a bit field, `{a, b}` is concatenation, `SignImm = sign-extend(Instr[15:0])`. Signals that belong to a pipeline stage carry the stage letter as a suffix (`RegWriteE`, `WriteRegM`). All delays are in picoseconds (ps).

## 7.1 From ISA to paths

A **microarchitecture** is a particular hardware organisation that implements an architecture (ISA). The ISA says *what* each instruction does to the visible state; the microarchitecture decides *how*, with which registers, multiplexers, memories and control logic. Many microarchitectures can implement the same ISA, which is why one binary runs on processors of very different speed and cost.

### Architectural state

The state a MIPS program can see, and therefore the state every implementation must keep exactly right, is:

- the **program counter** PC (32 bits),
- the **register file**: 32 registers of 32 bits, with `$0` hard-wired to 0,
- **memory** (byte-addressed, 32-bit addresses).

Everything else the hardware adds (instruction register, pipeline registers, ALUOut, predictors) is **non-architectural**: it may hold anything, provided the architectural state ends up as the ISA demands.

### The instruction subset

The chapter builds processors for a small but complete subset:

| Instruction | Format | Opcode (op) | funct | Effect (RTL) |
|---|---|---|---|---|
| `add rd, rs, rt` | R | 000000 | 100000 | rd ← rs + rt |
| `sub rd, rs, rt` | R | 000000 | 100010 | rd ← rs − rt |
| `and rd, rs, rt` | R | 000000 | 100100 | rd ← rs AND rt |
| `or rd, rs, rt` | R | 000000 | 100101 | rd ← rs OR rt |
| `slt rd, rs, rt` | R | 000000 | 101010 | rd ← (rs < rt, signed) ? 1 : 0 |
| `lw rt, imm(rs)` | I | 100011 | — | rt ← Mem[rs + SignImm] |
| `sw rt, imm(rs)` | I | 101011 | — | Mem[rs + SignImm] ← rt |
| `beq rs, rt, label` | I | 000100 | — | if rs = rt: PC ← PC + 4 + (SignImm << 2) |
| `addi rt, rs, imm` | I | 001000 | — | rt ← rs + SignImm |
| `j label` | J | 000010 | — | PC ← {(PC+4)[31:28], addr, 00} |

Every instruction that is not a jump or a taken branch also does PC ← PC + 4. Field positions: op = [31:26], rs = [25:21], rt = [20:16], rd = [15:11], shamt = [10:6], funct = [5:0], imm = [15:0], addr = [25:0]. (Exceptions such as overflow in `add` are ignored until section 7.7.)

### The design process

1. **Separate state from logic.** Draw the state elements (PC, register file, memories) first, then add the combinational logic between them that each instruction needs.
2. **Treat memories as simple blocks.** In this chapter a memory or register-file *read* behaves like combinational logic (address in, data out after a delay), while a *write* happens on the clock edge when the write enable is 1. The register file has two read ports (A1→RD1, A2→RD2) and one write port (A3, WD3, WE3).
3. **Split datapath and control.** The **datapath** moves and transforms 32-bit words; the **control unit** looks at the instruction (op, funct) and produces the select and enable signals.
4. **Add one instruction at a time**, reusing hardware where possible and adding a multiplexer when two instructions need different inputs at the same place.

The single-cycle design uses separate instruction and data memories (a Harvard-style arrangement) because it must fetch an instruction and access data in the same cycle; one memory port cannot do both. The multicycle design uses one unified memory because fetch and data access happen in different cycles.

### Three organisations

| Design | Idea | CPI | Clock period |
|---|---|---|---|
| Single-cycle | every instruction completes in one long cycle | 1 | slowest instruction (lw) |
| Multicycle | break each instruction into short steps, reuse units | 3–5 | slowest single step |
| Pipelined | five steps, one instruction starts every cycle | ≈ 1 plus stalls | slowest stage plus register overhead |

## 7.2 Performance analysis

The only fully fair measure of performance is the time to run a program you care about. That time factors into three terms (often called the "iron law"):

```text
Execution time = (# instructions) × (cycles / instruction) × (seconds / cycle)
               =        IC        ×          CPI           ×        Tc
```

Why it holds: the program executes IC instructions; summed over all of them the processor spends IC × CPI cycles (CPI is the *average* over the dynamic instruction mix); each cycle lasts Tc. The clock frequency is f = 1/Tc. The reciprocal of CPI is **IPC** (instructions per cycle), the natural measure for superscalar machines whose CPI drops below 1.

What changes each term:

- **IC**: the ISA and the compiler (a richer instruction may replace several simple ones).
- **CPI**: the microarchitecture (multicycle raises it, pipelining lowers it, hazards raise it again) and the program's instruction mix.
- **Tc**: the critical path of the microarchitecture plus the circuit technology.

A design change helps only if the *product* drops. Halving Tc while doubling CPI gains nothing. A benchmark suite (SPEC is the usual example) is used so that a design is not tuned to one unrepresentative program.

**Average CPI from a mix.** If a fraction pᵢ of the dynamic instructions are of class i and each takes CPIᵢ cycles, then CPI = ∑ pᵢ × CPIᵢ. Use the *dynamic* mix (instructions executed, so loop bodies count once per iteration), not the static program listing.

**Speedup** of design B over design A = time_A / time_B.

## 7.3 Single-cycle design

### Building the datapath instruction by instruction

**Step 1: fetch (needed by every instruction).** The PC register drives the address of the instruction memory; the 32-bit word that comes out is `Instr`. An adder computes `PCPlus4 = PC + 4`, which is written back into PC on the next clock edge (for now).

**Step 2: `lw rt, imm(rs)`.**

- Read the base register: `Instr[25:21]` (rs) goes to register-file address A1; RD1 comes out as `SrcA`.
- Sign-extend the offset: `SignImm = {16 copies of Instr[15], Instr[15:0]}`.
- Add: the ALU computes `ALUResult = SrcA + SignImm`, the byte address.
- Read data memory at that address: `ReadData`.
- Write the result into register rt: `Instr[20:16]` goes to A3, ReadData to WD3, and the control signal `RegWrite = 1` enables the write on the clock edge.

**Step 3: `sw rt, imm(rs)`.** The address is computed exactly as for lw. Additionally the register file reads rt (`Instr[20:16]` on A2) and RD2 goes to the data memory's write-data input WD. The control unit asserts `MemWrite = 1` and `RegWrite = 0`.

**Step 4: R-type (`add, sub, and, or, slt`).** Three differences from lw, each solved with a 2:1 multiplexer and a control bit:

- The ALU's second operand is RD2, not SignImm: mux selected by **ALUSrc** (0 = RD2, 1 = SignImm).
- The destination is rd (`Instr[15:11]`), not rt: mux selected by **RegDst** (0 = rt, 1 = rd) produces `WriteReg`.
- The value written is the ALU result, not memory data: mux selected by **MemtoReg** (0 = ALUResult, 1 = ReadData) produces `Result`.

The ALU operation comes from a 3-bit **ALUControl** signal.

**Step 5: `beq rs, rt, label`.**

- Read rs and rt; the ALU subtracts them (ALUSrc = 0). The ALU's **Zero** output is 1 when the result is 0, i.e. when rs = rt.
- Branch target: `PCBranch = PCPlus4 + (SignImm << 2)`. The shift by 2 turns a word offset into a byte offset; the offset is relative to PC + 4 (the address of the instruction after the branch).
- A mux selects the next PC: `PC' = PCSrc ? PCBranch : PCPlus4`, with `PCSrc = Branch AND Zero`.

The finished datapath for the five base instruction kinds therefore has four multiplexers (RegDst, ALUSrc, MemtoReg, PCSrc), two adders besides the ALU (PC + 4 and the branch target), a sign extender and a shift-left-by-2.

### The control unit

The control unit is purely combinational. It is split into a **main decoder** (looks at op) and an **ALU decoder** (looks at a 2-bit ALUOp from the main decoder, plus funct). This split keeps each truth table small.

ALU operations (the ALU from chapter 5):

| ALUControl | Function |
|---|---|
| 000 | A AND B |
| 001 | A OR B |
| 010 | A + B |
| 011 | (not used) |
| 100 | A AND NOT B |
| 101 | A OR NOT B |
| 110 | A − B |
| 111 | SLT (1 if A < B, signed) |

**Main decoder** (X = don't care: that signal cannot affect architectural state for this instruction):

| Instruction | op | RegWrite | RegDst | ALUSrc | Branch | MemWrite | MemtoReg | ALUOp | Jump |
|---|---|---|---|---|---|---|---|---|---|
| R-type | 000000 | 1 | 1 | 0 | 0 | 0 | 0 | 10 | 0 |
| lw | 100011 | 1 | 0 | 1 | 0 | 0 | 1 | 00 | 0 |
| sw | 101011 | 0 | X | 1 | 0 | 1 | X | 00 | 0 |
| beq | 000100 | 0 | X | 0 | 1 | 0 | X | 01 | 0 |
| addi | 001000 | 1 | 0 | 1 | 0 | 0 | 0 | 00 | 0 |
| j | 000010 | 0 | X | X | X | 0 | X | XX | 1 |

Reading the rows: sw and beq do not write a register, so RegDst and MemtoReg are irrelevant (X), but RegWrite and MemWrite are **never** X, because they change state. For j, Branch can be X only because the Jump mux overrides the branch mux.

**ALU decoder:**

| ALUOp | funct | ALUControl | Used by |
|---|---|---|---|
| 00 | X | 010 (add) | lw, sw, addi |
| 01 | X | 110 (subtract) | beq |
| 10 | 100000 (add) | 010 | add |
| 10 | 100010 (sub) | 110 | sub |
| 10 | 100100 (and) | 000 | and |
| 10 | 100101 (or) | 001 | or |
| 10 | 101010 (slt) | 111 | slt |

ALUOp 11 is unused, so a minimised decoder may treat it as don't care (for example decoding `ALUOp = X1` as subtract). If you later give 11 a meaning (see practice problem 2) you must re-derive the decoder.

### Adding `addi` and `j`

- **addi** needs nothing new in the datapath: it is "lw without the memory": read rs, add SignImm (ALUSrc = 1, ALUOp = 00), write the ALU result (MemtoReg = 0) to rt (RegDst = 0). Only a new row in the main decoder.
- **j** needs a new path. The jump target is `PCJump = {PCPlus4[31:28], Instr[25:0], 00}` (pseudo-direct addressing: the upper 4 bits come from PC + 4, the 26-bit field is a word address). A new mux after the branch mux selects `PC' = Jump ? PCJump : (PCSrc ? PCBranch : PCPlus4)`, and the main decoder gains the **Jump** output.

The recipe for any new instruction: (1) write its RTL; (2) trace which existing paths it uses; (3) add only the missing wires, muxes or functional units; (4) add a decoder row and set every *existing* control signal for it (and the new signal to its inactive value for every old instruction).

### Worked example 1: decoding and tracing two instructions

**(a)** `lw $t2, 8($s0)`. Registers: `$s0` = 16, `$t2` = 10.

```text
op     rs     rt     imm
100011 10000  01010  0000 0000 0000 1000
= 1000 1110 0000 1010 0000 0000 0000 1000 = 0x8E0A0008
```

Datapath: A1 = rs = 16 (reads `$s0`), SignImm = 0x00000008, ALUSrc = 1 so the ALU adds `$s0 + 8`, ALUControl = 010 (ALUOp 00). The data memory reads that address; MemtoReg = 1 so Result = ReadData; RegDst = 0 so WriteReg = rt = 10; RegWrite = 1 writes `$t2` at the clock edge. Branch = 0, Jump = 0, so PC' = PC + 4.

**(b)** `sub $s1, $t3, $t4`. `$t3` = 11, `$t4` = 12, `$s1` = 17.

```text
op     rs    rt    rd    shamt funct
000000 01011 01100 10001 00000 100010
= 0000 0001 0110 1100 1000 1000 0010 0010 = 0x016C8822
```

Main decoder (op = 0): RegWrite 1, RegDst 1, ALUSrc 0, Branch 0, MemWrite 0, MemtoReg 0, ALUOp 10, Jump 0. ALU decoder: ALUOp 10 with funct 100010 gives ALUControl 110. Result = `$t3 − $t4` written to rd = 17. The data memory still produces some ReadData (it reads whatever address the ALU produced), but MemtoReg = 0 discards it and MemWrite = 0 means nothing is stored. This "compute everything, select what you need" behaviour is typical of datapaths. (Both encodings were checked with a Python encoder.)

### Performance: the critical path

In a single-cycle processor every instruction takes one cycle, so CPI = 1 and Tc must cover the slowest instruction. That is **lw**, which uses every major block in series. The delays below are a made-up but realistic set used throughout this chapter:

| Element | Parameter | Delay (ps) |
|---|---|---|
| Register clock-to-Q | t_pcq | 40 |
| Register setup | t_setup | 30 |
| Multiplexer | t_mux | 30 |
| ALU | t_ALU | 180 |
| Memory read (instruction or data) | t_mem | 300 |
| Register-file read | t_RFread | 120 |
| Register-file setup | t_RFsetup | 30 |
| Sign extend | t_sext | 40 |
| Adder (PC + 4, branch target) | t_add | 60 |
| Equality comparator (used in 7.5) | t_eq | 50 |
| AND gate | t_AND | 20 |

The lw path: PC register → instruction memory → (register-file read, in parallel with sign-extend + ALUSrc mux) → ALU → data memory → MemtoReg mux → register-file setup.

```text
Tc = t_pcq + t_mem + max(t_RFread, t_sext + t_mux) + t_ALU + t_mem + t_mux + t_RFsetup
   = 40 + 300 + max(120, 70) + 180 + 300 + 30 + 30
   = 1000 ps   (f = 1 GHz)
```

Checks of the other paths: R-type = 40 + 300 + 120 + 30 + 180 + 30 + 30 = 730 ps; beq (through Zero, the AND and the PC mux to PC setup) = 40 + 300 + 120 + 30 + 180 + 20 + 30 + 30 = 750 ps; PC + 4 path ≈ 190 ps. So lw sets the period. Three weaknesses follow: (1) every instruction pays for the slowest one; (2) two memories and three adders are needed because nothing can be reused within one cycle; (3) a slow instruction (multiply, floating point) would slow everything.

## 7.4 Multicycle design

### Datapath

The multicycle processor splits each instruction into steps of roughly one major operation each (one memory access, *or* one register-file access, *or* one ALU operation), so Tc can be short and units can be **reused** across steps: one unified memory for instructions and data, and the main ALU also computes PC + 4 and the branch target. Values that must survive from one step to the next go into **non-architectural registers**:

| Register | Written | Holds |
|---|---|---|
| IR (instruction register) | when IRWrite = 1 | the fetched instruction, kept for the whole instruction |
| Data (memory data register) | every cycle | word read from memory |
| A, B | every cycle | RD1 and RD2 of the register file |
| ALUOut | every cycle | the previous cycle's ALUResult |

Multiplexers and control signals:

- Memory address `Adr = IorD ? ALUOut : PC` (instruction or data). Memory write data = B; write enable **MemWrite**.
- Register file: A1 = IR[25:21], A2 = IR[20:16], `A3 = RegDst ? IR[15:11] : IR[20:16]`, `WD3 = MemtoReg ? Data : ALUOut`, enable **RegWrite**.
- `SrcA = ALUSrcA ? A : PC`.
- `SrcB` is a 4:1 mux on **ALUSrcB**: 00 = B, 01 = constant 4, 10 = SignImm, 11 = SignImm << 2.
- Next PC: **PCSrc** selects 00 = ALUResult (straight from the ALU, used for PC + 4 during fetch), 01 = ALUOut (branch target computed in an earlier cycle), 10 = PCJump = {PC[31:28], IR[25:0], 00}.
- The PC has an enable: `PCEn = PCWrite OR (Branch AND Zero)`.
- ALUOp feeds the same ALU decoder as before.

### The FSM controller

The control unit is now a Moore FSM (outputs depend only on the state) plus the unchanged ALU decoder. Signals not listed in a state are 0 (enables) or don't care (selects).

| State | Name | Asserted outputs | What happens |
|---|---|---|---|
| S0 | Fetch | IorD=0, IRWrite, ALUSrcA=0, ALUSrcB=01, ALUOp=00, PCSrc=00, PCWrite | IR ← Mem[PC]; PC ← PC + 4 |
| S1 | Decode | ALUSrcA=0, ALUSrcB=11, ALUOp=00 | A, B ← registers; ALUOut ← PC + (SignImm << 2) (branch target, speculatively) |
| S2 | MemAdr | ALUSrcA=1, ALUSrcB=10, ALUOp=00 | ALUOut ← A + SignImm |
| S3 | MemRead | IorD=1 | Data ← Mem[ALUOut] |
| S4 | MemWriteback | RegDst=0, MemtoReg=1, RegWrite | rt ← Data |
| S5 | MemWrite | IorD=1, MemWrite | Mem[ALUOut] ← B |
| S6 | Execute | ALUSrcA=1, ALUSrcB=00, ALUOp=10 | ALUOut ← A op B |
| S7 | ALUWriteback | RegDst=1, MemtoReg=0, RegWrite | rd ← ALUOut |
| S8 | Branch | ALUSrcA=1, ALUSrcB=00, ALUOp=01, PCSrc=01, Branch | if A = B: PC ← ALUOut |
| S9 | ADDIExecute | ALUSrcA=1, ALUSrcB=10, ALUOp=00 | ALUOut ← A + SignImm |
| S10 | ADDIWriteback | RegDst=0, MemtoReg=0, RegWrite | rt ← ALUOut |
| S11 | Jump | PCSrc=10, PCWrite | PC ← PCJump |

Transitions:

```text
S0 → S1                       (always)
S1 → S2 if op = lw or sw
S1 → S6 if op = R-type
S1 → S8 if op = beq
S1 → S9 if op = addi
S1 → S11 if op = j
S2 → S3 if lw;  S2 → S5 if sw
S3 → S4 → S0
S5 → S0;  S6 → S7 → S0;  S8 → S0;  S9 → S10 → S0;  S11 → S0
```

Why the Decode state computes the branch target: in S1 the ALU would otherwise be idle, and the target only needs PC (already PC + 4) and the immediate in IR. Computing it "just in case" lets beq finish in S8 by comparing A and B (subtract, check Zero) while ALUOut already holds the target. For non-branches the value is simply ignored.

Why fetch uses PCSrc = 00 (ALUResult) rather than ALUOut: PC + 4 is computed in that same cycle, so it must go straight from the ALU into the PC register.

Cycle counts per instruction (count the states visited): **lw 5** (S0 S1 S2 S3 S4), **sw 4**, **R-type 4**, **addi 4**, **beq 3**, **j 3**.

### Adding instructions

- **addi**: no datapath change (SignImm is already an SrcB input); two new states S9 and S10. (S9 does the same as S2, but it needs a different successor, and in a Moore machine a different successor means a different state.)
- **j**: PCSrc grows to 2 bits so the PC mux has a third input, PCJump; one new state S11.

In general an instruction costs one decoder branch out of S1 plus one state per step. Practice problem 2 adds `ori` the same way to the single-cycle design.

### Performance

**Cycle time.** Each step contains at most one memory access or one ALU operation. Two paths compete:

```text
memory path: t_pcq + t_mux(IorD)   + t_mem                + t_setup = 40 + 30 + 300 + 30      = 400 ps
ALU path:    t_pcq + t_mux(ALUSrc) + t_ALU + t_mux(PCSrc) + t_setup = 40 + 30 + 180 + 30 + 30 = 310 ps
Tc = t_pcq + t_mux + max(t_ALU + t_mux, t_mem) + t_setup = 400 ps
```

(The register-file read step, 40 + 120 + 30 = 190 ps, is shorter.)

**Worked example 2: average CPI and execution time.** Suppose a benchmark's dynamic mix is 20 % lw, 10 % sw, 15 % beq, 5 % j and 50 % R-type/addi.

```text
CPI = 0.20×5 + 0.10×4 + 0.15×3 + 0.05×3 + 0.50×4
    = 1.00  + 0.40   + 0.45   + 0.15   + 2.00 = 4.00
time per instruction = 4.00 × 400 ps = 1600 ps
```

For 10⁹ instructions: single-cycle 10⁹ × 1 × 1000 ps = 1.0 s; multicycle 10⁹ × 4.00 × 400 ps = 1.6 s. The multicycle design is *slower* here even though its clock is 2.5× faster. Two reasons: the steps are not balanced (a 400 ps step wraps an ALU operation that needs only 310 ps), and every step pays the register overhead t_pcq + t_setup = 70 ps that the single-cycle design pays once per instruction. Its real advantages are hardware cost (one memory, one adder-capable ALU) and the ability to give different instructions different numbers of cycles.

## 7.5 Pipeline design

### Datapath with pipeline registers

Pipelining divides the single-cycle datapath into five stages and starts a new instruction every cycle:

| Stage | Work |
|---|---|
| F (Fetch) | read instruction memory at PC, compute PC + 4 |
| D (Decode) | read register file, sign-extend, generate control |
| E (Execute) | ALU operation (and, in the first design, the branch comparison) |
| M (Memory) | read or write data memory |
| W (Writeback) | write the result to the register file |

**Pipeline registers** sit between the stages (F/D, D/E, E/M, M/W) and are named after the stage they feed: everything an instruction will need later must travel with it through these registers. Two consequences that exams like to test:

- The **destination register number** must travel with the instruction. In the E stage the RegDst mux produces `WriteRegE`, which is then carried as `WriteRegM` and `WriteRegW`. If you wired A3 straight from the instruction currently in Decode, the result would be written to the wrong register.
- The **register file is written in the first half of the cycle and read in the second half** (written on the falling edge). Then an instruction in W and an instruction in D can use the same register in the same cycle without conflict, and one class of hazard disappears.

With separate instruction and data memories and this register-file trick there are no **structural hazards** in the basic pipeline.

### Pipelined control

The control unit is the same combinational main decoder and ALU decoder as in the single-cycle design, placed in the D stage. Its outputs are carried down the pipeline with the instruction and each stage consumes its own signals:

- E uses RegDst, ALUSrc, ALUControl;
- M uses MemWrite (and Branch in the first design);
- W uses RegWrite and MemtoReg.

So `RegWriteD → RegWriteE → RegWriteM → RegWriteW`, and so on. A **bubble** is simply a pipeline-register entry whose control bits are all 0 (no write anywhere), which behaves like a `nop`.

Ignoring hazards, N instructions take N + 4 cycles (4 cycles to fill the pipe); for large N the CPI tends to 1.

### Hazards

A **hazard** occurs when an instruction depends on the result of an earlier one that has not yet completed.

- **Data hazard (read after write, RAW)**: an instruction reads a register that an earlier, still-in-flight instruction will write.
- **Control hazard**: the next instruction to fetch is not known yet, because a branch or jump has not been decided.

Remedies, cheapest first: let the register-file timing absorb it (W→D, free); **forward** (bypass) the result from a later pipeline register to where it is needed; **stall** the dependent instruction; **flush** wrong-path instructions; or have the compiler reorder code or insert `nop`s.

#### Data hazards and forwarding

In `add $s0, $s2, $s3` followed by `and $t0, $s0, $s1`, the sum is computed in E in cycle 3 but written in W in cycle 5; `and` wants `$s0` in its own E stage in cycle 4. The value already exists in the E/M pipeline register (ALUOutM), so a mux at each ALU input can take it from there.

Each ALU source gets a 3:1 multiplexer controlled by the **hazard unit**:

- `ForwardAE` / `ForwardBE` = 00: use the value read from the register file in D (normal).
- = 10: forward `ALUOutM` (result of the instruction one ahead, now in M).
- = 01: forward `ResultW` (result of the instruction two ahead, now in W).

Forwarding conditions for SrcA (SrcB is identical with rtE in place of rsE):

```text
if      ((rsE != 0) AND (rsE == WriteRegM) AND RegWriteM) then ForwardAE = 10
else if ((rsE != 0) AND (rsE == WriteRegW) AND RegWriteW) then ForwardAE = 01
else                                                         ForwardAE = 00
```

Why each term is there:

- `rsE != 0`: `$0` always reads 0. An instruction "writing" `$0` must not have its result forwarded.
- `RegWriteM` / `RegWriteW`: a `sw` or `beq` also has some register number in its rt field, but it writes no register; without this term it would forward garbage.
- The M test comes first: if both M and W write the register, M holds the **more recent** value in program order, which is the one the program semantics require.
- Forwarding from W to E is needed even though W writes the register file, because the reading instruction already read the stale value when it was in D.

The forwarded "B" value also feeds the data memory's write data, so `sw` correctly stores a value produced by the previous instruction.

#### Load-use hazard: stalling

`lw` produces its value at the end of M. An instruction directly after it needs the value at the start of its E stage, which is the *same* clock edge: forwarding cannot go backwards in time. The dependent instruction must wait one cycle in D. The hazard unit detects this in D:

```text
lwstall = ((rsD == rtE) OR (rtD == rtE)) AND MemtoRegE
StallF  = StallD = FlushE = lwstall
```

`MemtoRegE` is 1 only for lw, and rtE is lw's destination. Stalling means: hold the PC (StallF disables its write enable) and the F/D register (StallD), so the same two instructions are fetched and decoded again next cycle; and clear the D/E register (FlushE) so that a bubble goes into E. One cycle later the lw is in W and ordinary W→E forwarding supplies the value. The equation is slightly conservative (it stalls even if the D instruction does not really read rt, e.g. an addi whose rt is its destination); that costs performance, never correctness.

#### Control hazards: early branch resolution and flushing

If beq were decided in M (as in a straightforward pipelining of the single-cycle datapath), the three instructions fetched after it would have to be flushed when it is taken: a 3-cycle penalty. The improved design moves the decision into **Decode**:

- an **equality comparator** compares the two register values directly (no subtraction needed): `EqualD = (RD1 == RD2)`;
- the branch-target adder moves to D: `PCBranchD = PCPlus4D + (SignImmD << 2)`;
- `PCSrcD = BranchD AND EqualD` selects the next PC.

Now a taken branch has fetched only **one** wrong instruction, the one in F. It is flushed by clearing the F/D register:

```text
FlushD = PCSrcD          (and likewise for a jump decided in D)
```

This is a "predict not taken" policy: the pipeline keeps fetching sequentially and pays 1 cycle only if the branch is taken. A jump decided in Decode similarly costs 1 cycle.

The price is new data hazards, because the comparator needs its operands in D, earlier than the ALU did:

- If the needed value is in the M stage as an ALU result, forward it to the comparator:

```text
ForwardAD = (rsD != 0) AND (rsD == WriteRegM) AND RegWriteM
ForwardBD = (rtD != 0) AND (rtD == WriteRegM) AND RegWriteM
```

  (A value in W needs no forwarding because the register file is written in the first half of the cycle.)
- If the value is still being computed in E, or is being loaded by a lw now in M, the branch must stall:

```text
branchstall = BranchD AND
              ( (RegWriteE AND (WriteRegE == rsD OR WriteRegE == rtD))
             OR (MemtoRegM AND (WriteRegM == rsD OR WriteRegM == rtD)) )
```

Final hazard-unit outputs:

```text
StallF = StallD = FlushE = lwstall OR branchstall
FlushD = PCSrcD  (only when not stalling; see the trap below)
```

Trap: while a branch is stalled, its comparator sees stale operands, so `PCSrcD` is meaningless that cycle. A correct design must ignore the branch decision during a stall (for example `FlushD = PCSrcD AND NOT StallD`; the PC is held by StallF anyway). The Python model used for this chapter gates the decision this way.

#### Worked example 3: pipeline timing diagram with every hazard

Initial values: `$s0` = 0x100, `$s1` = 5, `$s2` = 3, `$s3` = 12, Mem[0x100] = 10.

```asm
        lw   $t0, 0($s0)        # $t0 = 10
        add  $t1, $t0, $s1      # $t1 = 15   (needs $t0 right after the lw)
        sub  $t2, $t1, $s2      # $t2 = 12   (needs $t1 from add)
        beq  $t2, $s3, target   # 12 == 12, so taken (needs $t2 in Decode)
        or   $t3, $t1, $t2      # wrong path, must not execute
target: sw   $t2, 4($s0)        # Mem[0x104] = 12
```

The diagram below was produced by a cycle-accurate Python model of this pipeline (forwarding, both stall conditions, branch in D, flush), which was also checked against a plain instruction-set interpreter on 3000 random programs:

```text
instruction              1  2  3  4  5  6  7  8  9 10 11 12
lw   $t0, 0($s0)         F  D  E  M  W
add  $t1, $t0, $s1          F  D  D  E  M  W
sub  $t2, $t1, $s2             F  F  D  E  M  W
beq  $t2, $s3, target                F  D  D  E  M  W
or   $t3, $t1, $t2                      F  F                (flushed)
sw   $t2, 4($s0)                              F  D  E  M  W
```

Cycle by cycle:

1. **Cycle 3**: add is in D and lw in E with rtE = `$t0` = rsD, MemtoRegE = 1, so **lwstall**. PC and F/D hold (sub is fetched again in cycle 4, add decoded again), and a bubble enters E in cycle 4.
2. **Cycle 5**: add is in E, lw in W with WriteRegW = `$t0`, so **ForwardAE = 01** (ResultW = 10). add computes 15.
3. **Cycle 6**: sub is in E, add in M, so **ForwardAE = 10** (ALUOutM = 15). sub computes 12. In the same cycle beq is in D and sub is in E with WriteRegE = `$t2` = rsD and RegWriteE = 1, so **branchstall**. The `or` in F is held.
4. **Cycle 7**: beq is in D again; sub is now in M, so **ForwardAD = 1** gives 12 to the comparator; 12 = `$s3`, so PCSrcD = 1. At the clock edge the PC loads the target and **FlushD** clears the `or` that was just fetched.
5. **Cycle 8**: sw is fetched; it reads `$t2` in D in cycle 9, after sub has written it in cycle 8.

Count: 5 instructions complete; 5 + 4 (fill) + 1 (lw stall) + 1 (branch stall) + 1 (flush) = **12 cycles**. If `$s3` were 99 (branch not taken) the `or` would execute instead of being flushed and the total would still be 12 cycles, now for 6 instructions.

For a hazard sequence with no loads or branches, forwarding removes every stall:

```asm
add $t0, $s1, $s2     # E in cycle 3
sub $t1, $t0, $s3     # cycle 4: ForwardAE = 10 ($t0 from M)
and $t2, $t0, $t1     # cycle 5: ForwardAE = 01 ($t0 from W), ForwardBE = 10 ($t1 from M)
or  $t3, $t1, $t2     # cycle 6: ForwardAE = 01, ForwardBE = 10
add $t4, $t0, $t3     # cycle 7: $t0 read normally in D (written in cycle 5), ForwardBE = 10
```

Five instructions in 5 + 4 = 9 cycles (forwarding selections confirmed with the same model).

### Performance

**Cycle time.** Each stage is bounded by its own path; the slowest sets Tc. The register file is written in the first half and read in the second half, so the D-stage and W-stage paths must fit in *half* a cycle and count twice:

```text
F: t_pcq + t_mem + t_setup                                   = 40 + 300 + 30                      = 370
D: 2 × (t_RFread + t_mux + t_eq + t_AND + t_mux + t_setup)   = 2 × (120 + 30 + 50 + 20 + 30 + 30) = 560
E: t_pcq + t_mux + t_mux + t_ALU + t_setup                   = 40 + 30 + 30 + 180 + 30            = 310
M: t_pcq + t_mem + t_setup                                   = 40 + 300 + 30                      = 370
W: 2 × (t_pcq + t_mux + t_RFsetup)                           = 2 × (40 + 30 + 30)                 = 200
Tc = 560 ps
```

(D: register read, forwarding mux for the comparator, comparator, AND for PCSrcD, PC mux, PC setup. E: forwarding mux, ALUSrc mux, ALU.) The early-branch logic makes Decode the critical stage; without the half-cycle restriction the pipeline would run at 370 ps. Balancing stages is the central engineering problem of pipelining.

**CPI including stalls (worked).** Same mix as worked example 2. Assume 40 % of loads are immediately followed by a dependent instruction (1 stall), half of the branches are taken (1 flush), every jump costs 1 flush, and ignore branch stalls:

```text
CPI = 0.20 × (0.6×1 + 0.4×2)   lw    = 0.280
    + 0.10 × 1                 sw    = 0.100
    + 0.15 × (0.5×1 + 0.5×2)   beq   = 0.225
    + 0.05 × 2                 j     = 0.100
    + 0.50 × 1                 R     = 0.500
    = 1.205
time per instruction = 1.205 × 560 ps = 674.8 ps
```

**Comparison** (10⁹ instructions, all numbers recomputed in Python):

| Design | CPI | Tc (ps) | Time per instruction (ps) | Program time (s) | Speedup vs single-cycle |
|---|---|---|---|---|---|
| Single-cycle | 1 | 1000 | 1000 | 1.00 | 1.00 |
| Multicycle | 4.00 | 400 | 1600 | 1.60 | 0.63 |
| Pipelined | 1.205 | 560 | 674.8 | 0.675 | 1.48 |

The pipeline is far from the "ideal 5× speedup" because (1) the stages are unbalanced (560 ps against an average of 1000/5 = 200 ps of useful logic), (2) every stage pays t_pcq + t_setup, and (3) hazards push CPI above 1. Throughput improves; the **latency** of one instruction gets worse (5 × 560 = 2800 ps instead of 1000 ps).

## 7.6 Representation in HDL

An HDL version mirrors the block diagrams: a hierarchy of small, separately testable modules, with all state in clocked registers and everything else in combinational logic.

Structure of a single-cycle MIPS in SystemVerilog (or Verilog):

```text
top                 processor + instruction memory + data memory (testbench drives clk, reset)
├─ mips             processor core
│  ├─ controller
│  │   ├─ maindec   op → RegWrite, RegDst, ALUSrc, Branch, MemWrite, MemtoReg, ALUOp, Jump
│  │   └─ aludec    ALUOp, funct → ALUControl
│  └─ datapath
│      ├─ PC register with reset, PC+4 adder, shift-left-2, branch adder, PCSrc and Jump muxes
│      ├─ regfile   2 read ports (combinational), 1 write port (clocked), $0 reads as 0
│      └─ sign extender, ALUSrc mux, alu, RegDst mux, MemtoReg mux
├─ imem             ROM initialised from a hex file ($readmemh)
└─ dmem             RAM: combinational read, write on the clock edge when we = 1
```

The multicycle version adds enabled flip-flops (IR, PC with PCEn), always-loaded registers (A, B, Data, ALUOut), a 4:1 mux and an FSM controller written as a state register plus next-state and output `case` statements. The pipelined version adds the four pipeline registers (with enable for stall and synchronous clear for flush), the forwarding muxes and a combinational hazard unit.

Two original fragments show the idioms. A main decoder that gives every signal a safe default, so an unknown opcode changes no state:

```systemverilog
module maindec(input  logic [5:0] op,
               output logic regwrite, regdst, alusrc, branch,
               output logic memwrite, memtoreg, jump,
               output logic [1:0] aluop);
  always_comb begin
    // defaults: no register write, no memory write, no PC redirect
    regwrite = 0; regdst = 0; alusrc = 0; branch = 0;
    memwrite = 0; memtoreg = 0; jump = 0; aluop = 2'b00;
    case (op)
      6'b000000: begin regwrite = 1; regdst = 1; aluop = 2'b10; end // R-type
      6'b100011: begin regwrite = 1; alusrc = 1; memtoreg = 1;  end // lw
      6'b101011: begin alusrc = 1; memwrite = 1;                end // sw
      6'b000100: begin branch = 1; aluop = 2'b01;               end // beq
      6'b001000: begin regwrite = 1; alusrc = 1;                end // addi
      6'b000010: begin jump = 1;                                end // j
      default:   ;                                                  // keep defaults
    endcase
  end
endmodule
```

And the forwarding part of a hazard unit, a direct transcription of the conditions in 7.5:

```systemverilog
  always_comb begin
    forwardAE = 2'b00;
    if      (rsE != 0 && rsE == writeregM && regwriteM) forwardAE = 2'b10;
    else if (rsE != 0 && rsE == writeregW && regwriteW) forwardAE = 2'b01;
    forwardBE = 2'b00;
    if      (rtE != 0 && rtE == writeregM && regwriteM) forwardBE = 2'b10;
    else if (rtE != 0 && rtE == writeregW && regwriteW) forwardBE = 2'b01;
  end
```

Guidelines: keep architectural update points obvious (one `always_ff` per register), make decoder defaults deterministic, and use nonblocking assignment in clocked blocks. A **testbench** loads a small program, runs until a known store happens, and checks the stored value; better still, compare the retired architectural state against an independent ISA model rather than against signal names from another implementation. The repository's [SystemVerilog lab](../examples/sv/design.sv) follows this style for a single-cycle teaching subset. (No HDL simulator was used for these notes; the hazard-unit logic above was checked by modelling the same equations in Python.)

## 7.7 Exceptions

An **exception** is an unscheduled transfer of control to the operating system's **exception handler**. Causes are internal (undefined instruction, arithmetic overflow in `add`/`sub`/`addi`, `syscall`, `break`, memory faults) or external (**interrupts** from I/O devices). Hardware must record *what* happened and *where*, then jump to the handler.

### MIPS mechanism

MIPS keeps the exception state in **coprocessor 0** (system control) registers:

- **EPC** (exception program counter, CP0 register 14): address of the instruction that caused the exception (or that was about to execute when an interrupt arrived).
- **Cause** (CP0 register 13): a code identifying the reason. Values used in textbook-style designs:

| Exception | Cause value |
|---|---|
| hardware interrupt | 0x00000000 |
| system call | 0x00000020 |
| breakpoint | 0x00000024 |
| undefined instruction | 0x00000028 |
| arithmetic overflow | 0x00000030 |

(These are the MIPS ExcCode values 0, 8, 9, 10 and 12 placed in Cause bits [6:2].)

Hardware sequence on an exception:

1. EPC ← address of the faulting instruction;
2. Cause ← code;
3. PC ← **0x80000180**, the general exception handler address (in kernel memory); the processor enters kernel mode.

Handler flow (software):

1. Use only `$k0`/`$k1` (reserved for the kernel) until other registers are saved on a kernel stack.
2. `mfc0 $k0, $13` (read Cause) and dispatch on the code.
3. Handle it: service the device, perform the system call, emulate the instruction, or kill the process.
4. Return. For `syscall`/`break` the return address is EPC + 4 (do not re-execute it); for a fault that was fixed, EPC itself. MIPS32 returns with `eret`, which restores the PC from EPC and leaves kernel mode in one step; simple textbook-style designs without `eret` read EPC with `mfc0` and `jr` to it.

`mfc0 rt, rd` (op 010000, rs field 00000) copies CP0 register rd into general register rt.

### Changes to the multicycle datapath (worked design)

- Add **EPC** and **Cause** registers with enables EPCWrite and CauseWrite.
- Add a Cause mux driven by **IntCause** selecting the constant 0x28 (undefined) or 0x30 (overflow).
- Widen the PC mux with a fourth input, the constant **0x80000180** (PCSrc = 11).
- For `mfc0`, extend the register-file write-data mux (MemtoReg becomes 2 bits) so EPC or Cause can be written into rt, selected by the rd field.
- New FSM states:
  - **Undefined**: entered from Decode when op matches no known instruction. Outputs: IntCause = 0 (0x28), CauseWrite, EPCWrite, PCSrc = 11, PCWrite.
  - **Overflow**: entered after Execute (instead of ALUWriteback) when the ALU's Overflow output is 1, so the destination register is **not** written. Outputs as above with IntCause = 1 (0x30).
  - **MFC0**: one state that writes the selected CP0 register into rt.
- EPC must receive the address of the faulting instruction, but the PC already holds PC + 4 after Fetch. A design must therefore either compute PC − 4 with the ALU in the exception state or keep a copy of the fetch address. This detail is a common exam question ("why is EPC not simply PC?").

### Exceptions in a pipeline

Several instructions are in flight, so the exception must be **precise**: all instructions before the faulting one complete, and the faulting one and everything after it have no visible effect. The pipeline records the cause in the stage where it is detected (undefined op in D, overflow in E), flushes that instruction and all younger ones, lets older ones finish, writes EPC with the faulting instruction's own PC (carried down the pipeline for this purpose) and redirects fetch to 0x80000180.

Note on the repository lab: its fault flag only halts the teaching core; it is not a faithful MIPS exception mechanism.

## 7.8 Advanced approaches

### Deep pipelines

More stages means less logic per stage and a faster clock, but each stage adds sequencing overhead (t_pcq + t_setup) and hazards cost more cycles because branches resolve further from fetch. A toy model with 1000 ps of total logic, 70 ps overhead per stage, 5 % of instructions mispredicted, and a misprediction penalty of N/2 cycles in an N-stage pipeline:

```text
Tc(N)  = 1000/N + 70
CPI(N) = 1 + 0.05 × N/2
time/instr = (1000/N + 70)(1 + 0.025 N) = 1000/N + 95 + 1.75 N
d/dN = −1000/N² + 1.75 = 0  ⇒  N = √(1000/1.75) ≈ 23.9
```

| N | Tc (ps) | CPI | ps per instruction |
|---|---|---|---|
| 5 | 270 | 1.125 | 303.8 |
| 10 | 170 | 1.25 | 212.5 |
| 20 | 120 | 1.5 | 180.0 |
| 30 | 103.3 | 1.75 | 180.8 |

The curve is flat near the optimum while power (more registers, higher frequency) rises steeply, which is why commercial designs retreated from 20–30 stages to roughly 10–15 (see 7.9).

### Branch prediction

With a branch penalty of several cycles in a deep or wide pipeline, guessing the outcome early matters.

- **Static prediction**: e.g. predict backward branches taken (loops) and forward branches not taken.
- **Dynamic prediction**: a **branch history table** indexed by low PC bits stores per-branch state; a **branch target buffer** stores the target so fetch can redirect in the same cycle.
- **1-bit predictor**: predict what the branch did last time. It mispredicts twice per loop execution (at the exit and at the next entry).
- **2-bit saturating counter**: states strongly not taken (SNT), weakly not taken (WNT), weakly taken (WT), strongly taken (ST). Predict taken in WT and ST. A taken outcome moves one step toward ST, a not-taken outcome one step toward SNT. One surprise does not flip a strongly held prediction.

**Worked example 4: predictor trace.** An inner loop runs 4 iterations, so its backward branch goes T, T, T, N; the outer loop runs it three times (12 executions). Traced in Python:

```text
#   outcome | 1-bit: pred | 2-bit: state → pred
1     T     |   N  miss   |  WNT → N  miss
2     T     |   T         |  WT  → T
3     T     |   T         |  ST  → T
4     N     |   T  miss   |  ST  → T  miss
5     T     |   N  miss   |  WT  → T
6     T     |   T         |  ST  → T
7     T     |   T         |  ST  → T
8     N     |   T  miss   |  ST  → T  miss
9     T     |   N  miss   |  WT  → T
10    T     |   T         |  ST  → T
11    T     |   T         |  ST  → T
12    N     |   T  miss   |  ST  → T  miss
correct: 1-bit 6/12 (50 %), 2-bit 8/12 (67 %)
```

(The 1-bit predictor starts at "not taken", the 2-bit counter at WNT.) After warm-up the 2-bit counter misses only the loop exit, once per loop, while the 1-bit predictor also misses the re-entry.

### Superscalar processors

A **superscalar** processor issues more than one instruction per cycle by duplicating the datapath (several ALUs, a register file with more ports, wider fetch). Ideal CPI for a 2-wide machine is 0.5 (IPC 2), but dependences limit how many instructions are actually ready together. The hardware must check dependences among the instructions issued in the same cycle as well as against those in flight, and the forwarding network grows roughly with the square of the width.

### Out-of-order execution

An **in-order** machine stalls at the first instruction that is not ready, even if later independent instructions could run. An **out-of-order** (OoO) machine looks ahead through a window of instructions and issues any whose operands are ready, while keeping the program's results correct. Three kinds of dependence between instruction i (earlier) and j (later) must be respected:

- **RAW** (true dependence): j reads what i writes, so j must wait for the value.
- **WAR** (antidependence): j writes a register that i reads, so j must not overwrite it before i has read it.
- **WAW** (output dependence): both write the same register, so the final value must be j's.

A **scoreboard** tracks, for each register, which in-flight instruction will write it and when, and lets an instruction issue only when no hazard remains.

**Worked example 5: in-order vs OoO vs renaming.** Model: two instructions may issue per cycle; operands are read at issue; a lw result can be used 2 cycles after the lw issues, other results 1 cycle later; a WAR writer may issue in the same cycle as the earlier reader (it writes later), but not before it.

```asm
1  lw   $t0, 0($s0)
2  add  $t1, $t0, $s1     # RAW on $t0 (from 1)
3  sub  $s1, $t1, $s2     # RAW on $t1 (from 2); WAR on $s1 (2 reads it)
4  and  $t2, $s3, $s4     # independent
5  or   $s2, $t2, $s5     # RAW on $t2 (from 4); WAR on $s2 (3 reads it)
6  sw   $s2, 4($s0)       # RAW on $s2 (from 5)
```

Issue cycles from a Python scheduler of this model:

| Instruction | In-order 2-wide | Out-of-order 2-wide | OoO + renaming |
|---|---|---|---|
| 1 lw | 1 | 1 | 1 |
| 2 add | 3 | 3 | 3 |
| 3 sub | 4 | 4 | 4 |
| 4 and | 4 | 1 | 1 |
| 5 or | 5 | 4 | 2 |
| 6 sw | 6 | 5 | 3 |
| **cycles** | **6** | **5** | **4** |

In-order: nothing can issue in cycle 2 because add waits for the lw, and nothing behind it may pass. OoO: `and` moves up to cycle 1, but `or` is still held until cycle 4 by the WAR on `$s2` (sub must read the old `$s2` first), and sw follows it.

### Register renaming

WAR and WAW are **name** dependences: they exist only because two values share one architectural register name. **Register renaming** gives each new result its own **physical register** from a larger pool, using a rename table that maps each architectural register to the physical register holding its latest value. Renaming example 5 (p0, p1, … are physical registers):

```text
1  lw   p0, 0($s0)
2  add  p1, p0, $s1
3  sub  p2, p1, $s2
4  and  p3, $s3, $s4
5  or   p4, p3, $s5       # no longer conflicts with sub's read of the old $s2
6  sw   p4, 4($s0)
```

Only RAW dependences remain, and the schedule shrinks to 4 cycles (right-hand column above). A physical register is freed once a later write to the same architectural register commits. To keep exceptions precise, results **commit** (become architectural) in program order from a reorder buffer, even though they execute out of order.

### SIMD

**Single instruction, multiple data**: one instruction operates on several narrow elements packed into one wide register. Example with four 8-bit lanes in a 32-bit word:

```text
           lanes:  7F | 01 | FF | 10        (0x7F01FF10)
                 + 01 | 02 | 03 | 04        (0x01020304)
packed 8-bit add:  80 | 03 | 02 | 14  = 0x80030214   (carries do not cross lanes; FF+03 wraps to 02)
ordinary 32-bit add                  = 0x80040214   (the carry from FF+03 leaks into the next lane)
```

The ALU only needs its carry chain cut at lane boundaries. Media extensions such as MMX and SSE on IA-32 (and saturating variants that clamp instead of wrapping) use this idea; it suits graphics, audio and signal processing.

### Multithreading

A **thread** is an independent instruction stream with its own PC and registers. A multithreaded processor keeps several copies of the architectural state (PC, register file) but shares the pipeline and functional units:

- **coarse-grained**: switch threads on a long stall such as a cache miss;
- **fine-grained**: switch every cycle;
- **simultaneous multithreading (SMT)**: in a superscalar OoO core, issue instructions from several threads in the same cycle to fill idle issue slots (Intel calls this Hyper-Threading).

Multithreading improves **throughput** with little extra hardware; it does not make any single thread faster (it may make it slightly slower).

### Multiprocessors

A **multiprocessor** has several complete processors (cores). **Symmetric (homogeneous)** multiprocessors share memory and can run any thread on any core; **heterogeneous** ones mix core types for different jobs; **clusters** connect separate computers by a network, each with its own memory. Shared-memory systems need **cache coherence** so every core sees a consistent value for each address (chapter 8 covers caches). Gains depend on parallel software. Amdahl's law (companion material) bounds the speedup when a fraction s of the work is serial:

```text
speedup(n cores) = 1 / (s + (1 − s)/n)
s = 0.1, n = 8:  1 / (0.1 + 0.1125) = 4.71        n → ∞: at most 1/s = 10
```

## 7.9 IA-32 implementations

IA-32 is a complex, variable-length instruction set, yet its implementations followed the same path as this chapter: multicycle, then pipelined, then superscalar, out-of-order, deeply pipelined, multithreaded and multicore. From the Pentium Pro onward, the front end **decodes x86 instructions into simple RISC-like micro-operations (µops)** that the out-of-order core schedules; the ISA semantics stay fixed while the internal representation changes between generations. Approximate milestones (transistor counts and clock rates vary by model and source):

| Processor | Year | Transistors | Notable microarchitecture |
|---|---|---|---|
| 80386 | 1985 | ~275 k | first 32-bit IA-32; multicycle, no on-chip cache |
| 80486 | 1989 | ~1.2 M | 5-stage pipeline, 8 KB on-chip cache, on-chip FPU (DX) |
| Pentium | 1993 | ~3.1 M | 2-way superscalar (two integer pipes), separate 8 KB I and D caches, branch prediction |
| Pentium Pro | 1995 | ~5.5 M | out-of-order (P6) core, µops, register renaming, about 3 µops per cycle |
| Pentium II / III | 1997 / 1999 | ~7.5 M / ~9.5 M | P6 core plus MMX, then SSE (SIMD) |
| Pentium 4 | 2000 | ~42 M | NetBurst: ~20-stage pipeline (later ~31), trace cache of decoded µops, very high clock; Hyper-Threading added in 2002 |
| Pentium M | 2003 | ~77 M | return to a shorter, power-efficient P6-style pipeline for laptops |
| Core Duo / Core 2 Duo | 2006 | ~150 M / ~290 M | multicore; Core 2 is a 4-wide OoO design with a ~14-stage pipeline |

Lessons: deep pipelines bought clock rate at the cost of power and misprediction penalty, so the industry turned to wider OoO cores and to **multiple cores** once power, not transistor count, became the limit.

## 7.10 Review

Why can pipelining increase throughput even though a dependent instruction may still wait? Independent instructions occupy otherwise idle stages; dependence chains limit available overlap. Forwarding shortens the wait for most dependences to zero cycles; only load-use and branch-operand cases still cost a stall, and a taken branch costs a flush.

Quick self-test (answers are in the sections above): Which instruction sets the single-cycle period, and why? Which states does `sw` visit in the multicycle FSM? Why does ForwardAE check the M stage before the W stage? Why does early branch resolution create a new stall condition? What do EPC and Cause hold?

## Common mistakes / exam traps

- **Branch target arithmetic**: the offset is relative to PC + 4, not PC, and is shifted left by 2. A branch with imm = −3 at address 0x1010 goes to 0x1014 − 12 = 0x1008.
- **Jump target**: upper 4 bits from PC + 4, then the 26-bit field, then 00; it is not a signed offset.
- **Don't-cares on enables**: RegWrite and MemWrite are never X; only selects whose outputs are unused may be X.
- **ALUOp vs ALUControl**: ALUOp (2 bits, main decoder) is not ALUControl (3 bits, ALU decoder).
- **Wrong single-cycle path**: include both memories, the register-file setup (not the read) at the end, and the MemtoReg mux. Do not put the sign extender in series with the register read; take the max.
- **Multicycle cycle counts**: beq and j take 3, sw, R-type and addi 4, lw 5. Fetch and Decode are shared by all instructions.
- **Multicycle CPI** must use the dynamic mix; loop bodies count once per iteration.
- **Pipeline**: the destination register number must be pipelined to W; the register file writes in the first half of the cycle; a bubble has all control bits 0.
- **Forwarding**: check M before W; include `rs != 0` and RegWrite; forwarding goes into E (ALU inputs), and with early branch resolution also into D (comparator), from M only.
- **lw stall** is exactly one cycle with forwarding; without forwarding a RAW dependence on the previous instruction costs two stalls (three if the register file could not write and read in the same cycle).
- **Stall vs flush**: stall = hold F and D and clear E; flush = clear the stage holding a wrong-path instruction. During a stall the branch decision must be ignored.
- **Throughput vs latency**: pipelining improves throughput but makes the latency of one instruction longer.
- **EPC** holds the address of the faulting instruction, not PC + 4; syscall handlers add 4 before returning.
- **Renaming** removes WAR and WAW, never RAW.
- **Multithreading** raises throughput, not single-thread speed; SMT is not the same as multiple cores.

## Summary / cheat sheet

```text
Execution time = IC × CPI × Tc            CPI = Σ pᵢ·CPIᵢ  (dynamic mix)

Single-cycle:  CPI = 1
  Tc = t_pcq + t_mem + max(t_RFread, t_sext+t_mux) + t_ALU + t_mem + t_mux + t_RFsetup
Multicycle:    lw 5, sw 4, R 4, addi 4, beq 3, j 3
  Tc = t_pcq + t_mux + max(t_ALU + t_mux, t_mem) + t_setup
Pipelined:     Tc = slowest stage; D and W count twice (half-cycle register file)
  D = 2(t_RFread + t_mux + t_eq + t_AND + t_mux + t_setup)
  E = t_pcq + 2 t_mux + t_ALU + t_setup ;  F = M = t_pcq + t_mem + t_setup

Main decoder        RegWrite RegDst ALUSrc Branch MemWrite MemtoReg ALUOp Jump
R-type   000000        1       1      0      0       0        0      10    0
lw       100011        1       0      1      0       0        1      00    0
sw       101011        0       X      1      0       1        X      00    0
beq      000100        0       X      0      1       0        X      01    0
addi     001000        1       0      1      0       0        0      00    0
j        000010        0       X      X      X       0        X      XX    1
ALU decoder: 00→010 add, 01→110 sub, 10→funct (add 010, sub 110, and 000, or 001, slt 111)

Multicycle FSM: S0 Fetch → S1 Decode → {S2 MemAdr → S3 MemRead → S4 MemWB | S5 MemWrite,
                S6 Execute → S7 ALUWB, S8 Branch, S9 AddiEx → S10 AddiWB, S11 Jump} → S0

Hazard unit (pipelined, branch in D)
ForwardAE = 10 if rsE≠0 ∧ rsE=WriteRegM ∧ RegWriteM; else 01 if rsE≠0 ∧ rsE=WriteRegW ∧ RegWriteW; else 00
ForwardAD = rsD≠0 ∧ rsD=WriteRegM ∧ RegWriteM      (same for B with rt)
lwstall     = (rsD=rtE ∨ rtD=rtE) ∧ MemtoRegE
branchstall = BranchD ∧ [RegWriteE ∧ (WriteRegE=rsD ∨ WriteRegE=rtD) ∨ MemtoRegM ∧ (WriteRegM=rsD ∨ WriteRegM=rtD)]
StallF = StallD = FlushE = lwstall ∨ branchstall ;  FlushD = PCSrcD (ignored while stalled)

Exceptions: EPC ← faulting PC, Cause ← code (0x28 undefined, 0x30 overflow, 0x20 syscall), PC ← 0x80000180
Advanced: 2-bit counter SNT↔WNT↔WT↔ST; RAW is true, WAR/WAW removed by renaming; SMT shares units
```

## Worked examples

Use the [paired experiments](../examples/README.md#mips) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

## Practice problems

**1. Decoding a store.** Encode `sw $t5, -8($sp)` in hex and give every main-decoder output and the ALUControl value. Which datapath results are computed but ignored?

**Solution.** `$t5` = 13, `$sp` = 29, imm = −8 = 0xFFF8. Fields: op 101011, rs 11101, rt 01101, imm 1111 1111 1111 1000, giving `1010 1111 1010 1101 1111 1111 1111 1000` = **0xAFADFFF8**. Controls: RegWrite 0, RegDst X, ALUSrc 1, Branch 0, MemWrite 1, MemtoReg X, ALUOp 00, Jump 0; ALUControl = 010 (add), so the address is `$sp − 8`. RD2 (`$t5`) goes to the data memory's WD. Ignored: the data memory's ReadData and the MemtoReg mux output (no register write), the branch target (Branch = 0) and the jump target (Jump = 0).

**2. Adding `ori` to the single-cycle processor.** `ori rt, rs, imm` (op 001101) computes rt ← rs OR ZeroExt(imm). What datapath and control changes are needed?

**Solution.** The immediate must be **zero**-extended, but the sign extender is still needed for lw, sw, addi and beq. Add a zero-extender and a 2:1 mux (or an extender with a mode input) controlled by a new main-decoder output, say `ExtOp` (0 = sign, 1 = zero). The ALU must OR, but ALUOp 00 means add and 01 subtract, and there is no funct field to consult; use the spare code **ALUOp = 11 → ALUControl 001 (OR)**. The ALU decoder must now decode ALUOp exactly (00 add, 01 sub, 10 funct, 11 or): a minimised version that read `X1` as subtract would now be wrong. New main-decoder row: RegWrite 1, RegDst 0, ALUSrc 1, Branch 0, MemWrite 0, MemtoReg 0, ALUOp 11, Jump 0, ExtOp 1; every existing row gets ExtOp = 0 (X for R-type and j, which do not use the immediate).

**3. Faster memory.** In the delay table of 7.3, replace t_mem = 300 ps by 200 ps. Find the new single-cycle and multicycle cycle times and say which path is now critical in each.

**Solution.** Single-cycle lw: 40 + 200 + 120 + 180 + 200 + 30 + 30 = **800 ps**; R-type is 730 ps and beq 750 ps, so lw is still critical. Multicycle: memory path 40 + 30 + 200 + 30 = 300 ps, ALU path 40 + 30 + 180 + 30 + 30 = 310 ps, so **Tc = 310 ps** and the ALU path is now critical. The multicycle clock improves by 22.5 % (400 → 310 ps), not the 25 % the memory path alone would suggest (400 → 300 ps), because the critical step switched to the ALU.

**4. Multicycle CPI for another mix.** A program executes 30 % lw, 10 % sw, 20 % beq and 40 % R-type. Find the multicycle CPI and the time for 5 × 10⁸ instructions with Tc = 400 ps. Compare with the single-cycle processor (Tc = 1000 ps).

**Solution.** CPI = 0.30×5 + 0.10×4 + 0.20×3 + 0.40×4 = 1.5 + 0.4 + 0.6 + 1.6 = **4.1**. Multicycle time = 5×10⁸ × 4.1 × 400 ps = **0.82 s**. Single-cycle = 5×10⁸ × 1 × 1000 ps = 0.50 s. The single-cycle design is 1.64× faster on this load-heavy program.

**5. A loop on all three processors.** Initially Mem[64], Mem[68], Mem[72], Mem[76] = 3, 5, 7, 9.

```asm
        addi $t0, $0, 0
        addi $t1, $0, 16
        addi $s0, $0, 0
loop:   beq  $t0, $t1, done
        lw   $t2, 64($t0)
        add  $s0, $s0, $t2
        addi $t0, $t0, 4
        j    loop
done:   sw   $s0, 128($0)
```

How many instructions execute? How many cycles and how much time does it take on the single-cycle (1000 ps), multicycle (400 ps) and pipelined (560 ps, hazard unit of 7.5, branch and jump resolved in D) processors?

**Solution.** The loop body (beq, lw, add, addi, j) runs 4 times; then beq exits and sw executes: 3 + 4×5 + 1 + 1 = **25 instructions**; Mem[128] = 3 + 5 + 7 + 9 = 24. Single-cycle: 25 cycles × 1000 ps = **25 ns**. Multicycle: dynamic mix 7 addi, 5 beq, 4 lw, 4 add, 4 j, 1 sw: 7×4 + 5×3 + 4×5 + 4×4 + 4×3 + 1×4 = 28 + 15 + 20 + 16 + 12 + 4 = **95 cycles** = 38 ns. Pipelined: 25 + 4 (fill) + 4 lw→add stalls (one per iteration) + 4 flushes after `j` + 1 flush when the exit beq is taken = **38 cycles** = 21.28 ns. No branch stall occurs: when beq is in D, the `addi $t0` it depends on is already in M and is forwarded to the comparator (on the first pass it is `addi $t1` that is in M). The cycle counts were confirmed with the Python models.

**6. Hazard detective.** Initially Mem[8] = 0. For the sequence below give the pipeline timing, every forwarding selection, stall and flush, and the total cycle count.

```asm
        addi $t0, $0, 8
        lw   $t1, 0($t0)
        sw   $t1, 4($t0)
        add  $t2, $t1, $t0
        beq  $t2, $t0, out
        addi $t3, $0, 1
out:    or   $t4, $t2, $t0
```

**Solution.**

```text
instruction           1  2  3  4  5  6  7  8  9 10 11 12 13
addi $t0, $0, 8       F  D  E  M  W
lw   $t1, 0($t0)         F  D  E  M  W
sw   $t1, 4($t0)            F  D  D  E  M  W
add  $t2, $t1, $t0             F  F  D  E  M  W
beq  $t2, $t0, out                   F  D  D  E  M  W
addi $t3, $0, 1                         F  F             (flushed)
or   $t4, $t2, $t0                            F  D  E  M  W
```

Cycle 4: lw in E needs `$t0` from addi in M, so ForwardAE = 10. Also in cycle 4: sw in D has rtD = `$t1` = rtE of the lw, so lwstall (the simple equation stalls even though the loaded value is only store data). Cycle 6: sw in E takes `$t1` from W: ForwardBE = 01 (the store-data path). add reads `$t1` and `$t0` from the register file in D in cycle 6 (lw writes in the first half). Cycle 7: beq in D while add in E writes `$t2`, so branchstall. Cycle 8: ForwardAD = 1 delivers `$t2` = 0 + 8 = 8 from M; 8 = `$t0`, so taken, and `addi $t3` is flushed. Total = 6 completed instructions + 4 + 1 + 1 + 1 = **13 cycles**. (A forwarding path from W into the M stage's write data would remove the sw stall.)

**7. Predictor on an alternating branch.** A branch alternates T, N, T, N, … (8 executions). How many does a 1-bit predictor starting at "taken" get right? A 2-bit counter starting at ST? Starting at WNT?

**Solution.** 1-bit: correct only on the first T, then it always predicts the previous outcome, which is always wrong: **1/8**. 2-bit from ST: T (ok, stays ST), N (miss, to WT), T (ok, to ST), N (miss, to WT), …: **4/8**. 2-bit from WNT: T (predict N, miss, to WT), N (predict T, miss, to WNT), … every prediction is wrong: **0/8**. Saturating counters help biased branches; a pattern-based (history) predictor is needed for alternating ones. (Traced in Python.)

**8. Renaming and WAW.** Using the issue model of worked example 5, schedule this code in-order 2-wide, OoO 2-wide, and OoO with renaming.

```asm
1  lw   $t0, 0($s0)
2  add  $t1, $t0, $s1
3  sub  $s1, $s2, $s3
4  and  $t2, $s4, $s5
5  or   $t1, $s6, $s7
6  sw   $t2, 4($s0)
```

**Solution.** Dependences: RAW 1→2 (`$t0`), RAW 4→6 (`$t2`), WAR 2→3 (`$s1`), WAW 2→5 (`$t1`). In-order: 1 at cycle 1; 2 waits for the lw until 3; 3 with it at 3; 4 and 5 at 4; 6 at 5: **5 cycles**. OoO: 1 and 4 at cycle 1; 6 at 2 (needs `$t2`, ready at 2); 2 and 3 at 3 (3 may issue alongside its WAR reader 2); 5 must write `$t1` after 2 does (2 writes at the end of cycle 3), so 5 issues at 4: **4 cycles**. Renamed (`lw p0`, `add p1,p0,$s1`, `sub p2`, `and p3`, `or p4`, `sw p3`): 1 and 3 at cycle 1; 4 and 5 at 2; 2 and 6 at 3: **3 cycles**. Renaming removed the WAR and WAW limits; the RAW chain lw→add remains. (All three schedules from the Python scheduler.)

**9. Overflow exception.** `add $t0, $t1, $t2` at address 0x00400010 overflows. Give EPC, Cause and the next PC, say whether `$t0` changes, and outline the handler's return if it decides to skip the instruction.

**Solution.** EPC = **0x00400010**, Cause = **0x00000030**, PC ← **0x80000180**. `$t0` is unchanged: in the multicycle FSM the Overflow state replaces ALUWriteback, and in a pipeline the instruction is flushed before W. To skip it, the handler reads EPC (`mfc0 $k0, $14`), adds 4 and returns to 0x00400014 (with `eret` after writing the updated EPC back on MIPS32, or `jr $k0` in a simple design).

**10. Deep pipeline optimum.** Total logic is 1200 ps, overhead is 60 ps per stage, and the hazard model gives CPI = 1 + 0.04 N. Find the best depth and the time per instruction there.

**Solution.** time(N) = (1200/N + 60)(1 + 0.04N) = 1200/N + 48 + 60 + 2.4N = 1200/N + 108 + 2.4N. Setting d/dN = −1200/N² + 2.4 = 0 gives N = √500 ≈ **22.4**. time(22.4) ≈ 53.7 + 108 + 53.7 ≈ **215 ps** per instruction; N = 22 and N = 23 both give about 215.4 ps, against (240 + 60) × 1.2 = 360 ps at N = 5.

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
