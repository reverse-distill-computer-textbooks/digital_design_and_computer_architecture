# 3. Sequential Logic Design

*2007 first edition · MIPS track · Independent notes*

## 3.1 History in circuits

Sequential state summarizes past observations. Represent it with an explicit register so updates are easy to specify and test at clock edges.

## 3.2 Latches and flip-flops

A D latch follows the input while enabled; an edge-triggered flop samples around an edge. A register combines flops. Enables preserve the old value when low, and resets establish a known starting state. Decide whether the reset is synchronous or asynchronous before writing sensitivity and tests.

## 3.3 Synchronous discipline

Put combinational paths between edge-triggered state elements and forbid uncontrolled loops. Paths crossing clock domains are outside single-clock assumptions; they need appropriate CDC treatment.

## 3.4 Finite state machines

List states, reset, inputs, next-state function and outputs before choosing binary or one-hot encoding. Moore outputs depend only on current state; Mealy outputs can react in the same cycle to inputs. A Mealy output can expose input glitches if used as an external control.

## 3.5 Sequential timing

Without skew, period must cover tCQ(max)+tPD(max)+tsetup, and tCQ(min)+tCD(min) must cover thold. Favorably shifted capture clock can improve setup while worsening hold. A synchronizer reduces metastability failure probability; it does not guarantee every event is captured or keep a multi-bit bus coherent.

## 3.6 Parallelism

Pipelining divides work into stages to increase completions per time, even if one item's elapsed latency rises. Replication processes different items simultaneously at more area cost. Calculate both latency and throughput.

## 3.7 Review

If the first clock edge captures reset and an enable advances the register on the next edge, tests must sample after the simulator applies nonblocking updates, not in a race at the edge.

## Worked examples

Use the [paired experiments](../examples/README.md#sequence) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
