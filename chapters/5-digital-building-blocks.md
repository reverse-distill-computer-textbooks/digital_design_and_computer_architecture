# 5. Digital Building Blocks

*2007 first edition · MIPS track · Independent notes*

## Learning goals

After working through this chapter you should be able to:

- Build half adders, full adders and N-bit carry propagate adders, and compute the worst-case delay of ripple-carry, carry-lookahead and prefix adders from gate delays.
- Use one adder for subtraction and comparison, read the carry, negative, zero and overflow flags correctly for signed and unsigned operands, and design the MIPS-style ALU from its function table.
- Explain how shifters, rotators, array multipliers and restoring dividers work, and trace each by hand.
- Represent numbers in fixed point and in IEEE 754 single precision, encode and decode by hand in both directions, handle the special values, and add two floating-point numbers step by step including normalization and rounding.
- Describe counters, shift registers and scan chains, and write them in SystemVerilog or Verilog.
- Size a memory array (depth, width, address bits), compare DRAM, SRAM, flip-flop and ROM storage, design a register file, and implement logic with ROMs, PLAs and FPGA lookup tables.

Notation in these notes: `~A` is NOT A, `AB` is A AND B, `+` between Boolean signals is OR, `⊕` is XOR. In arithmetic, `+` is addition. `Aᵢ` is bit i of A (bit 0 is least significant). `{X, Y}` is concatenation, as in Verilog.

## 5.1 Component contracts

Chapters 2 and 3 built gates, multiplexers, decoders, flip-flops and finite state machines. This chapter assembles them into the reusable blocks every processor is made of: adders, ALUs, shifters, multipliers, counters, shift registers, memories and programmable logic. Chapter 7 then wires exactly these blocks into the MIPS datapath.

A building block is only reusable if its interface is fully specified. Before you use or design one, pin down its contract:

| Contract item | Questions to answer | Example: 32-bit MIPS register file |
|---|---|---|
| Width | How many bits per operand, per word? | 32-bit data, 5-bit register numbers |
| Behaviour | What does each output equal, for every input? | RD1 = R[A1], RD2 = R[A2], R[0] always reads 0 |
| Timing | Combinational or clocked? Which edge? Latency? | Reads are combinational; the write happens on the rising clock edge when WE3 = 1 |
| Boundary cases | Overflow, carry-out, out-of-range address, simultaneous read and write of the same location | A read of the register being written returns the old value until the clock edge |
| Ports | How many independent accesses per cycle? | Two read ports, one write port |

Three principles from Chapter 1 explain why blocks are built the way they are: **hierarchy** (a 32-bit adder is built from 1-bit full adders), **modularity** (each block has a clean interface, so a ripple-carry adder can be swapped for a prefix adder without touching the rest of the design) and **regularity** (identical cells replicated in arrays, as in memories and multipliers, are easy to lay out and verify).

## 5.2 Arithmetic circuits

### Half and full adders

A **half adder** adds two bits A and B and produces a sum S and carry-out Cout:

```text
S    = A ⊕ B
Cout = A B
```

It has no carry-in, so on its own it only suits the least significant bit. A **full adder** adds three bits A, B and Cin:

```text
A B Cin | Cout S
0 0  0  |  0   0
0 0  1  |  0   1
0 1  0  |  0   1
0 1  1  |  1   0
1 0  0  |  0   1
1 0  1  |  1   0
1 1  0  |  1   0
1 1  1  |  1   1

S    = A ⊕ B ⊕ Cin            (1 when an odd number of inputs are 1)
Cout = AB + A·Cin + B·Cin     (majority: 1 when at least two inputs are 1)
     = AB + Cin(A ⊕ B)        (equivalent form used when building from half adders)
```

The two Cout forms are equal: in the rows where exactly two inputs or all three inputs are 1, both give 1; in every other row both give 0.

### Carry propagate adders and ripple carry

An N-bit **carry propagate adder (CPA)** adds two N-bit numbers A and B and a carry-in Cin, giving an N-bit sum S and a carry-out Cout. The name says that the carry into one bit depends on the carry out of the bit below. The three standard CPAs differ only in how fast they compute the carries.

The **ripple-carry adder** chains N full adders: the Cout of bit i is the Cin of bit i + 1. It is small and regular, but in the worst case (for example 0111…1 + 0000…1) a carry generated at bit 0 must travel through every stage, so

```text
t_ripple = N · t_FA
```

where t_FA is the delay from the carry input to the carry output of one full adder. Delay grows linearly with N, which is too slow for 32 or 64 bits at high clock rates.

**Worked trace.** 4-bit 1011 + 0110 with Cin = 0 (11 + 6):

```text
bit  Aᵢ Bᵢ Cᵢ | Sᵢ Cᵢ₊₁
 0    1  0  0 |  1   0
 1    1  1  0 |  0   1
 2    0  1  1 |  0   1
 3    1  0  1 |  0   1
S = 0001, Cout = 1   →  the 5-bit result 1 0001 = 17 = 11 + 6  ✓
```

### Carry-lookahead adders

The idea: decide quickly, for a whole block of bits, whether the block will produce a carry-out, without waiting for the carry to ripple through it.

For a single column i define

```text
Generate   Gᵢ = Aᵢ Bᵢ        column i produces a carry regardless of its carry-in
Propagate  Pᵢ = Aᵢ + Bᵢ      column i passes an incoming carry through
Carry out  Cᵢ = Gᵢ + Pᵢ Cᵢ₋₁
```

(Using OR for Pᵢ is fine for carries. Some texts use Pᵢ = Aᵢ ⊕ Bᵢ, which also works for the carry and can be reused for the sum. The two definitions differ only when Aᵢ = Bᵢ = 1, and then Gᵢ = 1 makes the carry 1 anyway.)

Extend the same idea to a block of columns i…j (i is the higher index). The block generates a carry if its top column generates, or the top column propagates and the rest of the block generates, and so on downward. It propagates only if every column propagates. For a 4-bit block:

```text
G₃:₀ = G₃ + P₃(G₂ + P₂(G₁ + P₁G₀))
P₃:₀ = P₃ P₂ P₁ P₀
C₃   = G₃:₀ + P₃:₀ C₋₁          (C₋₁ is the carry into the block)
```

A **carry-lookahead adder (CLA)** splits an N-bit adder into N/k blocks of k bits. Each block computes its G and P from its own A and B bits in parallel, without knowing its carry-in. Then the block carries ripple from block to block through a single AND-OR gate per block. Inside each block, the sum bits are produced by ordinary ripple-carry full adders once the block's carry-in is known.

**Delay formula.** Let t_pg be the delay of one gate that forms Gᵢ or Pᵢ, t_pg_block the delay to form a block's G and P, and t_AND_OR the delay of one AND-OR stage (two gate delays). Then

```text
t_CLA = t_pg + t_pg_block + (N/k − 1) · t_AND_OR + k · t_FA
```

Why each term is there:

1. t_pg: all the Gᵢ and Pᵢ are formed in parallel, one gate level.
2. t_pg_block: the block G is a chain of k − 1 AND-OR stages (look at the nested form above), so with two-input gates t_pg_block = 2(k − 1) gate delays. For k = 4 that is 6 gate delays. All blocks do this at the same time.
3. (N/k − 1) · t_AND_OR: the carry into the last block must pass through the carry-out logic Cout = G + P·Cin of each of the N/k − 1 blocks below it.
4. k · t_FA: the last block ripples its carry through its k full adders to produce its top sum bit.

