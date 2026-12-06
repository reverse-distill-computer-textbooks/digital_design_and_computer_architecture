# 6. Architecture

*2007 first edition · MIPS track · Independent notes*

## 6.1 ISA contract

Architecture specifies visible state and instruction effects; microarchitecture chooses machinery. Programs should not require one implementation's cycle-by-cycle internals.

## 6.2 Assembly

Think in operations over registers and explicit loads/stores. The MIPS zero register reads as zero and discards writes; conventional names are aliases for numbered registers.

## 6.3 Instruction encoding

R format uses opcode, register fields, shift amount and function; I format uses opcode, registers and 16-bit immediate; J format holds a target field. Decode by field boundaries before reasoning about operands.

## 6.4 Programming

A loop combines comparison/branch, arithmetic and a back edge. A call additionally needs a return address and a convention for saved registers and stack treatment; the ISA and calling convention are distinct contracts.

## 6.5 Addressing

Loads/stores in this model use register plus sign-extended byte displacement. Branches use PC+4 plus scaled signed displacement; register, immediate and jump addressing differ. A physical cache location is not what an instruction computes.

## 6.6 Build and loading pipeline

A compiler emits lower-level code; the assembler produces machine code and relocation information; linker resolves cross-object references; loader maps the result. Not every symbolic address is known at assembly time.

## 6.7 Additional architectural mechanisms

Single-cycle teaching subsets omit much of MIPS, including many arithmetic variants, privileged state, and historical delay-slot behavior. Confirm the specific ISA profile before writing machine-code tests.

## 6.8 IA-32 comparison

IA-32 includes variable-length encodings and different address forms, while the teaching MIPS format is fixed-width. Encoding complexity alone does not determine program speed.

## 6.9 Review

For BEQ at byte address 16 with immediate −3, compute target 20−12=8. The lab omits delay slots, so it transfers immediately after retiring the branch.

## Worked examples

Use the [paired experiments](../examples/README.md#mips) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
