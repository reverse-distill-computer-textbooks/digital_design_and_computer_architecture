# Appendix A: Digital System Implementation

*2007 first edition · MIPS track · Independent notes*

## A.1 Implementation choices

Use packaged logic for small educational demonstrations, an FPGA for reconfigurable prototyping, or an ASIC when production scale and custom constraints justify fixed manufacturing.

## A.2 74xx logic

Parts in the 74xx family implement standard blocks, but suffixes change thresholds, drive and timing. Never select a part by Boolean function alone.

## A.3 Programmable hardware

An FPGA has configurable logic and routing, often with memory and arithmetic macros. Meet timing after placement and routing, not just RTL simulation.

## A.4 ASIC design

Library mapping, placement, routing, timing and verification turn RTL into a physically manufacturable design. Engineering effort and mask cost can dominate low-volume projects.

## A.5 Reading data sheets

Check absolute maximum separately from normal operating limits. A maximum from one plotted corner cannot replace guaranteed setup, hold, or voltage limits for the design's actual operating range.

## A.6 Logic family boundaries

Families can differ in supply, input thresholds, fanout and output drive. A buffer may need to be a level shifter; validating static compatibility is the first step.

## A.7 Packaging and assembly

Pads, pins, package inductance, heat paths and assembly constraints influence reliable behavior. The schematic's ground symbol does not eliminate return-path inductance.

## A.8 Transmission lines

When edge time is comparable to propagation along the board, line impedance and reflections matter. A low nominal clock frequency does not make a fast edge electrically slow.

## A.9 Economics

Compare fixed development cost plus marginal unit cost. A higher FPGA unit price can still win at low volume if custom manufacturing fixed cost would not be amortized.

## Worked examples

Use the [paired experiments](../examples/README.md#sequence) and predict the result before running the assertions.

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