For large N the middle term dominates, and it is k times shorter than the ripple-carry chain.

#### Worked example 5.1: block generate and propagate

Take one 4-bit block with A = 1101, B = 0110 and block carry-in C₋₁ = 1.

```text
column      3  2  1  0
Aᵢ          1  1  0  1
Bᵢ          0  1  1  0
Gᵢ = AᵢBᵢ   0  1  0  0
Pᵢ = Aᵢ+Bᵢ  1  1  1  1

G₃:₀ = G₃ + P₃(G₂ + P₂(G₁ + P₁G₀)) = 0 + 1·(1 + …) = 1
P₃:₀ = 1·1·1·1 = 1
C₃   = G₃:₀ + P₃:₀·C₋₁ = 1 + 1·1 = 1
```

Check by plain addition: 1101 + 0110 + 1 = 13 + 6 + 1 = 20 = 1 0100, so the carry-out is 1 ✓. G₃:₀ = 1 already decides the carry-out: the block would carry out even with C₋₁ = 0 (13 + 6 = 19 > 15). With A = 1010, B = 0101 instead, every Gᵢ = 0 and every Pᵢ = 1, so G₃:₀ = 0, P₃:₀ = 1 and the carry-out equals the carry-in: 10 + 5 + Cin = 15 + Cin.

#### Worked example 5.2: delay of three 32-bit adders

Assume every two-input gate has delay 40 ps and a full adder has t_FA = 150 ps. Compare N = 32 adders.

```text
Ripple carry:
  t_ripple = 32 × 150 ps = 4800 ps

Carry lookahead, k = 4 (8 blocks):
  t_pg        = 40 ps                  (one gate)
  t_pg_block  = 2(4 − 1) × 40 = 240 ps (three AND-OR stages)
  t_AND_OR    = 2 × 40 = 80 ps
  t_CLA = 40 + 240 + (32/4 − 1)·80 + 4·150
        = 40 + 240 + 560 + 600 = 1440 ps

Prefix (log₂32 = 5 levels, see below):
  t_PA  = t_pg + 5·t_pg_prefix + t_XOR = 40 + 5·80 + 40 = 480 ps
```

The CLA is about 3.3 times faster than ripple carry, and the prefix adder another 3 times faster, at the price of many more gates. For a 64-bit adder with the same gates the numbers become 9600 ps, 2080 ps and 560 ps: ripple doubles, the CLA grows only by the extra blocks, and the prefix adder adds just one level.

### Prefix adders

A **prefix adder** computes the carry into every column in about log₂N levels of logic. Treat the carry-in as column −1 with G₋₁ = Cin and P₋₁ = 0. The carry into column i is the generate signal of the whole span from column i − 1 down to column −1, written G(i−1:−1). Then

```text
Sᵢ = Aᵢ ⊕ Bᵢ ⊕ G(i−1:−1)
```

Spans are combined by a **black cell**. To merge the upper span i:k with the lower span k−1:j:

```text
G(i:j) = G(i:k) + P(i:k) · G(k−1:j)
P(i:j) = P(i:k) · P(k−1:j)
```

Each level doubles the width of the span each column has summarized: after level 1 spans are 2 columns wide, after level 2 they are 4 wide, and after log₂N levels every column knows its span down to −1. A column whose span already reaches −1 only needs its G from then on (a "gray cell" computes G alone, because P of any span containing column −1 is 0). Delay:

```text
t_PA = t_pg + log₂N · t_pg_prefix + t_XOR
```

where t_pg_prefix is one black cell (an AND-OR, two gate delays) and t_XOR is the final sum XOR.

**Worked trace (8 bits, Sklansky-style tree).** A = 1011 0101 (181), B = 0110 1110 (110), Cin = 0.

```text
column i      7 6 5 4 3 2 1 0 -1
Gᵢ = AᵢBᵢ     0 1 1 0 0 1 0 0  0  (G₋₁ = Cin)
Pᵢ = Aᵢ+Bᵢ    1 1 1 1 1 1 1 1  0

Level 1 (pairs):    G0:-1 = G0 + P0·G-1 = 0        G2:1 = G2 + P2·G1 = 1
                    G4:3  = 0 + 1·0 = 0  (P4:3 = 1) G6:5 = 1
Level 2 (fours):    G1:-1 = G1 + P1·G0:-1 = 0      G2:-1 = G2:1 + P2:1·G0:-1 = 1
                    G5:3  = G5 + P5·G4:3 = 1        G6:3  = G6:5 + P6:5·G4:3 = 1
Level 3 (eights):   G3:-1 = G3 + P3·G2:-1 = 1      G4:-1 = G4:3 + P4:3·G2:-1 = 1
                    G5:-1 = G5:3 + P5:3·G2:-1 = 1  G6:-1 = G6:3 + P6:3·G2:-1 = 1

Carry into column i = G(i-1):-1:
column i      7 6 5 4 3 2 1 0
carry in      1 1 1 1 1 0 0 0
Aᵢ ⊕ Bᵢ       1 1 0 1 1 0 1 1
Sᵢ            0 0 1 0 0 0 1 1
Cout = G7 + P7·G6:-1 = 0 + 1·1 = 1
```

Result: 1 0010 0011 = 291 = 181 + 110 ✓ (every level was checked with a Python model).

### Subtraction

In two's complement, −B = ~B + 1, so

```text
A − B = A + ~B + 1
```

A subtractor is an adder whose B input passes through inverters and whose carry-in is tied to 1. A combined adder/subtractor uses a control bit `sub`: each Bᵢ is XORed with `sub`, and `sub` drives Cin. No separate subtraction hardware is needed.

### Comparators

An **equality comparator** XNORs each pair of bits and ANDs the results: A = B exactly when every Aᵢ XNOR Bᵢ = 1. For N bits it needs N XNOR gates and an N-input AND (a tree of smaller ANDs).

A **magnitude comparator** computes A − B and inspects the flags of the subtraction:

| Flag | Meaning after computing A + ~B + 1 |
|---|---|
| Z (zero) | all result bits 0, so A = B |
| C (carry out) | 1 means no borrow, so A ≥ B as **unsigned** numbers |
| N (negative) | most significant result bit |
| V (overflow) | A and B have different signs and the result's sign differs from A's |

```text
Unsigned A < B   ⇔  C = 0
Signed   A < B   ⇔  N ⊕ V = 1
```

Using N alone for a signed comparison is correct only when the subtraction cannot overflow, for example when A and B have the same sign.

**Worked example (4 bits).** A = 0101, B = 1011.

```text
~B = 0100;  A + ~B + 1 = 0101 + 0100 + 1 = 1010, carry out C = 0
N = 1, Z = 0
V: A is positive, B is negative, result is negative (sign differs from A) → V = 1

Unsigned: A = 5, B = 11.  C = 0 → A < B true ✓
Signed:   A = 5, B = −5.  N ⊕ V = 1 ⊕ 1 = 0 → A < B false ✓ (5 > −5)
N alone would wrongly say 5 < −5.
```

