# 7. Microarchitecture

*2007 first edition · MIPS track · Independent notes*

## 7.1 From ISA to paths

The implementation must translate each instruction into control and datapath actions. For a store, write one memory word and no register; for a branch, update PC only.

## 7.2 Performance analysis

Time ≈ instruction count × average CPI × clock period. A design can cut CPI but lengthen clock period, or compile into more instructions to lower total time.

## 7.3 Single-cycle design

Read instructions and operands, compute, and commit in one cycle. Cycle time covers the slowest instruction path; separate instruction/data access avoids a structural conflict in a load/store implementation.

## 7.4 Multicycle design

Reuse functional units over several cycles and preserve intermediate values in registers. Clock period can shrink, but CPI and controller complexity grow. Trace both operands and control state.

## 7.5 Pipeline design

Overlap fetch, decode, execute, memory and writeback across instructions. Forwarding prevents many dependency stalls; a load-use hazard can still need a bubble. A resolved branch can require flushing younger instructions to avoid wrong-path side effects.

## 7.6 Representation in HDL

Keep architectural update points obvious in the RTL and make decoder defaults deterministic. Compare retirement state against an independent ISA model, not signal names from another implementation.

## 7.7 Exceptions

A precise exception gives software a clean boundary between retired and younger instructions. This example's fault flag only halts the teaching core; it is not a faithful MIPS exception mechanism.

## 7.8 Advanced approaches

Superscalar issue, dynamic scheduling and speculation seek usable instruction-level parallelism. Extra metadata and recovery paths are required to preserve visible instruction ordering even when internal work is reordered.

## 7.9 IA-32 implementations

Many x86 implementations decode instructions into smaller internal operations. ISA semantics remain separate from that internal representation, which can vary across processor generations.

## 7.10 Review

Why can pipelining increase throughput even though a dependent instruction may still wait? Independent instructions occupy otherwise idle stages; dependence chains limit available overlap.

## Worked examples

Use the [paired experiments](../examples/README.md#mips) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
