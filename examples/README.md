# First-edition digital design labs

Original teaching models aligned with the 2007 MIPS first edition, not the later ARM or RISC-V tracks. Python and Rust are reference models; only the SystemVerilog design modules (not the testbench) are synthesizable. No external packages are required.

From the repository root:

```sh
python3 examples/python/labs.py
rustc --edition=2021 examples/rust/labs.rs -o /tmp/dd-labs
/tmp/dd-labs
iverilog -g2012 -s tb -o /tmp/dd-tb examples/sv/design.sv examples/sv/tb.sv
vvp /tmp/dd-tb
```

The programs are assertion-based: a failure exits with an error. The models are intentionally small enough to inspect; they do not use or claim compatibility with a complete commercial MIPS ISA or binary ABI.

## Bits

In both models, try 4-bit 14+3 (unsigned carry, no signed overflow) and 7+1 (signed overflow, no carry). The SV bench compares all 256 input pairs against an integer reference. Extend it to width 5, then report the number of test cases and whether the flags can both be true.

## Sequence

Check reset priority, an enabled advance, hold when disabled, and wraparound. Compare the software's next-state function with the clocked SV assignment. Try moving a bench observation to the active clock edge; explain why it may observe old state.

## MIPS

`program.hex` is shared by all three implementations. Addresses are byte addresses and word-aligned; instruction and data paths are separate and assume single-cycle combinational reads. The 32-word data RAM is supplied by the SV bench. The instruction model supports ADDU, SUBU, AND, OR, signed SLT, ADDIU, LW, SW, BEQ, exact zero-word NOP, and 0xffffffff as a lab-only HALT sentinel. No delay slots, interrupts, byte operations, privilege levels, real exception handling, or I/O. Bad encodings and invalid addresses stop with an error/fault rather than retiring. Halt is counted as one final step without advancing PC.

The program first adds 6 + (−2), stores 4 at byte address 8 and loads it back, branches around an unwanted assignment, then accumulates 4 three times. A backward branch exercises sign extension; a branch exit tests both outcomes. Expect 27 instruction steps; on halt PC is 80, data words 2 and 3 are 4 and 12, and r0–r10 are [0, 6, 0xfffffffe, 4, 4, 0, 12, 1, 5, 4, 8]. Predict how changing the loop trip count alters both step count and the sum before changing the hex.

## Cache

Python and Rust trace a direct-mapped read cache. With four sets and 16-byte lines, 0 and 64 conflict, while 0 and 4 share a line. The trace [0,4,0,64,0] has three misses; [0,64,0,64] has four. Change to eight sets and reason about the new result. No write policy, timing, virtual translation or cache-coherence behavior is simulated.