### ALU

An **arithmetic/logical unit (ALU)** combines several operations in one block selected by a control input. The ALU used in the MIPS processor of Chapter 7 has a 3-bit control F:

| F₂:₀ | Function | How it is produced |
|---|---|---|
| 000 | A AND B | AND gate output |
| 001 | A OR B | OR gate output |
| 010 | A + B | adder, B not inverted, Cin = 0 |
| 011 | (not used) | |
| 100 | A AND ~B | AND gate with inverted B |
| 101 | A OR ~B | OR gate with inverted B |
| 110 | A − B | adder with inverted B and Cin = 1 |
| 111 | SLT (set if less than) | 1 if A − B is negative, else 0 |

The structure follows from the table: F₂ selects B or ~B (a 2:1 mux or XOR per bit) and also drives the adder's carry-in, so 110 is exactly A + ~B + 1. F₁:₀ selects one of four results with a 4:1 mux: AND, OR, sum, and the zero-extended most significant bit of the sum (for SLT). A **Zero** output (NOR of all result bits) is added for `beq`.

```systemverilog
module alu #(parameter N = 32)
  (input  logic [N-1:0] a, b,
   input  logic [2:0]   f,
   output logic [N-1:0] y,
   output logic         zero);
  logic [N-1:0] bb, sum;
  assign bb  = f[2] ? ~b : b;          // conditional inversion of B
  assign sum = a + bb + f[2];          // f[2] is also the carry-in
  always_comb
    case (f[1:0])
      2'b00: y = a & bb;
      2'b01: y = a | bb;
      2'b10: y = sum;
      2'b11: y = {{(N-1){1'b0}}, sum[N-1]};   // SLT: sign of A - B
    endcase
  assign zero = (y == '0);
endmodule
```

**Worked example.** A = 0x000000F0, B = 0x00000F0F:

```text
F=000  A AND B   = 0x00000000
F=001  A OR B    = 0x00000FFF
F=010  A + B     = 0x00000FFF     (240 + 3855 = 4095)
F=100  A AND ~B  = 0x000000F0
F=101  A OR ~B   = 0xFFFFF0F0
F=110  A − B     = 0xFFFFF1E1     (240 − 3855 = −3615)
F=111  SLT       = 0x00000001     (240 < 3855)
```

(These outputs were checked with a Python model of the ALU above.) This SLT uses only the sign bit, so it inherits the overflow problem of the previous section: with A = 0x7FFFFFFF and B = 0x80000000, A − B overflows to 0xFFFFFFFF and SLT outputs 1 even though A is the largest positive number and B the most negative. A fully correct signed SLT outputs N ⊕ V.

### Shifters and rotators

| Operation | Effect on 8-bit 1011 0010, shift amount 3 | MIPS |
|---|---|---|
| Logical shift left | 1001 0000 (fill with 0 on the right) | `sll`, `sllv` |
| Logical shift right | 0001 0110 (fill with 0 on the left) | `srl`, `srlv` |
| Arithmetic shift right | 1111 0110 (fill with copies of the sign bit) | `sra`, `srav` |
| Rotate right | 0101 0110 (bits leaving on the right re-enter on the left) | none in the original MIPS32 |
| Rotate left | 1001 0101 | none |

Arithmetic meaning: shifting left by k multiplies by 2ᵏ (if no significant bits fall off); an arithmetic right shift by k divides a signed number by 2ᵏ **rounding toward −∞**. Above, 1011 0010 = −78 and 1111 0110 = −10, while −78/8 = −9.75. A logical right shift divides an unsigned number by 2ᵏ, truncating.

Two hardware structures:

- **Mux per output bit.** Output bit i is chosen from all possible source bits by an N:1 multiplexer driven by the shift amount: N muxes of N inputs each.
- **Barrel (logarithmic) shifter.** log₂N stages; stage s shifts by 2ˢ or passes through, controlled by bit s of the shift amount. A 32-bit shifter needs 5 stages of 32 two-input muxes (160 in all), and its delay is 5 mux delays. A rotator is the same structure with wrap-around wiring instead of zero or sign fill.

### Multiplication

Unsigned binary multiplication is shift-and-add. Each **partial product** is A ANDed with one bit of B and shifted left by that bit's position; the product is the sum of the partial products. An N × N multiply produces a 2N-bit product.

**Worked example.** 1011 × 0110 (11 × 6):

```text
              1 0 1 1      A
            × 0 1 1 0      B
    -----------------
      0 0 0 0 0 0 0 0      B₀ = 0:  0
      0 0 0 1 0 1 1 0      B₁ = 1:  A << 1
      0 0 1 0 1 1 0 0      B₂ = 1:  A << 2
      0 0 0 0 0 0 0 0      B₃ = 0:  0
    -----------------
      0 1 0 0 0 0 1 0      = 66 = 11 × 6  ✓
```

An **array multiplier** builds this directly: N² AND gates form all the bits AᵢBⱼ, and N − 1 rows of N-bit adders sum the shifted rows (for 4 × 4: 16 AND gates and three 4-bit adders). It is regular and reasonably fast; faster designs reduce the rows with carry-save adders and finish with one fast CPA.

Two's complement multiplication needs care. The lower N bits of the product are the same for signed and unsigned operands, but the upper N bits are not: 4-bit 1111 × 1111 is 225 = 1110 0001 unsigned, but as signed numbers it is (−1)(−1) = +1 = 0000 0001. This is why MIPS has both `mult` (signed) and `multu` (unsigned); both write the 64-bit product to the HI and LO registers, read with `mfhi` and `mflo`.

### Division

Binary long division for unsigned N-bit A ÷ B produces a quotient Q and remainder R with A = Q·B + R and 0 ≤ R < B. The **restoring division** algorithm brings down one dividend bit at a time:

```text
R' = 0
for i = N−1 down to 0:
    R = {R' << 1, Aᵢ}         # shift the partial remainder left, bring down bit i of A
    D = R − B
    if D < 0:  Qᵢ = 0;  R' = R     # B does not fit: keep (restore) R
    else:      Qᵢ = 1;  R' = D     # B fits: keep the difference
R = R'
```

**Worked trace.** A = 1101 (13), B = 0011 (3), N = 4:

```text
i   R = {R'<<1, Aᵢ}   D = R − 3   Qᵢ   new R'
3        0001            −2        0     0001
2        0011             0        1     0000
1        0000            −3        0     0000
0        0001            −2        0     0001
Q = 0100 = 4,  R = 0001 = 1.   Check: 4·3 + 1 = 13 ✓
```

An **array divider** implements each iteration as a row of subtractors whose sign (borrow) output controls a row of multiplexers that choose R or D. Each row must wait for the previous row's borrow, which itself ripples across the row, so the delay grows roughly as N² full-adder delays. Division is therefore much slower than multiplication. MIPS `div` and `divu` place the quotient in LO and the remainder in HI.

## 5.3 Arithmetic representations

Integers cannot express fractions or very large and very small values. Two encodings are used.

### Fixed-point numbers

