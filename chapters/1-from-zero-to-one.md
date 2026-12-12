# 1. From Zero to One

*2007 first edition · MIPS track · Independent notes*

## Learning goals

After this chapter you should be able to:

- Explain abstraction, discipline, hierarchy, modularity and regularity, and say how each one keeps a large digital design manageable.
- Convert between decimal, binary, octal and hexadecimal; add binary numbers; and encode, decode, add, negate and extend signed numbers in sign/magnitude and two's complement form, spotting carry and overflow.
- Give the truth table and symbol of every basic gate (NOT, BUF, AND, OR, XOR, NAND, NOR, XNOR), including gates with more than two inputs.
- Compute noise margins from VOL, VOH, VIL and VIH, read them off a DC transfer characteristic, and state the static discipline.
- Draw transistor-level CMOS inverters, NAND, NOR and compound (AOI/OAI) gates, and explain pseudo-nMOS gates and transmission gates.
- Calculate dynamic power (α·C·V²·f) and static power (I·V), and use them for battery-life and voltage-scaling questions.

Notation used in all these notes (no maths rendering is assumed): A' means NOT A (books usually draw a bar over A), AB or A·B means A AND B, A + B means A OR B, and A ⊕ B means A XOR B. Binary numbers carry a subscript or prefix when they could be confused with decimal: 1011₂ or 0b1011, 0x2F for hexadecimal, 0o57 for octal.

## 1.1 Plan of study

