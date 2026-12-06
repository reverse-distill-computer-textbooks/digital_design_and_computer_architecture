# 5. Digital Building Blocks

*2007 first edition · MIPS track · Independent notes*

## 5.1 Component contracts

An adder, register file or memory should have an explicit width, latency, read/write behavior and boundary policy. Ambiguous component contracts are a source of integration failures.

## 5.2 Arithmetic circuits

Ripple carry is compact but delay grows with width; lookahead uses generate/propagate logic to expose carry in parallel. Subtract using A + NOT(B) + 1 when sharing an adder. Carry, signed overflow, and negative result are distinct.

## 5.3 Arithmetic representations

Fixed point trades predefined scaling for simple integer hardware. Floating point spans more exponents at the cost of normalization, rounding, exceptions and nonuniform precision. Two’s complement multiplication needs sign discipline when widening.

## 5.4 Sequential components

A counter advances state by arithmetic feedback; a shift register advances positions. A register file exposes parallel reads and bounded writes, with a specified answer on collision.

## 5.5 Memory organizations

Address decoding selects a row, bit lines carry values, and latency/refresh/port details depend on storage technology. SRAM is often useful for fast caches; DRAM favors density and requires refresh. An RTL array does not guarantee a particular inferred macro.

## 5.6 Logic arrays

A ROM can enumerate output words for all input combinations; programmable arrays factor terms into configurable logic; FPGAs use LUTs and routing. Routing and fanout can dominate over computed Boolean depth.

## 5.7 Review

Why does a 32-by-32 register file with two reads and one write differ from a one-port 1,024-bit memory? Capacity is equal, but required access parallelism and collision behavior differ.

## Worked examples

Use the [paired experiments](../examples/README.md#bits) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