A **fixed-point** number has an implied binary point at an agreed position. With 4 integer bits and 4 fraction bits (a "4.4" format), the bit weights are 2³ 2² 2¹ 2⁰ . 2⁻¹ 2⁻² 2⁻³ 2⁻⁴. The point is not stored; every piece of hardware and software that touches the number must agree on where it is.

- Resolution = weight of the lowest bit = 2⁻⁴ = 0.0625.
- Unsigned 4.4 range: 0 to 15.9375. Two's complement 4.4 range: −8 to +7.9375.
- Negative values can be written in sign/magnitude (set the top bit) or, far more usefully, in two's complement over the whole word, so that the ordinary integer adder works unchanged.

#### Worked example 5.3: fixed-point encoding and arithmetic

Represent 5.625 and −5.625 in 8-bit 4.4 two's complement, and compute 3.25 + (−5.625).

```text
5.625 = 4 + 1 + 0.5 + 0.125      →  0101.1010

−5.625 (two's complement of the whole 8-bit word):
  invert 0101.1010               →  1010.0101
  add one unit in the last place →  1010.0110
  check: −8 + 2 + 0.25 + 0.125 = −5.625 ✓
  (sign/magnitude would instead be 1101.1010)

3.25 = 0011.0100
  0011.0100
+ 1010.0110
-----------
  1101.1010  = −8 + 4 + 1 + 0.5 + 0.125 = −2.375 ✓ (3.25 − 5.625)
```

The adder never knew there was a binary point: fixed-point addition is integer addition on scaled values (here every value is stored as 16 × its real value).

Values that are not multiples of the resolution must be rounded: 0.3 × 16 = 4.8, so 0.3 is stored as 0000.0101 = 0.3125 (error 0.0125).

**Multiplication** of two 4.4 numbers gives an 8.8 result, because the scale factors multiply (16 × 16 = 256). Example: 2.5 × (−1.75). The stored integers are 40 and −28; 40 × (−28) = −1120, and −1120 / 256 = −4.375. As a 16-bit 8.8 word this is 1111 1011.1010 0000; keeping bits 11 to 4 returns the 4.4 value 1011.1010 = −4.375 (this result fits; a larger one would overflow the 4.4 range).

### Floating-point numbers

Floating point stores a number in binary scientific notation, ±1.f × 2ᵉ, so that the same number of bits covers a huge range with roughly constant relative precision.

**IEEE 754 single precision (32 bits):**

```text
 31 | 30 ........ 23 | 22 ..................... 0
  s |  exponent (8)  |      fraction f (23)

value = (−1)ˢ × 1.f × 2^(exponent − 127)      for 1 ≤ exponent ≤ 254
```

- The leading 1 of a normalized mantissa is always 1, so it is **not stored** (the "implicit leading one"). This gives 24 bits of precision from 23 stored bits.
- The exponent is stored **biased** by 127, so the stored field is an unsigned number, and non-negative floats compare in the same order as their bit patterns read as unsigned integers.
- Double precision (64 bits) uses 1 sign bit, 11 exponent bits with bias 1023 and 52 fraction bits.

**Encoding procedure:** (1) convert the magnitude to binary; (2) normalize to 1.f × 2ᵉ; (3) set the sign bit; (4) stored exponent = e + 127 in 8 bits; (5) fraction = the bits after the binary point, padded with zeros (or rounded) to 23 bits; (6) group into hex.

#### Worked example 5.4: encode −45.375

```text
1. 45 = 101101₂,  0.375 = 0.011₂  →  45.375 = 101101.011₂
2. Normalize: 101101.011 = 1.01101011 × 2⁵
3. Negative → s = 1
4. Exponent field = 5 + 127 = 132 = 1000 0100
5. Fraction = 01101011 followed by 15 zeros
6. 1 | 1000 0100 | 0110 1011 0000 0000 0000 000
   regroup in fours: 1100 0010 0011 0101 1000 0000 0000 0000
   = 0xC2358000
```

#### Worked example 5.5: decode 0xC1460000 and 0x41D40000

```text
0xC1460000 = 1100 0001 0100 0110 0000 0000 0000 0000
  s = 1
  exponent = 1000 0010 = 130 → e = 130 − 127 = 3
  fraction = 100 0110 0000 … → mantissa 1.100011
  value = −1.100011₂ × 2³ = −1100.011₂ = −(12 + 0.25 + 0.125) = −12.375

0x41D40000 = 0100 0001 1101 0100 0000 …
  s = 0, exponent = 1000 0011 = 131 → e = 4
  fraction = 101 0100 … → mantissa 1.10101
  value = 1.10101₂ × 2⁴ = 11010.1₂ = 26.5
```

All of these conversions were checked with Python's `struct` module.

#### Special cases

| Exponent field | Fraction | Meaning |
|---|---|---|
| 0 | 0 | ±0 (two encodings: 0x00000000 and 0x80000000) |
| 0 | ≠ 0 | denormalized: (−1)ˢ × 0.f × 2⁻¹²⁶ (no implicit 1) |
| 1–254 | any | normalized: (−1)ˢ × 1.f × 2^(exp−127) |
| 255 | 0 | ±∞ (0x7F800000, 0xFF800000) |
| 255 | ≠ 0 | NaN, not a number (for example 0x7FC00000) |

Zero cannot use the normal formula, because the implicit 1 makes the smallest normalized magnitude 2⁻¹²⁶. Denormals fill the gap between 0 and 2⁻¹²⁶ evenly, giving **gradual underflow**. Operations like 1/0 give +∞; 0/0, ∞ − ∞ and √(−1) give NaN. Any arithmetic involving a NaN gives NaN.

Range and precision of single precision:

```text
largest normal    (2 − 2⁻²³) × 2¹²⁷ ≈ 3.40 × 10³⁸   (0x7F7FFFFF)
smallest normal   2⁻¹²⁶ ≈ 1.18 × 10⁻³⁸             (0x00800000)
smallest denormal 2⁻¹⁴⁹ ≈ 1.40 × 10⁻⁴⁵             (0x00000001)
precision         24 bits ≈ 7.2 decimal digits
```

#### Rounding

Most real numbers have no exact float encoding, so the result of every conversion and operation is **rounded** to a representable value. IEEE 754 defines four modes:

| Mode | Rule |
|---|---|
| Round to nearest, ties to even (default) | pick the nearer representable value; on an exact tie pick the one whose last fraction bit is 0 |
| Round toward zero | truncate the extra bits |
| Round toward +∞ (round up) | pick the nearest value ≥ the exact result |
| Round toward −∞ (round down) | pick the nearest value ≤ the exact result |

Example: 0.1 = 1.6 × 2⁻⁴, and 1.6 = 1.1001 1001 1001…₂ repeats forever. The 23 fraction bits are 100 1100 1100 1100 1100 1100 and the bits after them are 1100…, more than half a unit, so round-to-nearest rounds up to …1101: 0.1 is stored as 0x3DCCCCCD ≈ 0.100000001490116. **Overflow** (a result beyond the largest normal) rounds to ±∞ in round-to-nearest; **underflow** gives a denormal or zero.

#### Floating-point addition step by step

