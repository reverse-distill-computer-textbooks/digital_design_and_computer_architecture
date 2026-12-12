# 6. Architecture

*2007 first edition · MIPS track · Independent notes*

## Learning goals

After this chapter you should be able to:

- Explain the difference between an architecture (the programmer-visible contract) and a microarchitecture, and state the four MIPS design principles with an example of each.
- Write MIPS32 assembly for C fragments: arithmetic, logic, shifts, 32-bit constants, multiply/divide, `if`/`else`, loops, word and byte arrays, and procedure calls that follow the register and stack conventions (including recursion, more than four arguments and local variables).
- Encode any R-, I- or J-type instruction into a 32-bit word and decode a word back into assembly, field by field, and read a short program from its hex dump.
- Compute branch targets (PC-relative) and jump targets (pseudo-direct) in both directions, and know their reach.
- Describe how a program is compiled, assembled, linked and loaded, and where code, globals, heap and stack live in the MIPS memory map.
- Use pseudoinstructions, explain exceptions (Cause, EPC, handler), choose correctly between signed and unsigned instructions, use the basic floating-point instructions, and contrast MIPS with IA-32.

Registers and instructions are written in `code` font with their conventional MIPS names. Every encoding below was checked against an independent assembler (LLVM's `llvm-mc` for MIPS32), and every program was run in a small MIPS interpreter written for these notes (branches without delay slots, big-endian memory).

## 6.1 ISA contract

An **instruction set architecture (ISA)**, or simply *architecture*, is the contract between software and hardware. It defines:

- the **architectural state**: for MIPS32 the 32 general-purpose 32-bit registers, the program counter `PC`, the multiply/divide registers `HI` and `LO`, the byte-addressed memory, and (if present) the 32 floating-point registers of coprocessor 1;
- the **instructions**, their binary encodings, and exactly how each one changes the state;
- conventions that are not hardware but that every program must follow to interoperate (register usage, stack layout, memory map).

A **microarchitecture** is one particular hardware organisation that implements the contract: single-cycle, multicycle or pipelined (Chapter 7), with any cache arrangement (Chapter 8). Many microarchitectures can implement one architecture, and a correct program must never depend on cycle-level internals that the contract does not promise.

MIPS is a **RISC** (reduced instruction set computer) architecture: few, simple, fixed-length (32-bit) instructions; a **load/store** design (only loads and stores touch memory, arithmetic works on registers); and many registers. IA-32 (section 6.8) is the classic **CISC** contrast.

### The four design principles

| Principle | What it means | Where MIPS shows it |
| --- | --- | --- |
| 1. Simplicity favors regularity | Uniform formats are easier to decode and to build in hardware. | Every arithmetic instruction has the same form: one destination, two sources. The register fields `rs` and `rt` sit in the same bit positions in every format. |
| 2. Make the common case fast | Spend hardware on what programs do most; build rare operations from simple ones. | Only simple instructions are provided; register operands are the norm; small constants fit inside the instruction (immediates), so no memory load is needed for them. |
| 3. Smaller is faster | A small structure has short wires and few levels of selection. | Only 32 registers (5-bit register fields) rather than hundreds; registers are much faster than memory. |
| 4. Good design demands good compromises | One rule cannot fit every need, so trade off carefully. | A single 32-bit instruction length, but three formats (R, I, J) so that 16-bit constants and 26-bit jump fields still fit. |

## 6.2 Assembly

**Assembly language** is the human-readable form of machine instructions. Each line holds at most one instruction: a **mnemonic** followed by operands, destination first.

```asm
add  $s0, $s1, $s2     # $s0 = $s1 + $s2
sub  $t0, $s0, $s3     # $t0 = $s0 - $s3
```

Everything after `#` is a comment. A **label** such as `loop:` names the address of the next instruction or data item.

A C statement usually becomes several instructions. For `x = a + b - c` with `a`, `b`, `c`, `x` in `$s1`, `$s2`, `$s3`, `$s0`:

```asm
add  $t0, $s1, $s2     # t0 = a + b   (a temporary holds the partial result)
sub  $s0, $t0, $s3     # x  = t0 - c
```

Operands come from three places: **registers**, **memory** and **constants (immediates)**.

### Operands: registers

MIPS has 32 registers of 32 bits. The hardware treats them identically except register 0; the names describe the *software convention*.

| Name | Number | Use |
| --- | --- | --- |
| `$0` (`$zero`) | 0 | always reads 0; writes are discarded |
| `$at` | 1 | assembler temporary (used by pseudoinstruction expansions) |
| `$v0`–`$v1` | 2–3 | procedure return values |
| `$a0`–`$a3` | 4–7 | procedure arguments |
| `$t0`–`$t7` | 8–15 | temporaries (not preserved across calls) |
| `$s0`–`$s7` | 16–23 | saved variables (preserved across calls) |
| `$t8`–`$t9` | 24–25 | more temporaries |
| `$k0`–`$k1` | 26–27 | reserved for the operating system (exception handler) |
| `$gp` | 28 | global pointer |
| `$sp` | 29 | stack pointer |
| `$fp` | 30 | frame pointer |
| `$ra` | 31 | return address (written by `jal`) |

You need the numbers for encoding. Shortcut: `$aN` = 4+N, `$tN` = 8+N for N ≤ 7, `$sN` = 16+N, `$sp` = 29, `$ra` = 31.

### Operands: memory

Most data lives in memory. MIPS memory is **byte-addressed**: every byte has its own 32-bit address, and a 32-bit **word** occupies four consecutive bytes. Word addresses are therefore multiples of 4: word *k* is at byte address 4*k*.

Only loads and stores touch memory, using **base + displacement** addressing:

```asm
lw   $t0, 8($s0)       # t0 = Mem[$s0 + 8]       (load word)
sw   $t0, -4($sp)      # Mem[$sp - 4] = t0       (store word)
lb   $t1, 3($a0)       # t1 = sign-extended byte at $a0 + 3
lbu  $t1, 3($a0)       # t1 = zero-extended byte at $a0 + 3
sb   $t1, 0($a1)       # store the low 8 bits of t1
```

The displacement is a signed 16-bit constant (−32768 … +32767). **Alignment:** `lw`/`sw` need an address that is a multiple of 4 and `lh`/`lhu`/`sh` a multiple of 2; a misaligned access causes an exception.

**Endianness** decides which byte of a word sits at the lowest address. **Big-endian**: the most significant byte is at the word's address. **Little-endian**: the least significant byte is. MIPS processors can be built or configured either way. It matters only when the same memory is accessed both as words and as bytes.

**Worked example (endianness).** `sw` stores `0x89ABCDEF` at address `0x100`; then `lb $t0, 0x101($0)` executes.

| Address | 0x100 | 0x101 | 0x102 | 0x103 |
| --- | --- | --- | --- | --- |
| Big-endian | 89 | AB | CD | EF |
| Little-endian | EF | CD | AB | 89 |

Big-endian: the byte is `0xAB` = 1010 1011, top bit 1, so `lb` sign-extends: `$t0 = 0xFFFFFFAB`. Little-endian: the byte is `0xCD`, so `$t0 = 0xFFFFFFCD`. With `lbu` the results are `0x000000AB` and `0x000000CD`.

### Operands: constants (immediates)

Small constants are so common that they are encoded inside the instruction (principle 2):

```asm
addi $s0, $s0, 4       # s0 = s0 + 4
addi $t0, $zero, -7    # t0 = -7      (the usual way to load a small constant)
andi $t1, $t0, 0xFF    # keep the low 8 bits
```

The immediate is 16 bits. For arithmetic (`addi`, `addiu`, `slti`, `sltiu`) and for load/store displacements it is **sign-extended** to 32 bits (range −32768 … 32767). For the logical instructions `andi`, `ori`, `xori` it is **zero-extended** (range 0 … 65535). There is no `subi`: use `addi` with a negative constant.

## 6.3 Instruction encoding

**Machine language** is the binary form. Every MIPS instruction is exactly 32 bits, in one of three formats (bit 31 on the left):

```text
         31    26 25   21 20   16 15   11 10    6 5     0
R-type:  |  op   |  rs   |  rt   |  rd   | shamt | funct |    6 5 5 5 5 6
I-type:  |  op   |  rs   |  rt   |      immediate        |    6 5 5 16
J-type:  |  op   |             address (26 bits)         |    6 26
```

- **R-type** (register): `op` = 0 for all of them; the operation is chosen by `funct`. `rs` and `rt` are the sources, `rd` the destination, `shamt` the shift amount (0 except for constant shifts). Assembly order: `add rd, rs, rt`.
- **I-type** (immediate): `op` selects the instruction. `rs` is a source (the base register for loads and stores). `rt` is the *destination* for `addi`, `lw`, `lui` and similar, but a *second source* for `sw`, `beq` and `bne`. Assembly order: `addi rt, rs, imm`, `lw rt, imm(rs)`, `beq rs, rt, label`.
- **J-type** (jump): `op` = 2 (`j`) or 3 (`jal`) and a 26-bit word-address field.

The usual source of mistakes is **field order**: in R-type assembly the destination is written first, but in the word it is the *third* register field. For constant shifts the source register goes in `rt` (with `rs` = 0), and for variable shifts `sllv rd, rt, rs` the shift-amount register is `rs`.

Codes you should know (decimal; the full list is in [Appendix B](b-mips-instructions.md)):

| R-type funct (op = 0) | | I/J-type op | |
| --- | --- | --- | --- |
| `sll` 0, `srl` 2, `sra` 3 | `sllv` 4, `srlv` 6, `srav` 7 | `j` 2, `jal` 3 | `beq` 4, `bne` 5, `blez` 6, `bgtz` 7 |
| `jr` 8, `jalr` 9 | `syscall` 12, `break` 13 | `addi` 8, `addiu` 9 | `slti` 10, `sltiu` 11 |
| `mfhi` 16, `mthi` 17, `mflo` 18, `mtlo` 19 | `mult` 24, `multu` 25, `div` 26, `divu` 27 | `andi` 12, `ori` 13, `xori` 14 | `lui` 15 |
| `add` 32, `addu` 33, `sub` 34, `subu` 35 | `and` 36, `or` 37, `xor` 38, `nor` 39 | `lb` 32, `lh` 33, `lw` 35 | `lbu` 36, `lhu` 37 |
| `slt` 42, `sltu` 43 | | `sb` 40, `sh` 41, `sw` 43 | `lwc1` 49, `swc1` 57 |

In hex: `add` = 0x20, `slt` = 0x2A, `lw` = 0x23, `sw` = 0x2B.

### Worked example 6.1: encoding (assembly → hex)

**(a) `sub $t2, $s3, $a1`** — R-type, funct 34.

```text
field   op      rs($s3)  rt($a1)  rd($t2)  shamt   funct(34)
value   0       19       5        10       0       34
bits    000000  10011    00101    01010    00000   100010

regroup in 4s: 0000 0010 0110 0101 0101 0000 0010 0010
hex:              0    2    6    5    5    0    2    2   = 0x02655022
```

**(b) `lw $t4, -12($sp)`** — I-type, op 35; `rs` is the base `$sp` (29), `rt` is the destination `$t4` (12). −12 in 16-bit two's complement: 12 = 0000 0000 0000 1100, invert to 1111 1111 1111 0011, add 1: 1111 1111 1111 0100 = `0xFFF4`.

```text
field   op(35)  rs($sp)  rt($t4)  imm(-12)
bits    100011  11101    01100    1111111111110100
4s:     1000 1111 1010 1100 1111 1111 1111 0100        = 0x8FACFFF4
```

**(c) `sll $v0, $s5, 6`** — R-type with funct 0; the source goes in `rt`, `rs` is 0, the constant in `shamt`.

```text
field   op      rs    rt($s5)  rd($v0)  shamt(6)  funct(0)
bits    000000  00000 10101    00010    00110     000000
4s:     0000 0000 0001 0101 0001 0001 1000 0000        = 0x00151180
```

### Worked example 6.2: decoding (hex → assembly)

Method: write the word in binary and read the 6-bit `op`. If `op` = 0 it is R-type: split 6/5/5/5/5/6 and look up `funct`. If `op` is 2 or 3 it is J-type. Otherwise (apart from the special opcodes 1, 16, 17, 28 listed in Appendix B) it is I-type: split 6/5/5/16.

**(a) `0x02A9682A`**

```text
binary  0000 0010 1010 1001 0110 1000 0010 1010
split   000000 10101 01001 01101 00000 101010
        op=0   rs=21 rt=9  rd=13 sh=0  funct=42
```

op 0, funct 42 is `slt`; rs = 21 = `$s5`, rt = 9 = `$t1`, rd = 13 = `$t5`: **`slt $t5, $s5, $t1`**.

**(b) `0x8E4AFFF8`**

```text
binary  1000 1110 0100 1010 1111 1111 1111 1000
split   100011 10010 01010 1111111111111000
        op=35  rs=18 rt=10 imm=0xFFF8
```

op 35 is `lw`; base rs = 18 = `$s2`; destination rt = 10 = `$t2`; `0xFFF8` has its top bit set, so it is negative: −(0x10000 − 0xFFF8) = −8. **`lw $t2, -8($s2)`**.

### Interpreting machine code: worked example 6.3

A procedure is loaded at `0x00400000`. Its memory dump is:

```text
00400000: 00001021
00400004: 10800004
00400008: 30880001
0040000C: 00481021
00400010: 00042042
00400014: 08100001
00400018: 03E00008
```

| Address | Word | Fields | Assembly |
| --- | --- | --- | --- |
| 00400000 | 00001021 | op 0, rs 0, rt 0, rd 2, funct 33 | `addu $v0, $zero, $zero` |
| 00400004 | 10800004 | op 4, rs 4, rt 0, imm 4 | `beq $a0, $zero, done`: target 0x00400008 + 4·4 = 0x00400018 |
| 00400008 | 30880001 | op 12, rs 4, rt 8, imm 1 | `andi $t0, $a0, 1` |
| 0040000C | 00481021 | op 0, rs 2, rt 8, rd 2, funct 33 | `addu $v0, $v0, $t0` |
| 00400010 | 00042042 | op 0, rs 0, rt 4, rd 4, shamt 1, funct 2 | `srl $a0, $a0, 1` |
| 00400014 | 08100001 | op 2, addr 0x0100001 | `j loop`: target 0x0100001 × 4 = 0x00400004 |
| 00400018 | 03E00008 | op 0, rs 31, funct 8 | `jr $ra` |

Meaning: `v0 = 0; while (a0 != 0) { v0 += a0 & 1; a0 >>= 1; } return v0;` — it counts the 1 bits of `$a0` (a population count). Run with `$a0 = 0xB6` (1011 0110) it returns `$v0 = 5`.

### The stored program

Instructions are just 32-bit words, so they live in the same memory as data. This is the **stored-program** concept: to run a different program you load different words, without rewiring anything. The processor repeats one loop:

1. **Fetch** the word at address `PC`.
2. **Decode** it (read `op`, `funct`, register fields).
3. **Execute** it, updating registers and/or memory.
4. Update `PC`: normally `PC + 4`; a taken branch or a jump writes a new address instead.

The program in example 6.3 sits in memory as seven consecutive words starting at `0x00400000`, the conventional start of the text segment (section 6.6).

## 6.4 Programming

### Arithmetic and logical instructions

| Instruction | Meaning | Notes |
| --- | --- | --- |
| `add rd, rs, rt` / `sub` | rd = rs ± rt | traps on signed overflow |
| `addu` / `subu` | same, never traps | what C compilers normally emit |
| `addi rt, rs, imm` / `addiu` | rt = rs + SignExt(imm) | `addiu` also sign-extends |
| `and`, `or`, `xor`, `nor` | bitwise | `nor rd, rs, $0` = NOT rs |
| `andi`, `ori`, `xori` | bitwise with ZeroExt(imm) | |
| `slt rd, rs, rt` | rd = 1 if rs < rt (signed), else 0 | `sltu` compares unsigned |
| `slti`, `sltiu` | compare with SignExt(imm) | |
| `lui rt, imm` | rt = imm << 16 | the low half becomes 0 |

Logical idioms: `andi $t0, $t1, 0x000F` **masks** (keeps) the low 4 bits; `ori` **sets** bits; `xori` with ones in a field **flips** that field; `nor $t0, $t1, $zero` is NOT.

### Shifts

| Instruction | Effect | Fill |
| --- | --- | --- |
| `sll rd, rt, shamt` | shift left by a constant | zeros in from the right |
| `srl rd, rt, shamt` | logical shift right | zeros in from the left |
| `sra rd, rt, shamt` | arithmetic shift right | copies of the sign bit |
| `sllv`, `srlv`, `srav rd, rt, rs` | shift by the amount in `rs` | only the low 5 bits of `rs` count |

For `$t0 = 0xF000000F`: `sll` by 4 gives `0x000000F0`, `srl` by 4 gives `0x0F000000`, `sra` by 4 gives `0xFF000000`. A variable shift by 36 shifts by 36 mod 32 = 4.

Shifting left by *k* multiplies by 2^k (modulo 2³²). Arithmetic right shift by *k* divides a signed number by 2^k **rounding toward −∞**, which differs from C's integer division (rounding toward zero) for negative values that are not exact multiples.

**Worked example 6.4.** Compile `t = 7*a - (b >> 1);` with `a`, `b`, `t` in `$s0`, `$s1`, `$s2`, without a multiply instruction. Use 7a = 8a − a.

```asm
sll  $t0, $s0, 3       # t0 = 8a
sub  $t0, $t0, $s0     # t0 = 7a
sra  $t1, $s1, 1       # t1 = b >> 1 (arithmetic: b is a signed int)
sub  $s2, $t0, $t1     # t = 7a - (b >> 1)
```

Check with a = 5, b = −9: 7a = 35; −9 = 0xFFFFFFF7, and `sra` by 1 gives 0xFFFFFFFB = −5 (the floor of −4.5); t = 35 − (−5) = **40**. C's `b / 2` would be −4 and give 39: shifting equals dividing only for non-negative values.

### Generating 32-bit constants

An immediate holds 16 bits, so a full 32-bit constant takes two instructions: **`lui`** loads the upper half (clearing the lower half), then **`ori`** inserts the lower half.

```asm
lui  $t0, 0xCAFE       # t0 = 0xCAFE0000
ori  $t0, $t0, 0x8001  # t0 = 0xCAFE8001
```

`ori` is used, not `addi`/`addiu`, because `ori` **zero-extends**. With `addiu $t0, $t0, 0x8001` the 16-bit pattern 0x8001 would be sign-extended to 0xFFFF8001 (−32767), and 0xCAFE0000 + 0xFFFF8001 = **0xCAFD8001**: the upper half is off by one. When an add must be used (as compilers do for address arithmetic), add 1 to the upper half whenever bit 15 of the lower half is 1: `lui 0xCAFF` then `addiu −32767` gives 0xCAFE8001 again.

If the constant fits in 16 signed bits, one `addi`/`addiu` from `$zero` suffices; if it fits in 16 unsigned bits, one `ori` from `$zero`; if its low half is zero, `lui` alone.

### Multiplication and division

A 32 × 32-bit product needs up to 64 bits, so `mult` and `multu` write the special registers **`HI`** (upper 32 bits) and **`LO`** (lower 32 bits). `div` and `divu` put the **quotient in `LO`** and the **remainder in `HI`**. Copy results to general registers with `mfhi` and `mflo`.

```asm
mult $s0, $s1      # {HI, LO} = s0 * s1 (signed 64-bit product)
mfhi $t0
mflo $t1
div  $s2, $s3      # LO = s2 / s3, HI = s2 % s3 (signed)
mflo $t2
mfhi $t3
```

With `$s0` = 100000 and `$s1` = 300000, the product is 3 × 10¹⁰ = 0x6_FC23_AC00, so `$t0 = HI = 0x00000006` and `$t1 = LO = 0xFC23AC00`. With `$s2` = −17 and `$s3` = 5, signed division truncates toward zero: quotient −3 (`0xFFFFFFFD`), remainder −2 (`0xFFFFFFFE`); check: −3·5 + (−2) = −17. The remainder takes the sign of the dividend.

Signed and unsigned multiplication differ only in `HI`: `mult` of −17 (0xFFFFFFEF) by 5 gives HI = 0xFFFFFFFF, LO = 0xFFFFFFAB (the 64-bit value −85), while `multu` treats 0xFFFFFFEF as 4294967279 and gives HI = 0x00000004, LO = 0xFFFFFFAB.

MIPS32 also has a three-operand `mul rd, rs, rt` that keeps only the low 32 bits. The hardware `div` does **not** trap on a zero divisor (the result is undefined), so software must check.

### Branching

The PC normally advances by 4. **Conditional branches** change it when a test holds:

- `beq rs, rt, label` (branch if equal), `bne rs, rt, label` (branch if not equal);
- `blez`, `bgtz`, `bltz`, `bgez rs, label` compare one register with zero.

For `<`, `>`, `≤`, `≥` between two registers, compute a flag with `slt`/`sltu` and branch on it with `beq`/`bne` against `$zero`. (The assembler accepts `blt`, `bge` and friends as pseudoinstructions expanding to exactly that pair.)

**Unconditional** transfers: `j label` (jump), `jal label` (jump and link: also sets `$ra = PC + 4`), `jr rs` (jump to the address in a register).

On real MIPS hardware the instruction *after* a branch or jump is executed before the transfer takes effect (the **branch delay slot**). Assemblers normally fill that slot themselves; these notes, like the textbook's programming examples and this repository's lab, write code as if a branch takes effect immediately.

### Conditional statements

Branch *around* the code that should not run, by testing the **opposite** condition.

```c
if (a > b) max = a; else max = b;      // a=$s0, b=$s1, max=$s2
```

```asm
      slt  $t0, $s1, $s0      # t0 = (b < a), i.e. a > b
      beq  $t0, $zero, else   # if NOT (a > b) go to else
      add  $s2, $s0, $zero    # then: max = a
      j    done               # skip the else part
else: add  $s2, $s1, $zero    # else: max = b
done:
```

Run with (a, b) = (4, 9) → 9; (12, −3) → 12; (7, 7) → 7. A `switch` is either a chain of such tests or a **jump table**: an array of label addresses indexed by the case value, loaded with `lw` and followed by `jr`.

### Loops

A `while` loop tests at the top and jumps back at the bottom.

**Worked example 6.5.** Compute k = ⌊log₂ n⌋ for n ≥ 1 (n in `$s0`, k in `$s1`):

```c
k = 0; while (n > 1) { n = n >> 1; k = k + 1; }
```

```asm
        addi $s1, $zero, 0     # k = 0
        addi $t1, $zero, 1     # constant 1
while:  slt  $t0, $t1, $s0     # t0 = (1 < n)
        beq  $t0, $zero, done  # exit when n <= 1
        srl  $s0, $s0, 1       # n >>= 1
        addi $s1, $s1, 1       # k++
        j    while
done:
```

Trace for n = 200: 200 → 100 → 50 → 25 → 12 → 6 → 3 → 1, seven halvings, so k = **7** (2⁷ = 128 ≤ 200 < 256). The interpreter also gives 0 for n = 1, 10 for n = 1024 and 9 for n = 1023.

A `for (init; cond; step) body` loop has the same shape: `init`, a test at the top, the body, the step, and a jump back.

### Arrays

An array is a block of consecutive memory. To reach element `i`, add the **byte offset** to the base address: for 4-byte words the offset is `4*i` (shift left by 2); for bytes (characters) it is `i`. A constant index goes straight into the displacement: `a[3]` of an `int` array based at `$s0` is `lw $t0, 12($s0)`.

**Worked example 6.6 (word array).** Sum a six-element `int` array placed at `0x10000000`.

```asm
        lui  $s0, 0x1000         # s0 = base = 0x10000000
        addi $s1, $zero, 0       # sum = 0
        addi $s2, $zero, 0       # i = 0
        addi $t2, $zero, 6       # n = 6
for:    beq  $s2, $t2, done      # i == n ? exit
        sll  $t0, $s2, 2         # t0 = 4*i
        add  $t0, $t0, $s0       # t0 = &arr[i]
        lw   $t1, 0($t0)         # t1 = arr[i]
        add  $s1, $s1, $t1       # sum += arr[i]
        addi $s2, $s2, 1         # i++
        j    for
done:
```

With {12, −5, 40, 7, −30, 18} the sum is 12 − 5 + 40 + 7 − 30 + 18 = **42**. Instruction count: 4 set-up instructions, 6 iterations of the 7-instruction body, and the final `beq` that exits: 4 + 42 + 1 = 47.

**Worked example 6.7 (byte array).** Convert a NUL-terminated string to upper case in place. ASCII `'a'` = 97, `'z'` = 122, and each upper-case letter is 32 lower.

```asm
        # $s0 = address of the string
loop:   lbu  $t0, 0($s0)         # c = *p   (lbu: characters are unsigned)
        beq  $t0, $zero, done    # end of string?
        slti $t1, $t0, 97        # c < 'a' ?
        bne  $t1, $zero, next
        slti $t1, $t0, 123       # c <= 'z' ?  (c < 123)
        beq  $t1, $zero, next
        addi $t0, $t0, -32       # to upper case
        sb   $t0, 0($s0)
next:   addi $s0, $s0, 1         # p++  (bytes: step 1, not 4)
        j    loop
done:
```

Run on `"Mips32 rocks!"`, memory afterwards holds `"MIPS32 ROCKS!"`; digits, the space and `!` are unchanged.

### Procedure calls

#### `jal` and `jr`

The **caller** executes `jal proc`, which stores the return address `PC + 4` in `$ra` and jumps. The **callee** ends with `jr $ra`, returning to the instruction after the `jal`.

#### Arguments and return values

By convention the first four arguments go in `$a0`–`$a3` and the result comes back in `$v0` (and `$v1` for a 64-bit result). A procedure that calls no other procedure is a **leaf**.

```c
int sumsq(int a, int b) { return a*a + b*b; }
...  y = sumsq(3, -4);
```

```asm
main:  addi $sp, $sp, -4      # main was itself called, so save its $ra
       sw   $ra, 0($sp)
       addi $a0, $zero, 3     # argument 0
       addi $a1, $zero, -4    # argument 1
       jal  sumsq             # $ra = address of the next instruction
       add  $s0, $v0, $zero   # y = result
       lw   $ra, 0($sp)
       addi $sp, $sp, 4
       jr   $ra

sumsq: mult $a0, $a0
       mflo $t0               # t0 = a*a
       mult $a1, $a1
       mflo $t1               # t1 = b*b
       add  $v0, $t0, $t1     # return value
       jr   $ra
```

Result: `$s0 = 9 + 16 = 25`. `sumsq` is a leaf and uses only `$t` registers, so it needs no stack at all.

#### The stack

The **stack** is memory used as last-in-first-out scratch space. On MIPS it **grows downward** (toward lower addresses) and `$sp` points to the **top** item (the lowest used address). To push, decrement `$sp` and then store; to pop, load and then increment:

```asm
addi $sp, $sp, -8      # allocate two words
sw   $s0, 4($sp)
sw   $ra, 0($sp)
...                    # the body may now change $s0 and call other procedures
lw   $ra, 0($sp)
lw   $s0, 4($sp)
addi $sp, $sp, 8       # deallocate: $sp back to its value on entry
```

The space a procedure allocates is its **stack frame** (activation record). Every procedure must leave `$sp` exactly as it found it.

#### Preserved and nonpreserved registers

| Preserved (callee-saved) | Nonpreserved (caller-saved) |
| --- | --- |
| `$s0`–`$s7` | `$t0`–`$t9` |
| `$ra` | `$a0`–`$a3` |
| `$sp` | `$v0`–`$v1` |
| stack above `$sp` | stack below `$sp` |

- A **callee** that writes a preserved register must save it on entry and restore it before returning (as `poly` does with `$s0` below).
- A **caller** that still needs a nonpreserved register after a call must save it itself before the call (as `tri` does with `$a0` below).
- A **nonleaf** procedure must save `$ra`, because its own `jal` overwrites it.

#### Worked example 6.8: recursive procedure, traced

```c
int tri(int n) { if (n <= 0) return 0; return n + tri(n - 1); }  // tri(3) = 6
```

```asm
0x00400000 main:  addi $sp, $sp, -4
0x00400004        sw   $ra, 0($sp)
0x00400008        addi $a0, $zero, 3
0x0040000C        jal  tri               # $ra = 0x00400010
0x00400010        lw   $ra, 0($sp)
0x00400014        addi $sp, $sp, 4
0x00400018        jr   $ra

0x0040001C tri:   addi $sp, $sp, -8      # frame: n and $ra
0x00400020        sw   $a0, 4($sp)       # caller-save n: needed after the call
0x00400024        sw   $ra, 0($sp)       # nonleaf: jal will overwrite $ra
0x00400028        slt  $t0, $zero, $a0   # t0 = (0 < n)
0x0040002C        bne  $t0, $zero, recur
0x00400030        addi $v0, $zero, 0     # base case: return 0
0x00400034        addi $sp, $sp, 8
0x00400038        jr   $ra
0x0040003C recur: addi $a0, $a0, -1
0x00400040        jal  tri               # $ra = 0x00400044
0x00400044        lw   $a0, 4($sp)       # restore n
0x00400048        lw   $ra, 0($sp)
0x0040004C        addi $sp, $sp, 8
0x00400050        add  $v0, $a0, $v0     # n + tri(n-1)
0x00400054        jr   $ra
```

Stack at the deepest point (initial `$sp = 0x7FFFFFFC`; main's saved `$ra` is the word at 0x7FFFFFF8):

| frame `$sp` | call | word at `$sp`+4 (n) | word at `$sp`+0 (`$ra`) |
| --- | --- | --- | --- |
| 0x7FFFFFF0 | tri(3) | 3 | 0x00400010 (back to main) |
| 0x7FFFFFE8 | tri(2) | 2 | 0x00400044 (back into tri) |
| 0x7FFFFFE0 | tri(1) | 1 | 0x00400044 |
| 0x7FFFFFD8 | tri(0) | 0 | 0x00400044 |

Unwinding: tri(0) returns `$v0` = 0 (its saved words are simply discarded); tri(1) reloads n = 1 and its `$ra`, and returns 1 + 0 = 1; tri(2) returns 2 + 1 = 3; tri(3) returns 3 + 3 = **6** to 0x00400010, with `$sp` back at 0x7FFFFFF8. The interpreter reproduces every entry of this table (51 instructions in total). Each level uses 8 bytes, so tri(n) needs 8(n + 1) bytes of stack: deep recursion can overflow the stack.

#### More than four arguments, and local variables

Arguments beyond the fourth are passed **on the stack**: the caller stores them at the bottom (lowest addresses) of its own frame just before the `jal`, so the callee finds them just *above* its own frame. Local variables that do not fit in registers (arrays, structures, or variables whose address is taken) also live in the callee's frame. A typical frame, from high to low addresses:

```text
higher addresses
   | extra arguments (written by the caller)  |  <- caller's $sp at the jal
   | saved $ra (if nonleaf)                   |
   | saved $s registers the callee uses       |
   | local arrays / variables                 |
   |                                          |  <- callee's $sp
lower addresses
```

Some compilers also keep a **frame pointer** `$fp` pointing at a fixed place in the frame, so locals keep constant offsets even while `$sp` moves.

**Worked example 6.9.** `poly(x, c3, c2, c1, c0) = c3·x³ + c2·x² + c1·x + c0`, evaluated by Horner's rule; the fifth argument `c0` goes on the stack.

```asm
main:  addi $sp, $sp, -8      # room for $ra and one stacked argument
       sw   $ra, 4($sp)
       addi $t0, $zero, -6
       sw   $t0, 0($sp)       # 5th argument c0 = -6 at the caller's 0($sp)
       addi $a0, $zero, 2     # x
       addi $a1, $zero, 1     # c3
       addi $a2, $zero, -3    # c2
       addi $a3, $zero, 4     # c1
       jal  poly
       ...
poly:  addi $sp, $sp, -4      # own frame: one word
       sw   $s0, 0($sp)       # $s0 is preserved, and poly uses it
       mul  $s0, $a1, $a0     # c3*x
       add  $s0, $s0, $a2     # + c2
       mul  $s0, $s0, $a0     # *x
       add  $s0, $s0, $a3     # + c1
       mul  $s0, $s0, $a0     # *x
       lw   $t0, 4($sp)       # c0: the caller's 0($sp) is now our 4($sp)
       add  $v0, $s0, $t0
       lw   $s0, 0($sp)       # restore $s0
       addi $sp, $sp, 4
       jr   $ra
```

For x = 2: 1·8 − 3·4 + 4·2 − 6 = **−2**. The interpreter returns −2 and confirms that `$s0` (set to 0x1234 beforehand) still holds 0x1234 after the call. (The standard MIPS "o32" binary interface also reserves 16 bytes of home space for `$a0`–`$a3`, so there the fifth argument is at 16 bytes above the caller's `$sp`; the principle is the same.)

## 6.5 Addressing

An **addressing mode** is the rule for finding an operand or a target address. MIPS has five.

| Mode | Operand / target | Used by |
| --- | --- | --- |
| Register-only | values in registers | all R-type (`add`, `sll`, `jr`) |
| Immediate | 16-bit constant in the instruction | `addi`, `andi`, `slti`, `lui` |
| Base (displacement) | address = `rs` + SignExt(imm) | `lw`, `sw`, `lb`, `sb`, `lwc1` … |
| PC-relative | target = PC + 4 + SignExt(imm) × 4 | `beq`, `bne`, `blez` … |
| Pseudo-direct | target = (PC + 4)[31:28] : addr : 00 | `j`, `jal` |

### PC-relative branches

The branch immediate counts **instructions (words)** relative to the instruction *after* the branch:

```text
BTA = (PC + 4) + SignExt(imm) × 4        imm = (BTA − (PC + 4)) / 4
```

**Worked example 6.10.** A `beq` at `0x00400020` must branch back to `0x00400008`: imm = (0x00400008 − 0x00400024)/4 = −0x1C/4 = −7 = **0xFFF9**. A `bne` at `0x0040100C` targeting `0x00401030`: imm = (0x00401030 − 0x00401010)/4 = **8**. Reach: −32768 … +32767 instructions from PC + 4, about ±128 KB. In example 6.3 the `beq` at 0x00400004 has imm 4: target 0x00400008 + 16 = 0x00400018.

### Pseudo-direct jumps

A J-type field has only 26 bits. Instructions are word-aligned, so the low two bits of a target are always 00 and are not stored; the missing upper four bits are taken from `PC + 4`:

```text
JTA = (PC + 4)[31:28] : addr[25:0] : 00          addr = JTA[27:2]
```

**Worked example 6.11 (encode).** `jal` at `0x00400100` to a procedure at `0x00403A40`.

```text
JTA      = 0000 0000 0100 0000 0011 1010 0100 0000
top 4    = 0000  (equals (PC+4)[31:28] = 0000, so it is reachable)
addr     = JTA[27:2] = 0x00403A40 >> 2 = 0x100E90
         = 00 0001 0000 0000 1110 1001 0000   (26 bits)
word     = 000011 | 00000100000000111010010000  = 0x0C100E90
```

**(decode).** `0x08100105` at `0x004000F0`: op = 2 (`j`), addr = 0x0100105; JTA = 0000 : (0x0100105 × 4) = **0x00400414**.

Reach: a `j` reaches only the 256 MB region containing `PC + 4`. Careful at a boundary: an instruction at `0x0FFFFFFC` has PC + 4 = `0x10000000`, so it jumps into the `0x1xxxxxxx` region, not the `0x0xxxxxxx` one. To go anywhere, put the address in a register and use `jr`.

## 6.6 Build and loading pipeline

From C source to a running program there are four steps.

1. **Compile.** The compiler translates the high-level language into assembly, allocating variables to registers and memory and turning control structures into branches.
2. **Assemble.** The assembler makes **two passes**. Pass 1 assigns an address to every instruction and data item and records each label in a **symbol table**. Pass 2 produces the machine code, looking labels up to fill in branch offsets and jump fields. The output is an **object file**: text (code), data, the symbol table, and **relocation** information for every field that holds an address that is not final yet (references to labels in other files, absolute addresses in `lui`/`ori` pairs, `j`/`jal` targets).
3. **Link.** The linker combines object files and library code: it places all text segments together and all data segments together, fixes the final addresses, resolves references between files using the symbol tables, and patches every relocatable field. The result is an **executable** whose header gives the segment sizes and the entry point.
4. **Load.** The operating system's loader reads the executable from disk, copies text and data into memory, initialises `$gp` and `$sp`, and jumps to the program's start (with `jal`, so the program can return with `jr $ra`).

Branch offsets are PC-relative, so they are already final after assembly; it is the absolute addresses that need relocation.

### The MIPS memory map

The 4 GB address space is divided by convention:

| Address range | Segment | Contents |
| --- | --- | --- |
| `0x80000000`–`0xFFFFFFFC` | Reserved | operating system kernel, exception handler, memory-mapped I/O |
| `0x10010000`–`0x7FFFFFFC` | Dynamic data | heap (grows **up** from the bottom) and stack (grows **down** from `0x7FFFFFFC`) |
| `0x10000000`–`0x1000FFFF` | Global data | 64 KB of global and static variables; `$gp = 0x10008000` |
| `0x00400000`–`0x0FFFFFFC` | Text | the program's instructions (252 MB) |
| `0x00000000`–`0x003FFFFC` | Reserved | |

`$gp` points to the middle of the 64 KB global segment so that any global is one instruction away, `lw $t0, offset($gp)`: the signed 16-bit offset covers 0x10008000 − 32768 = 0x10000000 up to 0x10008000 + 32767 = 0x1000FFFF. The whole text segment lies in one 256 MB region, so `j` and `jal` can reach all of it.

## 6.7 Additional architectural mechanisms

### Pseudoinstructions

A **pseudoinstruction** is accepted by the assembler but is not a real machine instruction; the assembler replaces it with one or more real ones, using `$at` as scratch when needed. One common set of expansions:

| Pseudoinstruction | Expansion |
| --- | --- |
| `nop` | `sll $0, $0, 0` (the all-zero word `0x00000000`) |
| `move $t0, $t1` | `add $t0, $t1, $0` (or `addu`) |
| `not $t0, $t1` | `nor $t0, $t1, $0` |
| `neg $t0, $t1` | `sub $t0, $0, $t1` |
| `li $t0, -5` | `addiu $t0, $0, -5` |
| `li $t0, 0x12345678` | `lui $t0, 0x1234` ; `ori $t0, $t0, 0x5678` |
| `la $t0, label` | `lui` + `ori` with the upper and lower halves of the label's address |
| `blt $s0, $s1, L` | `slt $at, $s0, $s1` ; `bne $at, $0, L` |
| `bge $s0, $s1, L` | `slt $at, $s0, $s1` ; `beq $at, $0, L` |
| `bgt $s0, $s1, L` | `slt $at, $s1, $s0` ; `bne $at, $0, L` |
| `ble $s0, $s1, L` | `slt $at, $s1, $s0` ; `beq $at, $0, L` |
| `beqz $t0, L` / `b L` | `beq $t0, $0, L` / `beq $0, $0, L` |

Because these expansions use `$at`, your own code should not keep values in it. Pseudoinstructions do not exist in machine code, so a disassembler shows the real instructions.

### Exceptions

An **exception** is an unscheduled call to the operating system's **exception handler**. It is caused either internally (an undefined instruction, arithmetic overflow from `add`/`sub`/`addi`, a `syscall` or `break`, a misaligned address) or externally (an **interrupt** from an I/O device or timer). On an exception the processor:

1. records the cause in the **Cause** register (coprocessor 0 register 13) and the address of the offending instruction in **EPC**, the exception program counter (coprocessor 0 register 14);
2. switches to kernel (privileged) mode;
3. jumps to the handler, at `0x80000180` on MIPS32 systems.

| Exception | Cause value (ExcCode × 4) |
| --- | --- |
| hardware interrupt | 0x00000000 |
| system call (`syscall`) | 0x00000020 |
| breakpoint (`break`; also used by software divide-by-zero checks) | 0x00000024 |
| undefined (reserved) instruction | 0x00000028 |
| arithmetic overflow | 0x00000030 |

The handler reads these with `mfc0` (move from coprocessor 0) and works only in `$k0` and `$k1`, which user programs never rely on, so no user register is disturbed:

```asm
handler: mfc0  $k0, $13        # $k0 = Cause
         mfc0  $k1, $14        # $k1 = EPC
         ...                   # dispatch on the cause; for syscall, perform the service
         addiu $k1, $k1, 4     # skip the syscall instead of re-executing it
         mtc0  $k1, $14
         eret                  # MIPS32: return to EPC and leave kernel mode
```

`syscall` is how a program asks the operating system for services (printing, file access, exiting). `mfc0`/`mtc0` are privileged: user-mode code that tries them causes an exception itself.

### Signed and unsigned instructions

| Pair | What actually differs |
| --- | --- |
| `add`/`addu`, `sub`/`subu`, `addi`/`addiu` | Only overflow handling: the plain form **traps** on signed overflow, the `u` form never traps. The result bits are identical. `addiu` still **sign-extends** its immediate. |
| `slt`/`sltu`, `slti`/`sltiu` | Signed versus unsigned comparison. `sltiu` sign-extends the immediate, then compares as unsigned. |
| `mult`/`multu`, `div`/`divu` | Different results (in `HI` for multiplication; in both for division). |
| `lb`/`lbu`, `lh`/`lhu` | Sign-extend versus zero-extend the loaded value. Stores (`sb`, `sh`) have no such pair: they store the low bits. |
| `andi`, `ori`, `xori` | Always zero-extend; there is no signed form. |

With `$t0 = 0xFFFFFFFF` and `$t1 = 1`: `slt` gives 1 (−1 < 1), `sltu` gives 0 (4294967295 > 1), and `sltiu $s2, $t1, -1` gives 1 (1 < 0xFFFFFFFF). `0x7FFFFFFF + 1` with `addu` gives `0x80000000`; with `addi` it raises an overflow exception and leaves the destination unchanged.

C compilers normally use `addu`/`addiu`/`subu` for `int` arithmetic, because C does not trap on overflow. Unsigned carry can be detected in software: after `addu $t0, $a0, $a1`, the instruction `sltu $t1, $t0, $a0` sets `$t1` to the carry out.

### Floating-point instructions

Floating point is handled by **coprocessor 1**, with its own 32 registers `$f0`–`$f31`. A single-precision value (IEEE 754, Chapter 5) fits in one register; a double uses an even/odd pair named by the even register (`$f0` means `$f0:$f1`). Conventions: results in `$f0` and `$f2`; arguments in `$f12` and `$f14`; temporaries `$f4`–`$f10`, `$f16`, `$f18`; saved `$f20`–`$f30`.

| Instruction | Meaning |
| --- | --- |
| `add.s fd, fs, ft` (also `sub`, `mul`, `div`, and `.d` forms) | arithmetic |
| `abs.s`, `neg.s`, `mov.s`, `sqrt.s fd, fs` | one-operand operations |
| `cvt.s.w`, `cvt.w.s`, `cvt.d.s` … | convert between integer word, single and double |
| `c.eq.s`, `c.lt.s`, `c.le.s fs, ft` | set the floating-point condition flag |
| `bc1t label`, `bc1f label` | branch if the flag is true / false |
| `lwc1 ft, imm(rs)`, `swc1` | load/store a single (`ldc1`/`sdc1` for doubles) |
| `mfc1 rt, fs`, `mtc1 rt, fs` | copy raw bits between an integer and an FP register (no conversion) |

FP arithmetic uses the F-type format: op = 17, then a 5-bit format field (16 = single, 17 = double, 20 = word), `ft`, `fs`, `fd` and a 6-bit function (`add` 0, `sub` 1, `mul` 2, `div` 3). For example `add.s $f0, $f2, $f4` = `0x46041000`.

**Worked example 6.12.** Average three floats and test whether the average is below the first value.

```asm
        lwc1  $f2, 0($s0)       # 2.5  = 0x40200000
        lwc1  $f4, 4($s0)       # -3.0 = 0xC0400000
        lwc1  $f6, 8($s0)       # 9.0  = 0x41100000
        add.s $f0, $f2, $f4
        add.s $f0, $f0, $f6     # 8.5
        lwc1  $f8, 0($t0)       # 3.0  = 0x40400000
        div.s $f0, $f0, $f8     # 2.8333333
        c.lt.s $f0, $f2         # flag = (avg < 2.5)
        bc1t  less
        addi  $s1, $zero, 0     # not less
        j     done
less:   addi  $s1, $zero, 1
done:
```

The average is 8.5/3 ≈ 2.8333333, stored as `0x40355555`; it is not below 2.5, so `$s1 = 0`.

### Profiles and the lab

Teaching subsets such as this repository's lab omit most of MIPS: no delay slots, no byte operations, no exceptions or privileged state. Confirm which profile you are targeting before writing machine-code tests.

## 6.8 IA-32 comparison

IA-32 (32-bit Intel x86) is the CISC counterpart.

| Feature | MIPS32 | IA-32 |
| --- | --- | --- |
| General registers | 32 | 8 (`EAX`, `ECX`, `EDX`, `EBX`, `ESP`, `EBP`, `ESI`, `EDI`), with 16-bit (`AX`) and 8-bit (`AL`, `AH`) parts |
| Operands per instruction | 3 (separate destination) | 2: the destination is also a source (`add eax, ebx` means EAX = EAX + EBX) |
| Memory operands | only loads and stores | most instructions may use one memory operand |
| Addressing | base + 16-bit displacement | base + index × scale (1, 2, 4, 8) + 8- or 32-bit displacement |
| Conditions | compare into a register (`slt`), then branch | arithmetic sets **condition flags** (CF carry, ZF zero, SF sign, OF overflow); conditional jumps test them (`cmp`, then `jl`) |
| Instruction length | always 4 bytes | 1 to 15 bytes |
| Byte order | either (configurable) | little-endian |
| Calls | `jal` puts the return address in `$ra` | `call` pushes it on the stack; `ret` pops it |

An IA-32 instruction consists of optional **prefixes**, a 1–3 byte **opcode**, a **ModR/M** byte (registers and addressing mode), an optional **SIB** byte (scale, index, base), an optional displacement and an optional immediate. Some encodings (checked with LLVM's x86 assembler):

| Instruction | Bytes |
| --- | --- |
| `add eax, ebx` | `01 D8` (2) |
| `inc ecx` | `41` (1) |
| `mov eax, 5` | `B8 05 00 00 00` (5) |
| `add eax, [esi + 4*ecx]` | `03 04 8E` (3) |
| `mov dword ptr [ebx + 4*esi + 0x1000], 0x12345678` | `C7 84 B3 00 10 00 00 78 56 34 12` (11) |

In the last one, ModR/M `84` = 10 000 100 (a 32-bit displacement follows; opcode extension 0; an SIB byte follows) and SIB `B3` = 10 110 011 (scale 4, index ESI, base EBX); the displacement and immediate are stored little-endian.

The array-sum loop of example 6.6 in IA-32 (ESI = base, ECX = i, EAX = sum):

```nasm
        xor  eax, eax              ; sum = 0
        xor  ecx, ecx              ; i = 0
top:    add  eax, [esi + 4*ecx]    ; load and add in one instruction
        inc  ecx
        cmp  ecx, 6
        jl   top                   ; tests the flags set by cmp
```

The loop body is 4 instructions in 9 bytes (3 + 1 + 3 + 2), against 7 instructions in 28 bytes for MIPS. Fewer, denser instructions do not automatically mean faster execution: each IA-32 instruction is harder to decode and may do more work. Modern x86 processors translate instructions into simple RISC-like micro-operations internally (Chapter 7).

## 6.9 Review

For BEQ at byte address 16 with immediate −3, compute target 20−12=8: PC + 4 = 20, and −3 instructions is −12 bytes. The lab omits delay slots, so it transfers immediately after retiring the branch.

## Common mistakes / exam traps

- **Field order.** `add rd, rs, rt` writes `rd` first in assembly, but `rd` is the third register field in the word. For `lw`/`addi` the destination is `rt`. For `sll` the source is in `rt` and `rs` = 0; for `sllv rd, rt, rs` the amount is in `rs`.
- **Branch offset base.** The offset is from **PC + 4**, not PC, and counts **words**, not bytes.
- **Jump target bits.** The top four bits come from **PC + 4**; the low two are 00. A `j` cannot leave its 256 MB region.
- **Word index vs byte offset.** `a[i]` for `int` needs `4*i`; forgetting the `sll` by 2 is the most common array bug. For `char` arrays step by 1.
- **`lui` + `addi` for constants** fails when bit 15 of the low half is 1. Use `ori`.
- **"u" does not mean unsigned operands** for `addu`/`addiu`/`subu`: it means "no overflow trap". `addiu` sign-extends; `andi`/`ori`/`xori` zero-extend.
- **`lb` vs `lbu`.** Characters and raw bytes usually want `lbu`; `lb` turns 0x80–0xFF into negative numbers.
- **`sra` is not C division** for negative values (−9 >> 1 = −5, but −9 / 2 = −4).
- **Forgetting to save `$ra`** in a nonleaf procedure (it then returns to itself forever), or restoring saved registers from the wrong offsets.
- **Stack direction.** Decrement `$sp` to allocate; offsets from `$sp` are non-negative; restore `$sp` exactly.
- **Caller vs callee saved.** After a `jal`, assume every `$t`, `$a` and `$v` register has changed.
- **Inverted test.** An `if` skips the "then" block when the condition is *false*, so branch on the opposite condition.
- **HI/LO roles.** `div`: quotient in `LO`, remainder in `HI`; `mult`: upper half in `HI`.
- **Pseudoinstructions** (`li`, `la`, `move`, `blt` …) are not real instructions and have no encoding of their own; expand them first.
- **Endianness questions:** draw the four bytes in the given byte order before answering, then apply sign or zero extension.

## Summary / cheat sheet

```text
Formats        R: op(6)=0 rs(5) rt(5) rd(5) shamt(5) funct(6)   add rd, rs, rt
               I: op(6) rs(5) rt(5) imm(16)                      addi rt, rs, imm / lw rt, imm(rs)
               J: op(6) addr(26)                                 j label
Registers      $0 0, $at 1, $v0-1 2-3, $a0-3 4-7, $t0-7 8-15, $s0-7 16-23,
               $t8-9 24-25, $k0-1 26-27, $gp 28, $sp 29, $fp 30, $ra 31
Key funct      sll 0 srl 2 sra 3 sllv 4 srlv 6 srav 7 jr 8 jalr 9 syscall 12
               mfhi 16 mflo 18 mult 24 multu 25 div 26 divu 27
               add 32 addu 33 sub 34 subu 35 and 36 or 37 xor 38 nor 39 slt 42 sltu 43
Key op         j 2 jal 3 beq 4 bne 5 blez 6 bgtz 7 addi 8 addiu 9 slti 10 sltiu 11
               andi 12 ori 13 xori 14 lui 15 lb 32 lh 33 lw 35 lbu 36 lhu 37 sb 40 sh 41 sw 43
Branch target  BTA = PC + 4 + (SignExt(imm) << 2)       imm = (BTA - PC - 4) / 4
Jump target    JTA = (PC+4)[31:28] : addr : 00          addr = JTA[27:2]
Constants      lui rt, upper ; ori rt, rt, lower         (ori zero-extends)
Mult/div       mult -> HI:LO ; div -> LO = quotient, HI = remainder ; mfhi / mflo
Calls          args $a0-$a3 (5th+ on stack), result $v0-$v1, jal sets $ra, return jr $ra
Preserved      $s0-$s7, $ra, $sp, stack above $sp   (callee saves them if it writes them)
Not preserved  $t0-$t9, $a0-$a3, $v0-$v1           (caller saves them if it needs them)
Stack          grows down; push: addi $sp,$sp,-4 ; sw   |   pop: lw ; addi $sp,$sp,4
Memory map     text 0x00400000, globals 0x10000000 ($gp 0x10008000),
               heap up from 0x10010000, stack down from 0x7FFFFFFC, kernel >= 0x80000000
Exceptions     Cause = c0 reg 13, EPC = c0 reg 14, handler 0x80000180, mfc0/mtc0, eret, $k0/$k1
Principles     regularity; common case fast; smaller is faster; good compromises
```

## Worked examples

Use the [paired experiments](../examples/README.md#mips) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

## Practice problems

**1. (Encoding)** Encode `andi $t1, $s4, 0xF0F0` and `xor $a3, $t8, $k1` in hex.

**Solution.** `andi`: I-type, op 12 = 001100, rs = `$s4` = 20 = 10100, rt = `$t1` = 9 = 01001, imm = 1111 0000 1111 0000. Word: 001100 10100 01001 1111000011110000 = 0011 0010 1000 1001 1111 0000 1111 0000 = **0x3289F0F0**. `xor`: R-type, rs = `$t8` = 24 = 11000, rt = `$k1` = 27 = 11011, rd = `$a3` = 7 = 00111, shamt 0, funct 38 = 100110. Word: 000000 11000 11011 00111 00000 100110 = 0000 0011 0001 1011 0011 1000 0010 0110 = **0x031B3826**.

**2. (Decoding)** Decode `0xA2280007` and `0x00A6382B`.

**Solution.** `0xA2280007` = 1010 0010 0010 1000 0000 0000 0000 0111 → op 101000 = 40 (`sb`), rs 10001 = 17 (`$s1`), rt 01000 = 8 (`$t0`), imm 7: **`sb $t0, 7($s1)`**. `0x00A6382B` = 0000 0000 1010 0110 0011 1000 0010 1011 → op 0, rs 00101 = 5 (`$a1`), rt 00110 = 6 (`$a2`), rd 00111 = 7 (`$a3`), shamt 0, funct 101011 = 43 (`sltu`): **`sltu $a3, $a1, $a2`**.

**3. (Constants)** Load `0x00018000` into `$t3` (a) with `lui`/`ori`, (b) with `lui`/`addiu`. Give the hex words for (a).

**Solution.** (a) Upper half 0x0001, lower half 0x8000: `lui $t3, 0x0001` (= 0x3C0B0001), then `ori $t3, $t3, 0x8000` (= 0x356B8000); 0x00010000 OR 0x8000 = 0x00018000. (b) 0x8000 has bit 15 set, so `addiu` would add 0xFFFF8000 = −32768. Compensate by raising the upper half: `lui $t3, 0x0002`, then `addiu $t3, $t3, -32768`: 0x00020000 − 0x8000 = 0x00018000.

**4. (Targets)** (a) A `bne` at `0x0040100C` must reach `0x00401030`: give its immediate. (b) Decode `0x0C1001A3` located at `0x00400200`. (c) Can a `j` located at `0x0FFFFFFC` reach `0x0FFF0000`?

**Solution.** (a) imm = (0x00401030 − 0x00401010)/4 = 0x20/4 = **8**. (b) op 000011 = `jal`; addr = 0x01001A3; JTA = (0x00400204)[31:28] = 0000 followed by 0x01001A3 × 4 = **0x0040068C**, and `$ra` becomes 0x00400204. (c) PC + 4 = 0x10000000, whose top four bits are 0001, so this `j` can only reach 0x10000000–0x1FFFFFFC. **No**: put the address in a register and use `jr`.

**5. (Compiling a loop)** Translate, with the base of `a` in `$s0`, `lim` in `$s1` and the result in `$v0`:

```c
int count = 0;
for (int i = 0; i < 8; i++) if (a[i] > lim) count++;
```

and give the result for a = {3, 15, −2, 9, 27, 9, 0, 11}, lim = 9.

**Solution.**

```asm
        addi $v0, $zero, 0    # count = 0
        addi $t0, $zero, 0    # i = 0
        addi $t3, $zero, 8
loop:   beq  $t0, $t3, done   # i == 8 ? exit
        sll  $t1, $t0, 2      # 4*i
        add  $t1, $t1, $s0    # &a[i]
        lw   $t2, 0($t1)      # a[i]
        slt  $t4, $s1, $t2    # lim < a[i], i.e. a[i] > lim
        beq  $t4, $zero, skip
        addi $v0, $v0, 1      # count++
skip:   addi $t0, $t0, 1      # i++
        j    loop
done:
```

The elements greater than 9 are 15, 27 and 11 (the two 9s are not greater), so `count` = **3**; the interpreter agrees.

**6. (Endianness)** The word `0x2468ACE0` is stored at address `0x200`. What do `lb $t0, 0x202($0)` and `lbu $t1, 0x202($0)` load on a big-endian and on a little-endian MIPS?

**Solution.** Big-endian bytes at 0x200…0x203 are 24 68 AC E0, so byte 0x202 = 0xAC (top bit 1): `$t0 = 0xFFFFFFAC`, `$t1 = 0x000000AC`. Little-endian bytes are E0 AC 68 24, so byte 0x202 = 0x68 (top bit 0): `$t0 = $t1 = 0x00000068`.

**7. (Signed/unsigned and HI/LO)** With `$s2 = -17` and `$s3 = 5`, give `HI` and `LO` after (a) `div $s2, $s3`, (b) `mult $s2, $s3`, (c) `multu $s2, $s3`. (d) With `$t0 = 0x7FFFFFFF`, what happens with `addi $t1, $t0, 1` and with `addiu $t1, $t0, 1`?

**Solution.** (a) Truncating division: quotient −3, remainder −2 (−3·5 − 2 = −17): `LO = 0xFFFFFFFD`, `HI = 0xFFFFFFFE`. (b) −85 as 64 bits is 0xFFFFFFFF_FFFFFFAB: `HI = 0xFFFFFFFF`, `LO = 0xFFFFFFAB`. (c) 0xFFFFFFEF × 5 = 4294967279 × 5 = 21474836395 = 0x4_FFFFFFAB: `HI = 0x00000004`, `LO = 0xFFFFFFAB` (same `LO`, different `HI`). (d) `addi` overflows (adding two positives gives a negative bit pattern), so it raises an arithmetic-overflow exception (Cause 0x30) and leaves `$t1` unchanged; `addiu` simply writes `0x80000000`.

**8. (Procedures)** A student writes

```asm
f:   addi $s0, $a0, 1
     jal  g
     add  $v0, $v0, $s0
     jr   $ra
```

List every convention it breaks and fix it. Then: how many bytes of stack does `tri(10)` from example 6.8 use, counting main's frame?

**Solution.** (1) `f` is nonleaf but does not save `$ra`; `jal g` overwrites it, so the final `jr $ra` jumps back to the `add` forever. (2) `f` overwrites the preserved register `$s0` without saving it. (Expecting `$s0` to survive the call to `g` is correct, because `g` must preserve it.) Fix:

```asm
f:   addi $sp, $sp, -8
     sw   $ra, 4($sp)
     sw   $s0, 0($sp)
     addi $s0, $a0, 1
     jal  g
     add  $v0, $v0, $s0
     lw   $s0, 0($sp)
     lw   $ra, 4($sp)
     addi $sp, $sp, 8
     jr   $ra
```

`tri(10)` makes the calls tri(10) … tri(0): 11 frames × 8 bytes = 88 bytes, plus main's 4 bytes = **92 bytes**. The lowest `$sp` is 0x7FFFFFFC − 92 = 0x7FFFFFA0 (the interpreter gives result 55 and lowest `$sp` 0x7FFFFFA0).

**9. (Pseudoinstructions)** Expand `bge $s0, $s1, L`, `ble $s0, $s1, L`, `li $t0, 0xFFFF` and `li $t0, -5` into real instructions.

**Solution.** `bge`: branch when "s0 < s1" is false: `slt $at, $s0, $s1` ; `beq $at, $zero, L`. `ble`: s0 ≤ s1 means "s1 < s0" is false: `slt $at, $s1, $s0` ; `beq $at, $zero, L`. `li $t0, 0xFFFF`: 65535 does not fit a signed 16-bit immediate but does fit zero-extended: `ori $t0, $zero, 0xFFFF` (`addiu $t0, $zero, 0xFFFF` would give −1). `li $t0, -5`: `addiu $t0, $zero, -5`.

**10. (Machine code to C)** Write C for the procedure of worked example 6.3, and give `$v0` and the number of loop iterations for `$a0 = 0x80000001`.

**Solution.** `int popcnt(unsigned x) { int c = 0; while (x != 0) { c += x & 1; x >>= 1; } return c; }` (`srl` is a logical shift, so `x` must be unsigned). For 0x80000001 the result is **2**. The loop runs **32** times: the 1 in bit 31 needs 31 shifts to reach bit 0, it is counted in the 32nd iteration, and the 32nd shift makes `x` zero (the interpreter counts 32 iterations).

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
