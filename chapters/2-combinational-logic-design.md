# 2. Combinational Logic Design

*2007 first edition · MIPS track · Independent notes*

## 2.1 Combinational contracts

For every input vector the steady-state output is fixed, independent of history. A combinational feedback loop usually breaks the simple acyclic timing model.

## 2.2 Boolean equations

A minterm describes one asserted input row; OR all selected minterms for sum of products. A maxterm is false for one unasserted row; AND them for product of sums. Choose the form with manageable terms or one compatible with the target gate library.

## 2.3 Algebra

Absorption gives A + AB = A; De Morgan gives NOT(AB) = NOT(A) + NOT(B). Equivalence can be tested exhaustively for tiny functions, but the truth table grows as 2ⁿ and no longer scales.

## 2.4 Equations to gates

Factor common subexpressions only after checking timing and fanout. An equivalent circuit can make the worst path longer even as it reduces gate count.

## 2.5 Multilevel networks

Use factoring or inverse-polarity cells to reduce area or depth. Push inversion bubbles across AND/OR boundaries using De Morgan; do not delete inversions unless two actually cancel.

## 2.6 Unknown and high-impedance values

X means the simulation cannot establish one logical value, while Z models no active drive. A physical pin is analog; these symbols are not substitute voltage levels. Default assignments and reset tests help find genuine unknown-control bugs.

## 2.7 Karnaugh maps

Gray-code ordering makes adjacent cells differ in one input, including opposite edges. Group powers of two, use don’t-cares only where the specification truly permits either value, and compare groups for better cover.

## 2.8 Muxes and decoders

A mux selects one data input; a decoder makes a one-hot selection from an index. The same truth function can use either a mux tree or gates. Pick based on select/data arrival time, fanout and library primitives.

## 2.9 Timing and hazards

Propagation delay bounds when outputs settle; contamination delay bounds how soon they can change. Reconverging paths can briefly disagree, so steady-state truth tables cannot rule out glitches.

## 2.10 Review

For F = AB + NOT(A)C and B=C=1, identify why A toggling might cause a low glitch and why adding BC can cover the transition. Sample only inside the guaranteed timing window.

## Worked examples

Use the [paired experiments](../examples/README.md#bits) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