1. Extract the exponent and fraction fields of both operands.
2. Prepend the implicit leading 1 to form each 24-bit mantissa.
3. Compare the exponents; the difference is the shift amount.
4. Shift the mantissa of the smaller number right by that amount (its exponent now equals the larger one).
5. Add the mantissas (subtract if the signs differ).
6. Normalize: if the sum is ≥ 2, shift right by one and increment the exponent; if it is < 1 (possible after subtraction), shift left and decrement. Check for exponent overflow or underflow.
7. Round the mantissa to 23 fraction bits; if rounding carries out (1.11…1 + 1 ulp = 10.0…0), normalize again.
8. Assemble the sign, exponent and fraction fields.

#### Worked example 5.6: 6.5 + 3.75 in single precision

```text
6.5  = 0x40D00000: exponent 1000 0001 = 129, fraction 101 0000 …
3.75 = 0x40700000: exponent 1000 0000 = 128, fraction 111 0000 …

Step 2  mantissas:      1.101        and 1.111
Step 3  129 − 128 = 1
Step 4  shift smaller:  1.111 → 0.1111 (now exponent 129)
Step 5  add:            1.1010
                      + 0.1111
                      = 10.1001
Step 6  normalize:      10.1001 = 1.01001 × 2¹ → exponent 129 + 1 = 130
Step 7  round:          only 5 fraction bits, nothing lost
Step 8  0 | 1000 0010 | 0100 1000 0000 … = 0x41240000

Check: 1.01001₂ × 2³ = 1010.01₂ = 10.25 = 6.5 + 3.75 ✓
```

Floating-point addition is **not associative**: (1 + 2⁻²⁴) + 2⁻²⁴ rounds to 1 at each step (each addition is an exact tie, and ties go to the even value 1.0), but 1 + (2⁻²⁴ + 2⁻²⁴) = 1 + 2⁻²³ is exactly representable (0x3F800001). Chapter 6 covers the MIPS floating-point instructions (`add.s`, `lwc1` and so on) that drive this hardware.

## 5.4 Sequential components

### Counters

An N-bit binary **counter** is a register whose input is its own output plus one: an adder (or incrementer) feeding back into a resettable register. It advances on each active clock edge, wraps from 2ᴺ − 1 to 0, and usually has a reset and an enable. Uses include program counters, timers and address generators.

SystemVerilog and Verilog-2001 side by side (same hardware: asynchronous reset, enable):

```systemverilog
// SystemVerilog
module counter #(parameter N = 8)
  (input  logic         clk, reset, en,
   output logic [N-1:0] q);
  always_ff @(posedge clk, posedge reset)
    if (reset)   q <= '0;
    else if (en) q <= q + 1;
endmodule
```

```verilog
// Verilog-2001
module counter #(parameter N = 8)
  (input  wire         clk, reset, en,
   output reg  [N-1:0] q);
  always @(posedge clk or posedge reset)
    if (reset)   q <= 0;
    else if (en) q <= q + 1;
endmodule
```

Starting from 1111 1110 with en = 1, 1, 0, 1 on four edges, q goes 1111 1111, 0000 0000 (wrap), 0000 0000 (held), 0000 0001.

### Shift registers

A **shift register** is a chain of flip-flops where each flop's input is the previous flop's output. Each clock edge moves every bit one place and takes a new bit `sin` at one end; the bit at the other end appears at `sout`.

- **Serial-to-parallel:** feed N bits in, one per cycle; after N cycles they are all available in parallel on Q.
- **Parallel-to-serial:** add a 2:1 multiplexer in front of each flop. When `load` = 1 the register loads N bits in parallel; otherwise it shifts them out one per cycle.

```systemverilog
module shiftreg #(parameter N = 8)
  (input  logic         clk, reset, load, sin,
   input  logic [N-1:0] d,
   output logic [N-1:0] q,
   output logic         sout);
  always_ff @(posedge clk, posedge reset)
    if (reset)     q <= '0;
    else if (load) q <= d;
    else           q <= {q[N-2:0], sin};   // shift toward the MSB, new bit at bit 0
  assign sout = q[N-1];
endmodule
```

Trace (checked by a Python cycle model): with N = 4 and sin = 1, 0, 1, 1 on four edges from q = 0000, q becomes 0001, 0010, 0101, 1011. With N = 8, loading 1011 0010 and then shifting with sin = 0 produces sout = 1, 0, 1, 1, 0, 0, 1, 0 over eight cycles: the loaded word, most significant bit first.

### Scan chains

Testing a chip means observing and controlling every internal flip-flop, which is impossible through the normal pins. A **scan chain** turns all the flip-flops into one long shift register in test mode. Each flop gets a 2:1 mux in front of D: in normal mode (test = 0) it takes its usual D input; in test mode (test = 1) it takes the previous flop's output. A tester can then (1) shift in any desired state, (2) run one normal clock cycle, and (3) shift out the new state and compare it with the expected values. This costs one mux per flop plus a few pins, and it makes manufacturing test of large designs practical.

## 5.5 Memory organizations

### Overview: depth, width and bit cells

A memory array stores 2ᴺ words of M bits each.

```text
depth   = number of words = 2ᴺ
width   = bits per word = M
address = N bits      (N = log₂ depth)
size    = depth × width = 2ᴺ × M bits
```

Example: 64 KiB organized as 32-bit words is 16384 words, so it needs 14 address bits.

The array is a grid of **bit cells**, one row per word. An address **decoder** turns the N-bit address into a one-hot set of **wordlines**; the asserted wordline enables every cell in its row. Each column shares a **bitline**. On a read, each enabled cell drives its bitline and sense circuits at the bottom produce the data word; on a write, drivers force the bitlines and the enabled cells take on the new values. Large memories are usually split into several smaller arrays (banks) and use column multiplexing so that each array stays roughly square, which keeps wordlines and bitlines short.

A **port** is one address plus its data connection. A single-ported memory performs one read or one write per cycle; a **multiported** memory has several ports that can be used in the same cycle (the register file below has three).

### Memory types: DRAM, SRAM and flip-flops

Memories are **volatile** (RAM, random access memory: loses data without power) or **nonvolatile** (ROM, read-only memory: keeps data). "Random access" just means that any word can be reached in about the same time.

**DRAM (dynamic RAM)** stores a bit as charge on a capacitor, reached through one nMOS access transistor (a 1T1C cell). Reading connects the capacitor to a precharged bitline; the tiny resulting voltage change is detected by a **sense amplifier**. The read disturbs the stored charge (it is **destructive**), so the value is written back after each read. Charge also leaks away, so every row must be **refreshed** (read and rewritten) every few milliseconds. DRAM is dense and cheap but slow, and is used for main memory (Chapter 8).

**SRAM (static RAM)** stores a bit in a pair of cross-coupled inverters, with two access transistors connecting the two storage nodes to a bitline and its complement (a 6T cell). The value holds as long as power is on, so there is no refresh. Reads are nondestructive and faster than DRAM, but each cell is larger. SRAM is used for caches and register files.

| Storage | Transistors per bit (approx.) | Latency | Typical use |
|---|---|---|---|
| Flip-flop | about 20 | fastest | small registers, pipeline registers |
| SRAM | 6 | medium | caches, register files |
| DRAM | 1 (plus a capacitor) | slowest | main memory |

Bigger arrays are slower: longer wordlines and bitlines have more capacitance to charge, and the decoder is deeper. This size-versus-speed trade-off is the reason for the memory hierarchy of Chapter 8.

