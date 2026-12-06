# 1. From Zero to One

*2007 first edition · MIPS track · Independent notes*

## 1.1 Plan of study

Move from voltage conventions to logic equations, then to clocks, datapaths and an instruction set. When debugging, locate the first interface whose guarantee was violated instead of assuming a CPU bug must start at the decoder.

## 1.2 Managing complexity

Abstraction hides details behind contracts; discipline rules out hard-to-analyze connections; hierarchy, modularity and regularity make large designs tractable. For example, verify one full-adder, use it repeatedly, and test the carry ordering of the result separately.

## 1.3 Digital abstraction

A range of voltages represents each discrete value. A noisy wire with a valid high at its input must still deliver a high recognized by the next stage. Digital models fail when that expectation is no longer justified.

## 1.4 Numbers and bit patterns

A nibble has four bits, so hexadecimal is a convenient notation for binary. Unsigned 8-bit 0xFE is 254; interpreted as two’s complement it is −2. The bit pattern is unchanged. Signed addition overflow means equal-sign operands produced the opposite sign; unsigned carry is a separate flag.

## 1.5 Logic gates

AND detects all-high, OR detects any-high, XOR detects odd parity, and NOT complements. NAND and NOR are functionally complete. Draw the truth table of a two-input function, then test the gate network on all four rows.

## 1.6 Voltage levels and noise

High noise margin is VOH(min) − VIH(min); low noise margin is VIL(max) − VOL(max). They describe static compatibility, not timing, simultaneous switching noise or metastability. Use actual voltage-domain limits before wiring two families.

## 1.7 CMOS switches

An nMOS conducts well toward ground and a pMOS toward the supply. CMOS NAND uses series nMOS in the pull-down and parallel pMOS in the pull-up. A complementary pass gate transfers both levels better than an nMOS alone. Capacitive load must charge and discharge even when the logic schematic looks ideal.

## 1.8 Power

A useful dynamic approximation is P = αCV²f when α counts charging transitions per cycle. Lower voltage provides quadratic savings but usually reduces available timing margin. Leakage contributes even when nodes do not switch.

## 1.9 Review

Why can E + 3 be both unsigned carry and no signed overflow in a four-bit adder? Read E as 14 and as −2. Wrapped result is 1; only the unsigned interpretation overflows.

## Worked examples

Use the [paired experiments](../examples/README.md#bits) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
