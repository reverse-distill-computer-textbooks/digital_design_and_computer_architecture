# 4. Hardware Description Languages

*2007 first edition · MIPS track · Independent notes*

## 4.1 HDL models

A hardware module describes concurrent behavior through ports. Simulation executes a model; synthesis constructs logic from supported constructs. Timing directives useful in benches are not portable logic.

## 4.2 Combinational code

Use continuous assignments or always_comb with a value on every path. Use explicit widths and signed casts; concatenation and reduction operators have different meanings from arithmetic and Boolean tests.

## 4.3 Structural hierarchy

Instantiate modules with named ports and verify widths at each boundary. Small reusable blocks are helpful when their contract is simpler than their implementation.

## 4.4 Sequential code

Use always_ff and nonblocking assignments for clocked updates, checking reset polarity and enable behavior. Two sequential stages see each other's old registered values at a given edge.

## 4.5 Conditional logic

Defaults in always_comb prevent accidental latches. Make decoder cases explicit, use a defined illegal result, and avoid careless wildcard cases that hide unknown inputs.

## 4.6 FSMs in HDL

Separate registered state from next-state and output logic. Assert legal reset and transitions. A safe RTL default is not proof of fault recovery in synthesized and optimized hardware.

## 4.7 Parameters

Use width and depth parameters when dependencies are clear. Test width one as well as typical widths, and reject configurations that require zero-width declarations.

## 4.8 Testbenches

Drive deterministic stimuli, sample at stable times, and compare against an independent reference. A passing waveform inspected by eye is weaker than an assertion with useful context.

## 4.9 Review

Classify every assignment in a module as combinational or clocked, then show an input sequence that exercises reset, hold, and advance.

## Worked examples

Use the [paired experiments](../examples/README.md#sequence) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