### Register files

A **register file** is a small multiported memory holding a processor's registers. The MIPS register file has 32 registers of 32 bits, two read ports and one write port:

- Read ports: 5-bit addresses A1 and A2 give 32-bit outputs RD1 and RD2, combinationally.
- Write port: 5-bit address A3, 32-bit data WD3 and write enable WE3; the write happens on the rising clock edge when WE3 = 1.
- Register 0 (`$0`) always reads as 0.

```systemverilog
module regfile #(parameter W = 32, A = 5)
  (input  logic         clk, we3,
   input  logic [A-1:0] a1, a2, a3,
   input  logic [W-1:0] wd3,
   output logic [W-1:0] rd1, rd2);
  logic [W-1:0] rf [2**A-1:0];
  always_ff @(posedge clk)
    if (we3) rf[a3] <= wd3;
  assign rd1 = (a1 != 0) ? rf[a1] : '0;   // register 0 is hardwired to zero
  assign rd2 = (a2 != 0) ? rf[a2] : '0;
endmodule
```

The contract on collisions matters: here a read of the register being written in the same cycle returns the old value until the clock edge. The pipelined MIPS processor of Chapter 7 instead writes the register file in the first half of the cycle and reads it in the second half, so a value being written back can be read by a younger instruction in the same cycle. A 32 × 32 register file holds 1024 bits, the same as a single-ported 1 Kbit SRAM, but it needs three ports and so a larger, multiported cell.

### ROM

A ROM's contents are fixed when it is made or programmed, and survive power-off. In array diagrams a **dot** at a row/column intersection marks a stored 1 (the physical cell may implement it with a transistor present or absent, depending on the circuit style). Programmable variants:

| Type | How it is written | Erasable? |
|---|---|---|
| Mask ROM | transistors placed during fabrication | no |
| PROM | blowing fuses, once, after manufacture | no |
| EPROM | charge placed on a floating-gate transistor | erased with ultraviolet light |
| EEPROM | floating gate, electrically | electrically, a word or byte at a time |
| Flash | floating gate, electrically | electrically, in large blocks; very dense |

Flash memory has blurred "read-only": it is written routinely (USB drives, phones, solid-state disks), but writes and erases are slow and wear the cells out, so it behaves as nonvolatile storage rather than as RAM.

### Logic using memory arrays

A 2ᴺ-word × M-bit memory can implement **any** combinational function of N inputs and M outputs: apply the inputs as the address and store the truth table as the contents. Used this way the memory is a **lookup table (LUT)**.

#### Worked example 5.7: a 2-bit multiplier in a ROM

Multiply unsigned A = A₁A₀ by B = B₁B₀. The product is at most 3 × 3 = 9, so it needs 4 output bits. Use the address {A₁, A₀, B₁, B₀}: 4 address bits → a 16-word × 4-bit ROM (64 bits).

```text
address (A B)   product      address   product
00 00   0000                 10 00     0000
00 01   0000                 10 01     0010
00 10   0000                 10 10     0100
00 11   0000                 10 11     0110
01 00   0000                 11 00     0000
01 01   0001                 11 01     0011
01 10   0010                 11 10     0110
01 11   0011                 11 11     1001
```

Spot check: address 11 10 means A = 3, B = 2 → 0110 = 6 ✓. The table was generated and checked in Python. The cost of this approach doubles with every extra input, so it suits functions with few inputs.

### Memory HDL

RAM and ROM are described behaviourally and left to the synthesis tool, which maps them to memory macros or FPGA block RAM when it can (an HDL array does not guarantee a particular macro).

```systemverilog
module ram #(parameter N = 6, M = 32)       // 2^N words of M bits
  (input  logic         clk, we,
   input  logic [N-1:0] adr,
   input  logic [M-1:0] din,
   output logic [M-1:0] dout);
  logic [M-1:0] mem [2**N-1:0];
  always_ff @(posedge clk)
    if (we) mem[adr] <= din;                // synchronous write
  assign dout = mem[adr];                    // combinational read
endmodule

module rom2x2mult(input  logic [3:0] adr,  // {a1, a0, b1, b0}
                  output logic [3:0] p);
  always_comb
    p = adr[3:2] * adr[1:0];                 // or a case statement / $readmemh
endmodule
```

## 5.6 Logic arrays

Logic arrays are prefabricated, configurable logic. Instead of designing gates and wiring for each function, you program connections in a regular array.

### Programmable logic arrays (PLAs)

A **PLA** implements a set of functions in sum-of-products form. An **AND plane** forms the product terms (implicants) from the inputs and their complements; an **OR plane** ORs chosen product terms to form each output. In dot notation, a dot in the AND plane connects a literal to a product term, and a dot in the OR plane connects a product term to an output. A PLA is described by its numbers of inputs, product terms and outputs. (A PAL is the simpler variant with a programmable AND plane and a fixed OR plane.)

#### Worked example 5.8: a PLA for two functions

Implement X = AB + ~B·C and Y = A ⊕ C = A·~C + ~A·C with three inputs.

```text
Product terms (AND plane):   P1 = AB   P2 = ~B·C   P3 = A·~C   P4 = ~A·C
OR plane:                    X = P1 + P2           Y = P3 + P4

Truth table check:
A B C | X Y
0 0 0 | 0 0
0 0 1 | 1 1
0 1 0 | 0 0
0 1 1 | 0 1
1 0 0 | 0 1
1 0 1 | 1 0
1 1 0 | 1 1
1 1 1 | 1 0
```

The PLA needs 3 inputs, 4 product terms and 2 outputs. A ROM for the same functions stores all 8 rows × 2 outputs = 16 bits (every minterm), whether or not they are needed; the PLA stores only the implicants, which wins when functions have many inputs but few product terms. Product terms can also be shared between outputs.

### Field-programmable gate arrays (FPGAs)

An **FPGA** is an array of configurable logic blocks surrounded by input/output blocks and connected by programmable routing. Vendors use different names and sizes (Xilinx: configurable logic blocks, CLBs; Altera: logic elements, LEs), but the parts are the same:

- **Lookup tables.** A k-input LUT is a tiny 2ᵏ × 1 memory with the inputs as address, so it implements any function of k inputs. FPGAs of this era used mainly 4-input LUTs (16 configuration bits each).
- **Flip-flops** next to each LUT, with a multiplexer that chooses the registered or combinational output, so sequential logic and FSMs map naturally.
- **Multiplexers and carry chains** to combine LUTs into wider functions and fast adders.
- **I/O blocks** connecting to the chip's pins.
- **Programmable interconnect**: switches that wire the blocks together.

The configuration (LUT contents, mux selects, routing switches) is usually held in SRAM cells loaded from an external nonvolatile memory at power-up. Because signals pass through many programmable switches, wiring delay often dominates logic delay in an FPGA, and the same design runs slower and uses more area and power than an ASIC. The advantages are no fabrication cost and the ability to reprogram.

Mapping rules of thumb: any function of ≤ k inputs fits in one LUT; a function of k + 1 inputs can be split by **Shannon expansion**, f = ~E·f(E=0) + E·f(E=1), into two k-input LUTs and a 2:1 mux.