The book climbs a ladder of abstractions. Chapter 1 starts at voltages and transistors and ends with logic gates. Chapters 2 to 5 build combinational logic, sequential logic, HDL descriptions and arithmetic or memory blocks from those gates. Chapter 6 defines the MIPS instruction set (the programmer's contract). Chapter 7 builds processors that implement MIPS from the blocks of chapters 2 to 5. Chapter 8 adds caches and virtual memory.

Each rung works because the rung below keeps a promise. For example, a gate promises a valid logic level at its output if its inputs are valid, and a flip-flop promises to capture its input if the setup and hold times are met. When something breaks, find the first interface whose promise was not kept. Do not assume that a CPU bug must start at the instruction decoder.

## 1.2 Managing complexity

Modern chips hold billions of transistors. Nobody can reason about them one at a time, so designers use five complementary techniques.

| Technique | Meaning | Digital-design example |
|---|---|---|
| **Abstraction** | Hide details that do not matter at the current level. Use a simpler model (a contract) instead. | A programmer sees MIPS registers and instructions, not transistors. A logic designer sees 0 and 1, not 0.83 V. |
| **Discipline** | Deliberately restrict your design choices so that the parts are easier to combine and analyse. | The *digital discipline* uses only two voltage ranges. The synchronous discipline (chapter 3) puts all state in clocked registers. |
| **Hierarchy** | Divide a system into modules, then divide each module again, until each piece is easy to understand. | Processor → datapath → ALU → 32-bit adder → 1-bit full adder → gates → transistors. |
| **Modularity** | Give each module a well-defined function and interface, so that it can be swapped for another without side effects. | Any 32-bit adder with the same ports can replace a ripple-carry adder: a faster carry-lookahead one, for instance. |
| **Regularity** | Seek uniformity, so that modules can be reused many times. | Design and verify one 1-bit full adder, then place 32 identical copies. A memory array repeats one bit cell millions of times. |

The usual levels of abstraction in a computer system, from bottom to top, are: physics (electrons), devices (transistors, diodes), analog circuits (amplifiers), digital circuits (gates), logic (adders, memories), microarchitecture (datapath and control), architecture (instruction set), operating systems, and application software. This book spans digital circuits to architecture. A good designer understands at least the levels just above and below the one being worked on.

A regular design is also easier to *verify*. You can test the 1-bit full adder exhaustively (8 input rows). Then you check only that the 32 copies are chained correctly (carry-out of bit i feeds carry-in of bit i+1). You do not need to test 2⁶⁴ input pairs of a 32-bit adder.

## 1.3 Digital abstraction

A physical variable such as voltage is continuous. A *digital* system represents information with a finite number of distinct values. A system with N distinguishable states carries

```text
D = log₂ N  bits of information
```

So a binary signal (N = 2) carries 1 bit, a decimal digit (N = 10) carries log₂ 10 ≈ 3.32 bits, and you need ⌈log₂ N⌉ binary signals to encode N different values. For example, 26 letters need ⌈log₂ 26⌉ = ⌈4.70⌉ = 5 bits, and 1000 values need ⌈log₂ 1000⌉ = ⌈9.97⌉ = 10 bits.

Two values are by far the easiest to build and to distinguish reliably. So almost all digital systems are binary. The two values are called 0/1, FALSE/TRUE or LOW/HIGH. Each value is represented by a *range* of voltages, not a single voltage. Small amounts of noise therefore do not change the meaning of a signal. Boolean logic (George Boole, 1854) supplies the mathematics for binary variables.

The digital abstraction is a contract. If a noisy wire carries a valid HIGH into the next stage, that stage must still recognise HIGH and must produce a valid output in turn. When the contract fails, the system is no longer digital and you must reason with analog voltages and timing. Examples are too much noise, a voltage in the forbidden zone, or metastability (chapter 3). Section 1.6 makes the contract precise.

## 1.4 Numbers and bit patterns

### Positional number systems

In base b, a number written with digits dₙ₋₁ … d₁ d₀ has the value

```text
value = dₙ₋₁·bⁿ⁻¹ + … + d₁·b¹ + d₀·b⁰ ,   each digit 0 ≤ dᵢ ≤ b − 1
```

- **Binary** (b = 2): digits are bits. An N-bit unsigned number ranges from 0 to 2ᴺ − 1. The leftmost bit is the *most significant bit* (MSB) and the rightmost is the *least significant bit* (LSB).
- **Hexadecimal** (b = 16): digits 0–9, A=10, B=11, C=12, D=13, E=14, F=15. One hex digit is exactly 4 bits, so you convert by grouping bits in fours from the right.
- **Octal** (b = 8): one octal digit is exactly 3 bits, so you group bits in threes from the right.

Vocabulary: a *nibble* is 4 bits, a *byte* is 8 bits, and a *word* is the natural data size of a processor (32 bits in MIPS). The most and least significant bytes are the leftmost and rightmost bytes of a word.

Powers of two worth memorising: 2¹⁰ = 1024 ≈ 10³ (kilo, K), 2²⁰ ≈ 10⁶ (mega, M), 2³⁰ ≈ 10⁹ (giga, G). So 2³² = 2²·2³⁰ ≈ 4 billion, and a 24-bit address reaches 2⁴·2²⁰ = 16 M locations. In memory sizes, 1 KB normally means 1024 bytes.

### Conversions

- **Any base → decimal:** multiply each digit by its weight and add.
- **Decimal → binary, method 1 (repeated division):** divide by 2 again and again. The remainders, read from last to first, are the bits from MSB to LSB.
- **Decimal → binary, method 2 (subtract powers):** find the largest power of 2 not exceeding the number, write a 1 there, subtract, and repeat.
- **Binary ↔ hex/octal:** group bits in 4s or 3s from the right, padding the left with zeros.
- **Hex ↔ octal:** go through binary.

### Worked example 1: one number in four bases

Convert 2026₁₀ to binary, hexadecimal and octal, then convert 0xB7 to decimal.

```text
Repeated division by 2 (quotient, remainder):
2026/2 = 1013 r 0      ← LSB
1013/2 =  506 r 1
 506/2 =  253 r 0
 253/2 =  126 r 1
 126/2 =   63 r 0
  63/2 =   31 r 1
  31/2 =   15 r 1
  15/2 =    7 r 1
   7/2 =    3 r 1
   3/2 =    1 r 1
   1/2 =    0 r 1      ← MSB
Read the remainders bottom-up:  2026 = 111 1110 1010₂   (11 bits)

Hex, groups of 4 from the right:  0111 1110 1010 → 7 E A → 0x7EA
Octal, groups of 3 from the right: 011 111 101 010 → 3 7 5 2 → 0o3752

Check: 7·256 + 14·16 + 10 = 1792 + 224 + 10 = 2026 ✓
       3·512 + 7·64 + 5·8 + 2 = 1536 + 448 + 40 + 2 = 2026 ✓

0xB7 = 11·16 + 7 = 176 + 7 = 183;  in binary 1011 0111₂.
```

### Binary addition

Add column by column from the LSB, exactly as in decimal. 1 + 1 = 10₂, so write 0 and carry 1, and 1 + 1 + 1 = 11₂, so write 1 and carry 1. An N-bit adder keeps only N result bits. If a carry comes out of the MSB column, the true sum needs N + 1 bits. For *unsigned* numbers this is overflow: the stored result is the true sum minus 2ᴺ.

### Signed numbers

**Sign/magnitude:** the MSB is the sign (0 positive, 1 negative) and the remaining N − 1 bits are the magnitude. The range is −(2ᴺ⁻¹ − 1) … +(2ᴺ⁻¹ − 1). It has two zeros (+0 = 0000 and −0 = 1000), and an ordinary binary adder gives wrong answers when the signs differ. For example, 0011 + 1011 (3 + (−3)) gives 1110, which reads as −6.

**Two's complement:** the MSB has *negative* weight:

```text
value = −bₙ₋₁·2ⁿ⁻¹ + bₙ₋₂·2ⁿ⁻² + … + b₁·2 + b₀
```

The range is −2ᴺ⁻¹ … +2ᴺ⁻¹ − 1. There is one zero, the MSB still acts as a sign bit, and an ordinary unsigned adder adds two's-complement numbers correctly. That is why every modern processor, MIPS included, uses it.

**Negation rule: invert every bit, then add 1.** Here is why it works. For any N-bit x, x + x' = 111…1 = 2ᴺ − 1. So x' + 1 = 2ᴺ − x. An N-bit adder works modulo 2ᴺ, where 2ᴺ − x behaves exactly like −x. A useful shortcut is to copy bits from the LSB up to and including the first 1, then invert all the remaining bits.

The most negative number −2ᴺ⁻¹ (1000…0) has no positive partner. Negating it gives itself back (8 bits: −(−128) → 1000 0000 = −128). Exams love this case.

| 4-bit pattern | Unsigned | Sign/magnitude | Two's complement |
|---|---|---|---|
| 0000 | 0 | +0 | 0 |
| 0011 | 3 | +3 | 3 |
| 0111 | 7 | +7 | 7 |
| 1000 | 8 | −0 | −8 |
| 1011 | 11 | −3 | −5 |
| 1110 | 14 | −6 | −2 |
| 1111 | 15 | −7 | −1 |

Ranges for common widths:

| N | Unsigned | Sign/magnitude | Two's complement |
|---|---|---|---|
| 4 | 0 … 15 | −7 … 7 | −8 … 7 |
| 8 | 0 … 255 | −127 … 127 | −128 … 127 |
| 16 | 0 … 65 535 | −32 767 … 32 767 | −32 768 … 32 767 |
| 32 | 0 … 4 294 967 295 | ±2 147 483 647 | −2 147 483 648 … 2 147 483 647 |

### Overflow rules

- **Unsigned overflow:** a carry out of the MSB.
- **Two's-complement overflow:** the two operands have the *same* sign and the result has the *opposite* sign. Equivalently, the carry *into* the MSB differs from the carry *out of* the MSB. Adding numbers of opposite sign can never overflow, because the true sum lies between the two operands.
- The carry-out bit by itself says nothing about signed overflow. The two flags are independent: either one, both or neither can be set.
- **Subtraction:** A − B = A + B' + 1. In hardware, invert B and feed a carry-in of 1. The same overflow test applies to the actual operands of the addition (A and −B).

### Sign extension and zero extension

To widen a two's-complement number from N to M > N bits, copy the sign bit into all the new upper bits (**sign extension**). This keeps the value. Suppose the old top bit b = 1 carries weight −2ᴺ⁻¹. After one extension step, the new top bit has weight −2ᴺ and the old one has +2ᴺ⁻¹, and −2ᴺ + 2ᴺ⁻¹ = −2ᴺ⁻¹, the same as before. To widen an unsigned number, fill with zeros (**zero extension**). MIPS uses both. `addi` and `lw` sign-extend their 16-bit immediate, while `andi`/`ori` zero-extend it (chapter 6).

### Worked example 2: 8-bit two's complement arithmetic

(a) Encode −77. 77 = 64 + 8 + 4 + 1 = 0100 1101. Invert to get 1011 0010, add 1 to get **1011 0011 = 0xB3**. Check: −128 + 32 + 16 + 2 + 1 = −77 ✓.

(b) Work out each sum, its carry-out and its signed overflow.

```text
   100 + 50:     0110 0100        −100 + (−50):   1001 1100
               + 0011 0010                      + 1100 1110
               = 1001 0110 (c_out 0)            = 1 0110 1010 (c_out 1)
   Result bits read as −106: both operands      Result reads +106: both operands
   positive, result negative → OVERFLOW         negative, result positive → OVERFLOW
   (true 150 > 127). No carry.                  (true −150 < −128). Carry = 1.

   100 + (−50):  0110 0100
               + 1100 1110
               = 1 0011 0010 (c_out 1)  → +50, correct; carry 1 but NO overflow.
```

(c) Sign-extend −77 to 16 bits: 1111 1111 1011 0011 = 0xFFB3. Zero-extending the same byte instead gives 0x00B3 = 179, which is the unsigned reading of 1011 0011.

## 1.5 Logic gates

A *logic gate* computes a Boolean function of one or more binary inputs. Each gate is defined by its truth table.

| A | B | AND (AB) | OR (A+B) | XOR (A⊕B) | NAND (AB)' | NOR (A+B)' | XNOR (A⊕B)' |
|---|---|---|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 0 | 1 | 1 | 1 |
| 0 | 1 | 0 | 1 | 1 | 1 | 0 | 0 |
| 1 | 0 | 0 | 1 | 1 | 1 | 0 | 0 |
| 1 | 1 | 1 | 1 | 0 | 0 | 0 | 1 |

- **NOT** (inverter): Y = A'. Drawn as a triangle with a small circle (a "bubble") on the output. The bubble always means inversion.
- **BUF** (buffer): Y = A. Logically it does nothing. Electrically it restores a weak signal and can drive a large load.
- **AND** is 1 only when all inputs are 1. **OR** is 1 when at least one input is 1.
- **XOR** is 1 when the inputs differ. For more than two inputs, XOR is 1 when an *odd* number of inputs are 1 (a parity function). **XNOR** is 1 when the inputs are equal: it is a 1-bit equality detector.
- **NAND** and **NOR** are AND and OR followed by a bubble. Each one by itself is *functionally complete*: it can build every Boolean function. For NAND: NOT A = NAND(A, A); AND(A, B) = NOT(NAND(A, B)); OR(A, B) = NAND(A', B'), by De Morgan's theorem (chapter 2).
- **Multi-input gates:** an N-input AND, OR, NAND or NOR extends the definition in the obvious way. A 3-input NOR is 1 only for input 000.

There are 2^(2ᴺ) different Boolean functions of N inputs, because each of the 2ᴺ rows can independently be 0 or 1. So there are 4 one-input functions (0, 1, A, A') and 16 two-input functions. The common gates above are just a few of them. To check any gate network, write its truth table and compare it with the specification on every row.

## 1.6 Voltage levels and noise

### Logic levels and noise margins

The supply voltage is VDD (historically 5 V, then 3.3, 2.5, 1.8, 1.2 V and lower as transistors shrank). Ground is 0 V (GND). A gate is specified at two places:

- **Driver (output) guarantees:** for a 0 it produces at most VOL (output-low maximum). For a 1 it produces at least VOH (output-high minimum).
- **Receiver (input) requirements:** it reads 0 for any input up to VIL (input-low maximum) and reads 1 for any input of at least VIH (input-high minimum). Inputs between VIL and VIH are in the *forbidden zone*, where the output is not guaranteed.

```text
 Driver output                 Receiver input
 VDD ┬──────────               ┬────────── VDD
     │ guaranteed 1            │ read as 1
 VOH ┤.............. NMH ......┤ VIH
     │                         │ forbidden zone
 VOL ┤.............. NML ......┤ VIL
     │ guaranteed 0            │ read as 0
 GND ┴──────────               ┴────────── GND

 NMH = VOH − VIH          NML = VIL − VOL
```

The **noise margins** say how much noise can be added to a valid output before the receiver might misread it. Both must be positive for the connection to work, and larger is better. A noise margin of 0.05 V is technically positive but useless in a noisy system. Noise margins describe *static* (DC) compatibility only. They say nothing about delay, ringing, simultaneous-switching noise or metastability.

### Worked example 3: can these two families talk to each other?

Two invented 1.8 V logic families have these specifications (volts):

| Family | VOL | VOH | VIL | VIH |
|---|---|---|---|---|
| P | 0.20 | 1.55 | 0.50 | 1.30 |
| Q | 0.45 | 1.35 | 0.60 | 1.20 |

**P drives Q:** NMH = VOH(P) − VIH(Q) = 1.55 − 1.20 = 0.35 V, and NML = VIL(Q) − VOL(P) = 0.60 − 0.20 = 0.40 V. Both are comfortably positive, so this works.

**Q drives P:** NMH = 1.35 − 1.30 = 0.05 V, and NML = 0.50 − 0.45 = 0.05 V. Both are positive but tiny, so 50 mV of noise could cause an error. In practice you would add a buffer or a level translator.

**Each family driving itself:** P gives NMH = 1.55 − 1.30 = 0.25 V and NML = 0.50 − 0.20 = 0.30 V. Q gives NMH = 1.35 − 1.20 = 0.15 V and NML = 0.60 − 0.45 = 0.15 V.

A classic real case is that a 5 V TTL output can fail to drive a 5 V CMOS input. TTL guarantees only VOH = 2.4 V, but a typical 5 V CMOS input needs VIH ≈ 3.15 V or more, so NMH is negative. Always read the actual data sheets.

### DC transfer characteristics

The DC transfer characteristic (also called the voltage transfer characteristic) plots an inverter's output voltage against its input voltage, with the input changed slowly. An *ideal* inverter switches abruptly at VDD/2. Its output is VDD for inputs below VDD/2 and 0 above, so VIL = VIH = VDD/2, VOH = VDD, VOL = 0 and both margins equal VDD/2. A *real* inverter's output changes smoothly through a steep middle region. The convention is to choose VIL and VIH at the two points where the curve's slope is −1 (the *unity-gain points*). VOH and VOL are the output voltages at those same points: VOH = Vout(VIL) and VOL = Vout(VIH).

Why the slope −1 points? Between them the gain magnitude exceeds 1, so noise on the input is *amplified*. Outside them the gain is below 1, so noise is attenuated. A chain of gates whose inputs stay outside the high-gain region therefore cleans noise up stage by stage. This *restoring* property is what makes digital logic robust. A passive wire or a weak pass transistor does not restore levels.

Example: an inverter has VDD = 3.3 V, and the curve's slope is −1 at Vin = 0.7 V (where Vout = 2.9 V) and at Vin = 1.6 V (where Vout = 0.4 V). Then VIL = 0.7, VIH = 1.6, VOH = 2.9 and VOL = 0.4. So NML = 0.7 − 0.4 = 0.3 V and NMH = 2.9 − 1.6 = 1.3 V. The margins are unequal because the switching point lies below VDD/2.

### The static discipline

> Given logically valid inputs, every circuit element must produce logically valid outputs.

The static discipline is the rule that keeps the digital abstraction honest. Every element connected together must use the same (or compatible) logic levels, which is why chips are grouped into *logic families*: 5 V TTL and CMOS, 3.3 V LVTTL and LVCMOS, and so on. By following the discipline you give up some freedom, such as using an analog amplifier stage in the middle of a logic path, in exchange for composability.

## 1.7 CMOS switches

### Semiconductor background (just enough)

- **Silicon** is a group IV element and a poor conductor when pure. *Doping* adds impurities. Group V atoms (arsenic, phosphorus) give extra free electrons and make **n-type** silicon. Group III atoms (boron) give "holes" and make **p-type** silicon.
- A **diode** is a p–n junction. It conducts when the p side (anode) is at a higher voltage than the n side (cathode), and it blocks the other way.
- A **capacitor** is two conductors separated by an insulator. It stores charge Q = C·V. Charging it from 0 to V through a resistance draws energy C·V² from the supply. Half of that, ½·C·V², is stored and half is lost as heat in the resistance. Every wire and gate input is a capacitor, which is why switching costs energy (section 1.8) and time.
- A **MOSFET** (metal-oxide-semiconductor field-effect transistor) has a gate (polysilicon or metal) on a thin insulating oxide (SiO₂) above a channel region between two terminals, the source and the drain. The gate voltage controls whether a conducting channel forms. The gate draws essentially no DC current.

### nMOS and pMOS as switches

| Transistor | Built in | Turns ON when | Passes well | Passes poorly |
|---|---|---|---|---|
| nMOS | p-type substrate (body tied to GND) | gate = 1 (gate–source voltage above threshold Vt) | 0 (a "strong 0") | 1: the output only reaches about VDD − Vt (a "weak 1") |
| pMOS | n-well (body tied to VDD) | gate = 0 (drawn with a bubble on the gate) | 1 (a "strong 1") | 0: the output only falls to about \|Vt\| (a "weak 0") |

Why does nMOS give a weak 1? When an nMOS tries to pull its output up toward VDD, the output acts as its source. As the output rises, the gate–source voltage shrinks. When it reaches Vt the transistor turns off, leaving the output stuck at about VDD − Vt. The mirror argument applies to pMOS pulling down. So nMOS transistors belong in the network that pulls *down* to GND, and pMOS transistors belong in the network that pulls *up* to VDD.

### Static CMOS gates

A static CMOS gate has a **pull-up network** of pMOS transistors between VDD and the output, and a **pull-down network** of nMOS transistors between the output and GND. The two networks are *complementary*:

- Transistors in **series** in one network appear in **parallel** in the other, and vice versa.
- For every input combination exactly one network conducts. The output is therefore always driven to a strong 0 or a strong 1, and no static current flows from VDD to GND (apart from leakage).
- If both networks conducted, the result would be *contention*: an illegal value X and a large current. If neither conducted, the output would *float* (Z). A correct static CMOS gate does neither.

Design recipe for an inverting function Y = F' where F uses only AND and OR of uncomplemented inputs:

1. **Pull-down network:** build F from nMOS, with AND as series and OR as parallel. The pull-down conducts, making Y = 0, exactly when F = 1.
2. **Pull-up network:** take the *dual*, with AND as parallel and OR as series, built from pMOS. By De Morgan's theorem it conducts exactly when F = 0.
3. A gate built this way is always *inverting* (NAND, NOR, AOI, OAI). For a non-inverting function such as AND, add an inverter: AND2 = NAND2 + NOT, 4 + 2 = 6 transistors.

```text
 Inverter (2 transistors)          NAND2 (4 transistors)
        VDD                              VDD        VDD
         |                                |          |
   A --o| P1                         A --o| P1  B --o| P2   pMOS in parallel
         |                                |          |
         +---- Y                          +----+-----+
         |                                     +-------- Y
   A ---| N1                              A ---| N1         nMOS in series
         |                                     |
        GND                               B ---| N2
                                               |
                                              GND

 NOR2 (4 transistors): pMOS P1, P2 in SERIES from VDD to Y;
                       nMOS N1, N2 in PARALLEL from Y to GND.
```

Check NAND2: if A = B = 1, both series nMOS are on and both pMOS are off, so Y = 0. If either input is 0, the series path is broken and the corresponding parallel pMOS is on, so Y = 1. This matches (AB)'. For an N-input NAND or NOR use 2N transistors. In practice, more than about four transistors in series gets slow, so wide gates are built as trees.

**Compound gates** (AND-OR-INVERT, AOI, and OR-AND-INVERT, OAI) implement a whole inverted sum-of-products or product-of-sums as one gate. They use fewer transistors and less delay than separate gates.

### Worked example 4: transistor-level compound gate

Design Y = ((A + B)·C)' (an OAI21 gate) and verify it.

1. F = (A + B)·C. The pull-down network is (nA ∥ nB) in series with nC, where ∥ means "in parallel". It conducts when (A = 1 or B = 1) and C = 1.
2. The dual pull-up network is (pA in series with pB) in parallel with pC. It conducts when (A = 0 and B = 0) or C = 0.
3. Check complementarity. The pull-up conducts when A'B' + C' = ((A + B)C)' by De Morgan, which is exactly when the pull-down does not.

```text
        VDD ─────────┬───────────┐
                     │           │
               A --o| pA   C --o| pC
                     │           │
               B --o| pB         │
                     │           │
        Y ───────────┴─────┬─────┘
                     ┌─────┴─────┐
               A ---| nA   B ---| nB
                     └─────┬─────┘
               C ---| nC
                     │
                    GND
```

| A B C | pull-down on? | pull-up on? | Y |
|---|---|---|---|
| 0 0 0 | no | yes (pA, pB series; also pC) | 1 |
| 0 0 1 | no (A ∥ B open) | yes (pA, pB) | 1 |
| 0 1 0 | no (C off) | yes (pC) | 1 |
| 0 1 1 | yes (nB, nC) | no | 0 |
| 1 0 0 | no | yes (pC) | 1 |
| 1 0 1 | yes (nA, nC) | no | 0 |
| 1 1 0 | no | yes (pC) | 1 |
| 1 1 1 | yes | no | 0 |

That is 6 transistors, against 10 for an OR2 (6) plus a NAND2 (4). Exactly one network conducts in every row. The same procedure gives AOI22, Y = (AB + CD)', with 8 transistors. Its pull-down is (nA–nB series) ∥ (nC–nD series), and its pull-up is (pA ∥ pB) in series with (pC ∥ pD). (These networks were checked row by row with a small switch-level model.)

### Pseudo-nMOS gates

A pseudo-nMOS gate replaces the whole pMOS pull-up network with **one weak pMOS whose gate is tied to GND**, so it is always on. The nMOS pull-down network is the same as in static CMOS.

- If the pull-down network is off, the weak pMOS pulls Y up to a strong 1.
- If the pull-down network is on, it is designed to be much stronger than the weak pMOS (a *ratioed* design), so Y is pulled near 0. Y does not reach exactly 0, so VOL is somewhat above GND.
- **Cost:** while the output is low, current flows continuously from VDD through the pMOS and the pull-down network. That is *static power*, wasted even when nothing switches.
- **Benefit:** an N-input gate needs only N + 1 transistors instead of 2N, and there is no slow series pMOS stack. Pseudo-nMOS is attractive for wide NOR gates, where the N nMOS transistors are in parallel. This is how programmable logic arrays and some memory decoders were built.

### Transmission gates

An nMOS passes 0 well and a pMOS passes 1 well, so put one of each **in parallel**, driving the nMOS gate with EN and the pMOS gate with EN'. This is a *transmission gate* (pass gate).

- EN = 1: both transistors are on, and A is connected to B with strong 0s *and* strong 1s, in either direction (the gate is bidirectional).
- EN = 0: both are off, so A and B are disconnected and B floats (Z) unless something else drives it.
- Two transmission gates with opposite enables make a compact 2:1 multiplexer (chapter 2), and tristate outputs use the same idea.
- A transmission gate is not restoring: it passes along whatever level, and whatever noise, it receives.

## 1.8 Power

Power is energy per unit time. A chip consumes power in two ways.

**Dynamic power** comes from charging and discharging capacitance (gate inputs and wires). Each 0→1 transition of a node with capacitance C draws energy C·VDD² from the supply. Half of it is stored on the capacitor and later dumped to ground on the 1→0 transition, and half is dissipated in the pull-up on the way. With clock frequency f and **activity factor α** (the average number of 0→1 transitions per node per clock cycle),

```text
P_dynamic = α · C · VDD² · f
```

A clock signal rises once per cycle, so α = 1. A data signal that toggles every cycle (0, 1, 0, 1, …) rises every other cycle, so α = ½, which gives the commonly quoted form ½·C·VDD²·f. Typical logic has α around 0.1 or less. C in the formula is the *total* capacitance of the nodes being counted.

**Static power** flows even when nothing switches: transistor *leakage* current, plus any intentional DC current such as a pseudo-nMOS gate whose output is low.

```text
P_static = I_DD(static) · VDD          P_total = P_dynamic + P_static
Energy  = Power × time                 battery life = battery energy / P_total
```

Lowering VDD saves power quadratically in the dynamic term. But transistors then switch more slowly, so f usually has to drop as well, and lower thresholds increase leakage. Clock gating (stopping the clock to idle blocks, which makes α ≈ 0) and power gating (cutting the supply to idle blocks, which removes their leakage) are the standard techniques.

### Worked example 5: battery life and voltage scaling

A small processor runs at VDD = 1.0 V and f = 500 MHz. Its total switched capacitance is C = 50 nF with average activity α = 0.1. Leakage is 100 mA. It runs from a 10 Wh battery.

```text
P_dynamic = 0.1 × 50×10⁻⁹ F × (1.0 V)² × 500×10⁶ Hz = 2.5 W
P_static  = 0.100 A × 1.0 V                         = 0.1 W
P_total   = 2.6 W
Battery life = 10 Wh / 2.6 W ≈ 3.85 h
```

Now scale to VDD = 0.8 V and f = 400 MHz, assuming leakage falls to 80 mA:

```text
P_dynamic = 0.1 × 50×10⁻⁹ × 0.8² × 400×10⁶ = 1.28 W   (= 2.5 × 0.64 × 0.8 = 0.512 of before)
P_static  = 0.080 × 0.8 = 0.064 W
P_total   = 1.344 W  →  battery life = 10 / 1.344 ≈ 7.44 h
```

A 20 % cut in both voltage and frequency roughly halves the power and nearly doubles the battery life, while performance drops by only 20 %. Note that energy per clock cycle fell from 2.6 W / 500 MHz = 5.2 nJ to 1.344 W / 400 MHz = 3.36 nJ.

## 1.9 Review

Why can E + 3 be both an unsigned carry and no signed overflow in a four-bit adder? Read E as 14 and as −2. The wrapped result is 1, and only the unsigned interpretation overflows.

```text
  1110        unsigned 14     signed −2
+ 0011        unsigned  3     signed +3
= 1 0001      carry-out 1, kept bits 0001 = 1
```

Unsigned: the true sum 17 needs 5 bits, so the carry-out signals overflow and the kept bits are 17 − 16 = 1. Signed: the operands have opposite signs, so overflow is impossible, and (−2) + 3 = 1 is correct.

## Common mistakes / exam traps

- **Carry is not overflow.** Unsigned overflow is the carry-out. Two's-complement overflow is "same-sign operands, opposite-sign result" (equivalently, carry into MSB ≠ carry out of MSB). Check whichever one the question asks about.
- **The bits don't know their type.** 0xFE is 254 unsigned and −2 in 8-bit two's complement. Always state the width and the interpretation.
- **Negating the most negative number** overflows: −(−2ᴺ⁻¹) does not fit.
- **Two's-complement range is asymmetric** (−8 … 7 for 4 bits), while sign/magnitude is symmetric with two zeros (−7 … 7).
- **Zero extension of a negative number** changes its value. 1011 (−5) zero-extended to 8 bits is 0000 1011 = +11.
- **Hex/octal grouping starts at the LSB.** Pad on the left, never on the right.
- **Noise margins:** NMH = VOH − VIH (driver's VOH, receiver's VIH) and NML = VIL − VOL. Mixing up which family supplies which number is the most common error. A negative margin means the pair is incompatible.
- **VIL and VIH from a transfer curve** are at the slope −1 points, not at VDD/2 (that is only the ideal case).
- **nMOS belongs in the pull-down and pMOS in the pull-up.** nMOS passes a weak 1 and pMOS passes a weak 0.
- **Series ↔ parallel duality.** If NAND's nMOS are in series, its pMOS are in parallel. Single-stage CMOS gates are inverting, so AND and OR each cost an extra inverter.
- **Pseudo-nMOS burns static power whenever the output is low**, and its VOL is not exactly 0.
- **Activity factor:** a clock has α = 1, and a signal toggling every cycle has α = ½. Don't use ½CV²f for a clock.
- **Power scales as V²**, so halving V alone cuts dynamic power to ¼. Halving both V and f cuts it to ⅛.

## Summary / cheat sheet

```text
Information:  D = log₂ N bits;  need ⌈log₂ N⌉ bits for N values;  2^(2^N) functions of N inputs
Unsigned N bits:        0 … 2ᴺ − 1
Sign/magnitude:         −(2ᴺ⁻¹ − 1) … 2ᴺ⁻¹ − 1   (two zeros)
Two's complement:       −2ᴺ⁻¹ … 2ᴺ⁻¹ − 1,  value = −bₙ₋₁2ⁿ⁻¹ + Σ bᵢ2ⁱ
Negate:                 invert all bits, add 1     A − B = A + B' + 1
Unsigned overflow:      carry out of MSB
Signed overflow:        same-sign inputs, opposite-sign result  (c_in,MSB ⊕ c_out,MSB)
Sign extend:            copy MSB;  zero extend: pad 0s
Hex = 4 bits/digit, octal = 3 bits/digit;  2¹⁰≈10³, 2²⁰≈10⁶, 2³⁰≈10⁹

Noise margins:          NMH = VOH − VIH,  NML = VIL − VOL   (both > 0 required)
Transfer curve:         VIL, VIH at slope −1;  VOH = Vout(VIL), VOL = Vout(VIH)
Static discipline:      valid inputs ⇒ valid outputs

nMOS: on when gate=1, strong 0, in pull-down.  pMOS: on when gate=0, strong 1, in pull-up.
Static CMOS: series in PDN ⇔ parallel in PUN;  N-input NAND/NOR = 2N transistors
Pseudo-nMOS: weak always-on pMOS + nMOS PDN; N+1 transistors; static power when Y=0
Transmission gate: nMOS(EN) ∥ pMOS(EN'); passes 0 and 1 strongly; off ⇒ Z

P_dyn = α C VDD² f  (clock α=1; toggling data α=½)   P_static = I_leak VDD
Energy = P·t;   battery life = E_battery / P_total
```

## Worked examples

Use the [paired experiments](../examples/README.md#bits) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

## Practice problems

**1. (Recall)** (a) How many bits are needed to give a unique ID to each of 300 sensors? (b) What is the range of a 12-bit two's-complement number, and of a 12-bit sign/magnitude number?

**Solution.** (a) ⌈log₂ 300⌉: 2⁸ = 256 < 300 ≤ 512 = 2⁹, so 9 bits. (b) Two's complement: −2¹¹ … 2¹¹ − 1 = −2048 … 2047. Sign/magnitude: −(2¹¹ − 1) … 2¹¹ − 1 = −2047 … 2047, with two representations of zero.

**2. (Conversions)** Convert 0x3C9 to binary, octal and decimal. Then convert 0o517 to hexadecimal.

**Solution.** 0x3C9 = 0011 1100 1001₂ = 11 1100 1001₂. Regroup in threes from the right: 001 111 001 001 → 0o1711. Decimal: 3·256 + 12·16 + 9 = 768 + 192 + 9 = 969. Check the octal: 1·512 + 7·64 + 1·8 + 1 = 512 + 448 + 8 + 1 = 969 ✓. For 0o517: 101 001 111₂ = 1 0100 1111₂, regrouped in fours, → 0x14F. Check: 5·64 + 1·8 + 7 = 335 and 1·256 + 4·16 + 15 = 335 ✓.

**3. (Signed addition)** In 6-bit two's complement, compute (a) −19 + (−17) and (b) 19 + (−17). For each, give the result bits, the carry-out, and whether signed overflow occurred.

**Solution.** 19 = 010011, so −19 = 101100 + 1 = 101101. 17 = 010001, so −17 = 101110 + 1 = 101111. (a) 101101 + 101111 = 1 011100: carry-out 1, kept bits 011100 = +28. Both operands are negative and the result is positive, so this is **overflow**. The true sum −36 is below the 6-bit minimum −32, and indeed −36 + 64 = 28. (b) 010011 + 101111 = 1 000010: carry-out 1, result 000010 = +2, which is correct. The operands have opposite signs, so there is no overflow, even though the carry is 1.

**4. (Extension)** The byte 0xA5 is loaded into a 16-bit register. What value does the register hold, in hex and in decimal, if the load (a) sign-extends or (b) zero-extends?

**Solution.** 0xA5 = 1010 0101, and its MSB is 1. (a) Sign extension gives 0xFFA5. As two's complement: 0xA5 = −128 + 32 + 4 + 1 = −91, and 0xFFA5 is also −91 (65 445 − 65 536). (b) Zero extension gives 0x00A5 = 165. The two loads agree only when the MSB is 0.

**5. (Noise margins and the transfer curve)** An inverter powered at 1.2 V has unity-gain points at (Vin, Vout) = (0.40 V, 1.05 V) and (0.70 V, 0.12 V). (a) Find VIL, VIH, VOH, VOL and both noise margins when it drives an identical inverter. (b) The same inverter must drive a receiver with VIL = 0.35 V and VIH = 0.85 V. Is that safe?

**Solution.** (a) VIL = 0.40 V and VIH = 0.70 V. VOH = Vout at VIL = 1.05 V and VOL = Vout at VIH = 0.12 V. NMH = 1.05 − 0.70 = 0.35 V and NML = 0.40 − 0.12 = 0.28 V. (b) NMH = 1.05 − 0.85 = 0.20 V and NML = 0.35 − 0.12 = 0.23 V. Both are positive, so the connection is statically safe, with smaller margins than in (a).

**6. (Transistor-level design)** (a) Draw a 3-input CMOS NOR and give its transistor count. (b) Design Y = ((A + B)·(C + D))' at transistor level and count the transistors. (c) How many transistors does a 3-input AND take in static CMOS?

**Solution.** (a) Pull-down: three nMOS in parallel from Y to GND (any input high pulls Y low). Pull-up: three pMOS in series from VDD to Y (only A = B = C = 0 connects Y to VDD). That is 6 transistors. (b) F = (A + B)(C + D). The pull-down is (nA ∥ nB) in series with (nC ∥ nD). The dual pull-up is (pA series pB) in parallel with (pC series pD). That is 8 transistors (an OAI22 gate). Check one row: A = 1, C = 1. The pull-down path nA → nC conducts. In the pull-up, both series pairs are broken (pA and pC are off), so Y = 0 = ((1)(1))' ✓. (c) NAND3 (6) + inverter (2) = 8.

**7. (Pseudo-nMOS static power)** A decoder uses 10 000 pseudo-nMOS NOR gates at VDD = 1.2 V. When a gate's output is low, its weak pMOS carries 50 µA. On average 75 % of the outputs are low. Find the static power. What would it be in static CMOS (ignoring leakage)?

**Solution.** P = N × fraction low × I × VDD = 10 000 × 0.75 × 50×10⁻⁶ A × 1.2 V = 0.45 W. In static CMOS no DC path exists from VDD to GND in either output state, so the static power apart from leakage is 0. The price is 2N instead of N + 1 transistors per gate, and a slow series pMOS stack in each NOR.

**8. (Power scaling and battery life)** A chip draws 3 W of dynamic power and 0.2 W of static power at 1.1 V, 1 GHz. (a) Estimate the dynamic power at 0.9 V, 750 MHz with the same α and C. (b) With static power unchanged, how much longer does a 15 Wh battery last in the slower mode?

**Solution.** (a) Dynamic power scales as V²·f: 3 W × (0.9/1.1)² × (750/1000) = 3 × 0.6694 × 0.75 ≈ 1.506 W. (b) Before: 15 / 3.2 ≈ 4.69 h. After: 15 / (1.506 + 0.2) = 15 / 1.706 ≈ 8.79 h. The battery lasts about 4.1 h longer, roughly 1.9 times as long.

**9. (Concept)** Why can't a single nMOS transistor serve as a general-purpose switch for passing logic values? What fixes it?

**Solution.** When an nMOS passes a 1, its output rises only until the gate–source voltage falls to Vt, so the output stops near VDD − Vt (a weak 1). That reduces noise margins and may be read as invalid by the next gate. A pMOS has the mirror problem with 0. A transmission gate puts an nMOS and a pMOS in parallel with complementary enables, so whichever level is passed, one of the two transistors passes it strongly.

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