#### Worked example 5.9: mapping onto 4-input LUTs

(a) X = AB + ~B·C has three inputs, so it takes one LUT. With address bits (A, B, C) and the fourth input unused, the LUT stores, for ABC = 000 to 111: 0, 1, 0, 0, 0, 1, 1, 1 (the X column above).

(b) A 32-bit equality comparator (EQ = 1 when A = B):

```text
Level 1: each LUT takes two bit pairs (Aᵢ, Bᵢ, Aᵢ₊₁, Bᵢ₊₁) and outputs
         (Aᵢ XNOR Bᵢ)·(Aᵢ₊₁ XNOR Bᵢ₊₁).  32 pairs / 2 per LUT = 16 LUTs
Level 2: AND the 16 results four at a time                    =  4 LUTs
Level 3: AND the 4 results                                    =  1 LUT
Total 21 LUTs, 3 LUT levels on the critical path.
```

### Array implementations

Inside a chip, ROMs and PLAs are built as dense transistor arrays. A common style uses pseudo-nMOS NOR structures: each row or column line has a weak pull-up, and a transistor at a crossing pulls the line low when its input is asserted. A NOR plane followed by a second NOR plane, fed with inverted inputs, is equivalent to an AND-OR (sum-of-products) structure, which is why the same regular array serves both PLAs and ROMs. The regularity makes such arrays compact and easy to generate automatically.

## Common mistakes and exam traps

- **Carry versus overflow.** The carry-out signals unsigned overflow; V signals signed overflow. 4-bit 0111 + 0001 = 1000 has V = 1 and C = 0; 1110 + 0011 = 0001 has C = 1 and V = 0. Know which one the question is about.
- **Signed comparison from N alone.** The sign bit of A − B gives signed less-than only if there is no overflow; the correct test is N ⊕ V. The simple ALU SLT gets 0x7FFFFFFF < 0x80000000 wrong.
- **Unsigned less-than is C = 0, not C = 1**, when subtracting by A + ~B + 1 (a carry-out means no borrow).
- **CLA formula bookkeeping.** The carry passes through N/k − 1 AND-OR stages, not N/k; t_pg_block for a k-bit block is 2(k − 1) gate delays; and the last block still ripples through k full adders.
- **Prefix adder level count** is log₂N (5 for 32 bits), and the carry-in is treated as column −1 with P₋₁ = 0.
- **Arithmetic right shift rounds toward −∞**, not toward 0: −7 shifted right arithmetically by 1 is −4, while C's integer division −7/2 gives −3.
- **Signed multiplication.** An unsigned array multiplier gives the correct low half but the wrong high half for negative operands.
- **IEEE bias.** Subtract 127 when decoding, add 127 when encoding. Forgetting the implicit 1 (or storing it) is the most common encoding error. Exponent fields 0 and 255 are reserved.
- **Fraction bits are the bits after the point.** 1.01101011 × 2⁵ stores fraction 01101011…, not 101101011.
- **Rounding.** 0.1 is not exact in binary; round-to-nearest ties go to the even value; floating-point addition is not associative.
- **Fixed-point negation** inverts the whole word, fraction bits included, then adds one unit in the last place (not one integer).
- **Memory sizing.** N address bits select 2ᴺ words, not bytes, unless the memory is byte-wide. A 1 MiB memory of 32-bit words has 2¹⁸ words and 18 address bits.
- **DRAM reads are destructive and DRAM needs refresh; SRAM needs neither.**
- **ROM versus PLA size.** A ROM stores every minterm (2ᴺ words); a PLA stores only the product terms you need.

## 5.7 Review

### Cheat sheet

```text
Half adder:  S = A⊕B,  Cout = AB
Full adder:  S = A⊕B⊕Cin,  Cout = AB + ACin + BCin
Ripple:      t = N·t_FA
CLA:         Gᵢ = AᵢBᵢ, Pᵢ = Aᵢ+Bᵢ, Cᵢ = Gᵢ + PᵢCᵢ₋₁
             G₃:₀ = G₃ + P₃(G₂ + P₂(G₁ + P₁G₀)),  P₃:₀ = P₃P₂P₁P₀
             t = t_pg + t_pg_block + (N/k − 1)·t_AND_OR + k·t_FA,  t_pg_block = 2(k−1) gates
Prefix:      G(i:j) = G(i:k) + P(i:k)·G(k−1:j),  P(i:j) = P(i:k)·P(k−1:j)
             G₋₁ = Cin, P₋₁ = 0,  Sᵢ = Aᵢ⊕Bᵢ⊕G(i−1:−1)
             t = t_pg + log₂N·t_pg_prefix + t_XOR
Subtract:    A − B = A + ~B + 1
Compare:     unsigned A<B ⇔ C=0;  signed A<B ⇔ N⊕V;  A=B ⇔ Z
ALU F₂:₀:    000 AND, 001 OR, 010 ADD, 100 AND~B, 101 OR~B, 110 SUB, 111 SLT
Shifts:      sll ×2ᵏ; srl unsigned ÷2ᵏ; sra signed ÷2ᵏ toward −∞
Multiply:    N×N → 2N bits; N² ANDs + (N−1) rows of N-bit adders
Divide:      R = {R'<<1, Aᵢ}; D = R − B; D<0 ? (Qᵢ=0, R'=R) : (Qᵢ=1, R'=D)
Fixed point: value = stored integer / 2^(fraction bits)
IEEE single: s | 8-bit exp (bias 127) | 23-bit fraction; (−1)ˢ·1.f·2^(exp−127)
             exp 0: zero/denormal (0.f·2⁻¹²⁶); exp 255: ∞ (f=0) / NaN (f≠0)
FP add:      extract, prepend 1, compare exponents, shift smaller, add,
             normalize, round, assemble
Memory:      2ᴺ words × M bits, N address bits; DRAM 1T1C (refresh, destructive
             read), SRAM 6T, flip-flop ~20T; 2ᴺ×M ROM = any N-in, M-out function
Logic arrays: PLA = AND plane + OR plane; FPGA = LUTs + flops + routing + I/O
```

### Original check question

Why does a 32-by-32 register file with two reads and one write differ from a one-port 1,024-bit memory? Capacity is equal, but required access parallelism and collision behavior differ.

## Worked examples

Use the [paired experiments](../examples/README.md#bits) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

## Practice problems

**1. Full adder from half adders.** Build a full adder from two half adders and one OR gate, and prove that its carry-out equals AB + A·Cin + B·Cin.

**Solution.** The first half adder adds A and B: S₁ = A ⊕ B, C₁ = AB. The second adds S₁ and Cin: S = S₁ ⊕ Cin = A ⊕ B ⊕ Cin, C₂ = (A ⊕ B)·Cin. Then Cout = C₁ + C₂ = AB + (A ⊕ B)Cin. Proof by perfect induction: if A = B = 1, both forms are 1. If A = B = 0, both are 0 (every term contains A or B). If exactly one of A, B is 1, then AB = 0 and A ⊕ B = 1, so the first form equals Cin; in the majority form AB = 0 and exactly one of A·Cin, B·Cin equals Cin, so it also equals Cin. All eight rows agree.

**2. Adder delays for 64 bits.** With two-input gates of 40 ps and t_FA = 150 ps, find the delay of a 64-bit ripple-carry adder, CLAs with 4-bit and 8-bit blocks, and a prefix adder. Which block size is better for the CLA?

**Solution.** Ripple: 64 × 150 = 9600 ps. CLA, k = 4: 40 + 2(3)(40) + (16 − 1)(80) + 4(150) = 40 + 240 + 1200 + 600 = 2080 ps. CLA, k = 8: 40 + 2(7)(40) + (8 − 1)(80) + 8(150) = 40 + 560 + 560 + 1200 = 2360 ps. Prefix: 40 + log₂64 × 80 + 40 = 40 + 480 + 40 = 560 ps. With these gate delays the 4-bit blocks win: 8-bit blocks halve the inter-block chain but make both the block G/P logic and the final ripple twice as long.

**3. Flags of an 8-bit subtraction.** Compute 0x5A − 0xC3 with an adder and give C, N, V and Z. Is A < B as unsigned numbers? As signed numbers?

**Solution.** ~0xC3 = 0x3C. 0x5A + 0x3C + 1 = 0x97 with no carry out of bit 7 (90 + 60 + 1 = 151 < 256), so the result is 1001 0111, C = 0, N = 1, Z = 0. V: A = 0x5A is positive, B = 0xC3 is negative, and the result is negative (different from A's sign), so V = 1. Unsigned: C = 0 ⇒ A < B; indeed 90 < 195. Signed: N ⊕ V = 0 ⇒ A ≥ B; indeed A = 90 and B = −61. The true difference 90 − (−61) = 151 does not fit in 8-bit two's complement (maximum 127), which is exactly why V = 1.

**4. Fixing SLT.** For the ALU in 5.2, (a) which F gives A − B, and what does F = 111 return for A = 0x7FFFFFFF, B = 0x80000000? (b) Give a corrected SLT bit using the overflow signal, and check it on this input.

**Solution.** (a) F = 110. For F = 111 the adder computes 0x7FFFFFFF + ~0x80000000 + 1 = 0x7FFFFFFF + 0x7FFFFFFF + 1 = 0xFFFFFFFF; its sign bit is 1, so SLT = 1, which is wrong because A = 2³¹ − 1 is greater than B = −2³¹. (b) For subtraction, V = (A₃₁ ≠ B₃₁) · (S₃₁ ≠ A₃₁). Here A₃₁ = 0, B₃₁ = 1 and S₃₁ = 1, so V = 1. The corrected bit is SLT = S₃₁ ⊕ V = 1 ⊕ 1 = 0 ✓.

**5. Fixed point.** In 8-bit two's complement 4.4 format, encode −3.6875, then add 1.5 and decode the result.

**Solution.** 3.6875 = 2 + 1 + 0.5 + 0.125 + 0.0625 = 0011.1011. Invert: 1100.0100; add 0000.0001: 1100.0101. Check: −8 + 4 + 0.25 + 0.0625 = −3.6875 ✓. 1.5 = 0001.1000. Sum: 1100.0101 + 0001.1000 = 1101.1101 = −8 + 4 + 1 + 0.5 + 0.25 + 0.0625 = −2.1875, which equals −3.6875 + 1.5 ✓.

**6. IEEE 754 both ways.** (a) Encode −0.40625 in single precision. (b) Decode 0xC2A0C000.

**Solution.** (a) 0.40625 = 13/32 = 0.01101₂ = 1.101 × 2⁻². s = 1; exponent = −2 + 127 = 125 = 0111 1101; fraction = 101 0…0. Bits 1 0111 1101 1010 0…0 → 1011 1110 1101 0000 0…0 = 0xBED00000. (b) 0xC2A0C000 = 1100 0010 1010 0000 1100 0000 0000 0000. s = 1; exponent = 1000 0101 = 133 → e = 6; fraction = 010 0000 1100 0…0 → mantissa 1.0100000110₂. Value = −1.0100000110₂ × 2⁶ = −1010000.0110₂ = −(64 + 16 + 0.25 + 0.125) = −80.375. (Both checked with Python's `struct`.)

**7. Rounding in floating-point addition.** Using round to nearest, ties to even, what single-precision results do (a) 1 + 2⁻²⁴ and (b) 1 + 3·2⁻²⁴ give? (c) Use (a) to show addition is not associative.

**Solution.** Near 1 the spacing of floats is 2⁻²³. (a) 1 + 2⁻²⁴ lies exactly halfway between 1 (fraction ending in 0) and 1 + 2⁻²³ (fraction ending in 1); the tie goes to the even one, 1.0 = 0x3F800000. (b) 1 + 3·2⁻²⁴ = 1 + 1.5·2⁻²³ lies halfway between 1 + 2⁻²³ (last bit 1) and 1 + 2·2⁻²³ (last bit 0), so it rounds to 1 + 2⁻²² = 0x3F800002. (c) (1 + 2⁻²⁴) + 2⁻²⁴ = 1 + 2⁻²⁴ = 1 again, but 1 + (2⁻²⁴ + 2⁻²⁴) = 1 + 2⁻²³ = 0x3F800001 exactly. Different groupings, different results. (All three were checked in Python.)

**8. Restoring division.** Trace the restoring algorithm for 1110 ÷ 0100 (14 ÷ 4) with N = 4.

**Solution.**

```text
i   R = {R'<<1, Aᵢ}   D = R − 4   Qᵢ   R'
3        0001            −3        0    0001
2        0011            −1        0    0011
1        0111             3        1    0011
0        0110             2        1    0010
```

Q = 0011 = 3, R = 0010 = 2, and 3 × 4 + 2 = 14 ✓.

**9. Memory sizing.** (a) A memory has 512 Ki words of 16 bits. How many address bits does it need, and how many bytes does it store? (b) A register file has 64 registers of 32 bits, three read ports and two write ports. List its address and data inputs and outputs. (c) Roughly how many transistors would its storage take using flip-flops versus 6T-style cells?

**Solution.** (a) 512 Ki = 2¹⁹ words → 19 address bits. Size = 2¹⁹ × 16 bits = 2²³ bits = 1 MiB. (b) Each register number is log₂64 = 6 bits. Read ports: three 6-bit addresses and three 32-bit data outputs. Write ports: two 6-bit addresses, two 32-bit data inputs and two write enables, plus the clock. The specification must also say what happens when both write ports name the same register. (c) 64 × 32 = 2048 bits: about 20 × 2048 ≈ 41,000 transistors with flip-flops, versus 6 × 2048 ≈ 12,300 with basic 6T cells. In practice five ports need extra access transistors and wires per cell, so the real multiported cell is larger than 6T.

**10. FPGA mapping.** With 4-input LUTs, how many LUTs and levels does (a) a 16-input AND need, and (b) an arbitrary 5-input function need, if no dedicated multiplexers are available?

**Solution.** (a) Four LUTs each AND four inputs, and a fifth LUT ANDs their four outputs: 5 LUTs, 2 levels. (b) Shannon-expand on one input E: f = ~E·f₀ + E·f₁, where f₀ and f₁ are 4-input functions of the other inputs, each fitting in one LUT. A third LUT implements the 2:1 mux (inputs f₀, f₁, E): 3 LUTs, 2 levels.

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
