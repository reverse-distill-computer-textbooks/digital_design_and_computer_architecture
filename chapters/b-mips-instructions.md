# Appendix B: MIPS Instructions

*2007 first edition · MIPS track · Independent notes*

The printed instruction appendix is a lookup aid. In a quick decode, identify the opcode format first, then the field roles and any opcode-specific interpretation such as sign extension or signed comparison. This page is an independent reference for the MIPS32 instructions a course on Chapter 6 and Chapter 7 can ask about, organised by encoding format, with every opcode and function code; it is not a copy of the publisher's instruction table. All encodings here were cross-checked against LLVM's MIPS32 assembler (`llvm-mc -triple=mips -mcpu=mips32`).

Scope: the user-mode integer instructions of MIPS32 (Release 1), the single- and double-precision floating-point instructions of coprocessor 1, and the coprocessor-0 instructions an exception handler needs. Not covered: cache and TLB maintenance, `wait`, coprocessor 2, and the MIPS32 Release 2 additions.

## Notation

| Symbol | Meaning |
| --- | --- |
| `rs`, `rt`, `rd` | 5-bit register fields (bits 25:21, 20:16, 15:11); in the semantics they also stand for the register contents |
| `shamt` | 5-bit shift amount (bits 10:6) |
| `imm` | 16-bit immediate (bits 15:0) |
| `addr` | 26-bit jump field (bits 25:0) |
| SE(imm) / ZE(imm) | sign-extend / zero-extend `imm` to 32 bits |
| BTA | branch target address = PC + 4 + (SE(imm) << 2) |
| JTA | jump target address = (PC + 4)[31:28] : addr : 00 |
| M8, M16, M32 [a] | the byte, halfword or word of memory at address a |
| HI, LO | multiply/divide result registers |
| ← | is written with |
| "traps on overflow" | raises an arithmetic-overflow exception (Cause 0x30) and does not write the destination |

Register numbers: `$zero` 0, `$at` 1, `$v0`–`$v1` 2–3, `$a0`–`$a3` 4–7, `$t0`–`$t7` 8–15, `$s0`–`$s7` 16–23, `$t8`–`$t9` 24–25, `$k0`–`$k1` 26–27, `$gp` 28, `$sp` 29, `$fp` 30, `$ra` 31.

Real MIPS hardware has a **branch delay slot**: the instruction after any branch or jump executes before the transfer takes effect. The semantics below describe the transfer itself; the notes in Chapter 6 explain why programs are usually written as if there were no delay slot.

## Formats and the decoding procedure

```text
         31    26 25   21 20   16 15   11 10    6 5     0
R-type:  |  op=0 |  rs   |  rt   |  rd   | shamt | funct |
I-type:  |  op   |  rs   |  rt   |      immediate        |
J-type:  |  op   |             addr (26 bits)            |
F-type:  | op=17 |  fmt  |  ft   |  fs   |  fd   | funct |    floating-point arithmetic
```

To decode a word:

1. Write it in binary; read `op` = bits 31:26.
2. `op` = 0: R-type, look up `funct` (bits 5:0) in the R-type table.
3. `op` = 1 (REGIMM): the `rt` field selects the instruction (branches on sign, trap-immediates).
4. `op` = 2 or 3: J-type (`j`, `jal`).
5. `op` = 16: coprocessor 0; `op` = 17: floating point (coprocessor 1); `op` = 28: SPECIAL2 (`mul`, `madd`, `clz` …), selected by `funct`.
6. Any other `op`: I-type; look it up in the I-type table.

## R-type instructions (op = 0), by funct

| funct dec | hex | Mnemonic | Assembly | Operation | Notes |
| --- | --- | --- | --- | --- | --- |
| 0 | 0x00 | `sll` | `sll rd, rt, shamt` | rd ← rt << shamt | `rs` = 0; the word 0x00000000 is `nop` |
| 1 | 0x01 | `movf` / `movt` | `movf rd, rs, cc` | if FP condition cc is false (`movf`) / true (`movt`): rd ← rs | bit 16 (in `rt`) = 0 for `movf`, 1 for `movt` |
| 2 | 0x02 | `srl` | `srl rd, rt, shamt` | rd ← rt >> shamt (zeros in) | |
| 3 | 0x03 | `sra` | `sra rd, rt, shamt` | rd ← rt >> shamt (sign bit copied in) | |
| 4 | 0x04 | `sllv` | `sllv rd, rt, rs` | rd ← rt << rs[4:0] | amount in `rs` |
| 6 | 0x06 | `srlv` | `srlv rd, rt, rs` | rd ← rt >> rs[4:0] (logical) | |
| 7 | 0x07 | `srav` | `srav rd, rt, rs` | rd ← rt >> rs[4:0] (arithmetic) | |
| 8 | 0x08 | `jr` | `jr rs` | PC ← rs | procedure return: `jr $ra` |
| 9 | 0x09 | `jalr` | `jalr rd, rs` | rd ← PC + 4; PC ← rs | `jalr rs` means rd = 31 |
| 10 | 0x0A | `movz` | `movz rd, rs, rt` | if rt = 0: rd ← rs | |
| 11 | 0x0B | `movn` | `movn rd, rs, rt` | if rt ≠ 0: rd ← rs | |
| 12 | 0x0C | `syscall` | `syscall` | system-call exception (Cause 0x20) | |
| 13 | 0x0D | `break` | `break` | breakpoint exception (Cause 0x24) | |
| 15 | 0x0F | `sync` | `sync` | order earlier memory accesses before later ones | |
| 16 | 0x10 | `mfhi` | `mfhi rd` | rd ← HI | |
| 17 | 0x11 | `mthi` | `mthi rs` | HI ← rs | |
| 18 | 0x12 | `mflo` | `mflo rd` | rd ← LO | |
| 19 | 0x13 | `mtlo` | `mtlo rs` | LO ← rs | |
| 24 | 0x18 | `mult` | `mult rs, rt` | HI:LO ← rs × rt (signed, 64-bit) | |
| 25 | 0x19 | `multu` | `multu rs, rt` | HI:LO ← rs × rt (unsigned) | |
| 26 | 0x1A | `div` | `div rs, rt` | LO ← rs / rt; HI ← rs mod rt (signed, quotient truncated toward 0) | no trap if rt = 0: result unpredictable |
| 27 | 0x1B | `divu` | `divu rs, rt` | as `div`, unsigned | |
| 32 | 0x20 | `add` | `add rd, rs, rt` | rd ← rs + rt | traps on overflow |
| 33 | 0x21 | `addu` | `addu rd, rs, rt` | rd ← rs + rt | never traps |
| 34 | 0x22 | `sub` | `sub rd, rs, rt` | rd ← rs − rt | traps on overflow |
| 35 | 0x23 | `subu` | `subu rd, rs, rt` | rd ← rs − rt | never traps |
| 36 | 0x24 | `and` | `and rd, rs, rt` | rd ← rs AND rt | |
| 37 | 0x25 | `or` | `or rd, rs, rt` | rd ← rs OR rt | |
| 38 | 0x26 | `xor` | `xor rd, rs, rt` | rd ← rs XOR rt | |
| 39 | 0x27 | `nor` | `nor rd, rs, rt` | rd ← NOT (rs OR rt) | `nor rd, rs, $0` is NOT |
| 42 | 0x2A | `slt` | `slt rd, rs, rt` | rd ← 1 if rs < rt (signed), else 0 | |
| 43 | 0x2B | `sltu` | `sltu rd, rs, rt` | rd ← 1 if rs < rt (unsigned), else 0 | |
| 48 | 0x30 | `tge` | `tge rs, rt` | trap if rs ≥ rt (signed) | trap exception, Cause 0x34 |
| 49 | 0x31 | `tgeu` | `tgeu rs, rt` | trap if rs ≥ rt (unsigned) | |
| 50 | 0x32 | `tlt` | `tlt rs, rt` | trap if rs < rt (signed) | |
| 51 | 0x33 | `tltu` | `tltu rs, rt` | trap if rs < rt (unsigned) | |
| 52 | 0x34 | `teq` | `teq rs, rt` | trap if rs = rt | |
| 54 | 0x36 | `tne` | `tne rs, rt` | trap if rs ≠ rt | |

Unused fields are 0: `rs` for constant shifts, `shamt` for everything except constant shifts, `rd` for `mult`/`div`/`jr`/`mthi`/`mtlo`, and so on.

## SPECIAL2 instructions (op = 28 = 0x1C), by funct

These were added in MIPS32; they have the R-type field layout.

| funct | Mnemonic | Assembly | Operation |
| --- | --- | --- | --- |
| 0 (0x00) | `madd` | `madd rs, rt` | HI:LO ← HI:LO + rs × rt (signed) |
| 1 (0x01) | `maddu` | `maddu rs, rt` | HI:LO ← HI:LO + rs × rt (unsigned) |
| 2 (0x02) | `mul` | `mul rd, rs, rt` | rd ← low 32 bits of rs × rt; HI and LO become unpredictable |
| 4 (0x04) | `msub` | `msub rs, rt` | HI:LO ← HI:LO − rs × rt (signed) |
| 5 (0x05) | `msubu` | `msubu rs, rt` | HI:LO ← HI:LO − rs × rt (unsigned) |
| 32 (0x20) | `clz` | `clz rd, rs` | rd ← number of leading 0 bits of rs (32 if rs = 0); the `rt` field must equal `rd` |
| 33 (0x21) | `clo` | `clo rd, rs` | rd ← number of leading 1 bits of rs; `rt` must equal `rd` |

## REGIMM instructions (op = 1), selected by rt

| rt | Mnemonic | Assembly | Operation |
| --- | --- | --- | --- |
| 0 | `bltz` | `bltz rs, label` | if rs < 0: PC ← BTA |
| 1 | `bgez` | `bgez rs, label` | if rs ≥ 0: PC ← BTA |
| 2 | `bltzl` | `bltzl rs, label` | branch-likely form of `bltz` (deprecated) |
| 3 | `bgezl` | `bgezl rs, label` | branch-likely form of `bgez` (deprecated) |
| 8 | `tgei` | `tgei rs, imm` | trap if rs ≥ SE(imm) (signed) |
| 9 | `tgeiu` | `tgeiu rs, imm` | trap if rs ≥ SE(imm) (unsigned compare) |
| 10 | `tlti` | `tlti rs, imm` | trap if rs < SE(imm) (signed) |
| 11 | `tltiu` | `tltiu rs, imm` | trap if rs < SE(imm) (unsigned compare) |
| 12 | `teqi` | `teqi rs, imm` | trap if rs = SE(imm) |
| 14 | `tnei` | `tnei rs, imm` | trap if rs ≠ SE(imm) |
| 16 | `bltzal` | `bltzal rs, label` | `$ra` ← PC + 4 (always); if rs < 0: PC ← BTA |
| 17 | `bgezal` | `bgezal rs, label` | `$ra` ← PC + 4 (always); if rs ≥ 0: PC ← BTA |

A **branch-likely** instruction executes its delay slot only if the branch is taken. MIPS32 keeps them for compatibility but marks them deprecated.

## I-type instructions, by opcode

| op dec | hex | Mnemonic | Assembly | Operation | Notes |
| --- | --- | --- | --- | --- | --- |
| 4 | 0x04 | `beq` | `beq rs, rt, label` | if rs = rt: PC ← BTA | |
| 5 | 0x05 | `bne` | `bne rs, rt, label` | if rs ≠ rt: PC ← BTA | |
| 6 | 0x06 | `blez` | `blez rs, label` | if rs ≤ 0: PC ← BTA | `rt` = 0 |
| 7 | 0x07 | `bgtz` | `bgtz rs, label` | if rs > 0: PC ← BTA | `rt` = 0 |
| 8 | 0x08 | `addi` | `addi rt, rs, imm` | rt ← rs + SE(imm) | traps on overflow |
| 9 | 0x09 | `addiu` | `addiu rt, rs, imm` | rt ← rs + SE(imm) | never traps; still sign-extends |
| 10 | 0x0A | `slti` | `slti rt, rs, imm` | rt ← 1 if rs < SE(imm) (signed), else 0 | |
| 11 | 0x0B | `sltiu` | `sltiu rt, rs, imm` | rt ← 1 if rs < SE(imm) (unsigned), else 0 | sign-extend first, then compare unsigned |
| 12 | 0x0C | `andi` | `andi rt, rs, imm` | rt ← rs AND ZE(imm) | |
| 13 | 0x0D | `ori` | `ori rt, rs, imm` | rt ← rs OR ZE(imm) | |
| 14 | 0x0E | `xori` | `xori rt, rs, imm` | rt ← rs XOR ZE(imm) | |
| 15 | 0x0F | `lui` | `lui rt, imm` | rt ← imm : 0x0000 | `rs` = 0 |
| 20 | 0x14 | `beql` | `beql rs, rt, label` | branch-likely `beq` | deprecated |
| 21 | 0x15 | `bnel` | `bnel rs, rt, label` | branch-likely `bne` | deprecated |
| 22 | 0x16 | `blezl` | `blezl rs, label` | branch-likely `blez` | deprecated |
| 23 | 0x17 | `bgtzl` | `bgtzl rs, label` | branch-likely `bgtz` | deprecated |
| 32 | 0x20 | `lb` | `lb rt, imm(rs)` | rt ← SE(M8[rs + SE(imm)]) | |
| 33 | 0x21 | `lh` | `lh rt, imm(rs)` | rt ← SE(M16[rs + SE(imm)]) | address must be even |
| 34 | 0x22 | `lwl` | `lwl rt, imm(rs)` | merge the left (most significant) part of an unaligned word into rt | used in pairs with `lwr`; byte order dependent |
| 35 | 0x23 | `lw` | `lw rt, imm(rs)` | rt ← M32[rs + SE(imm)] | address must be a multiple of 4 |
| 36 | 0x24 | `lbu` | `lbu rt, imm(rs)` | rt ← ZE(M8[rs + SE(imm)]) | |
| 37 | 0x25 | `lhu` | `lhu rt, imm(rs)` | rt ← ZE(M16[rs + SE(imm)]) | |
| 38 | 0x26 | `lwr` | `lwr rt, imm(rs)` | merge the right (least significant) part of an unaligned word into rt | |
| 40 | 0x28 | `sb` | `sb rt, imm(rs)` | M8[rs + SE(imm)] ← rt[7:0] | |
| 41 | 0x29 | `sh` | `sh rt, imm(rs)` | M16[rs + SE(imm)] ← rt[15:0] | |
| 42 | 0x2A | `swl` | `swl rt, imm(rs)` | store the left part of rt to an unaligned word | pairs with `swr` |
| 43 | 0x2B | `sw` | `sw rt, imm(rs)` | M32[rs + SE(imm)] ← rt | |
| 46 | 0x2E | `swr` | `swr rt, imm(rs)` | store the right part of rt to an unaligned word | |
| 48 | 0x30 | `ll` | `ll rt, imm(rs)` | rt ← M32[…], and start a link (reservation) on that address | atomic sequences |
| 49 | 0x31 | `lwc1` | `lwc1 ft, imm(rs)` | ft ← M32[rs + SE(imm)] | FP single load |
| 53 | 0x35 | `ldc1` | `ldc1 ft, imm(rs)` | ft:ft+1 ← 64-bit M[rs + SE(imm)] | address a multiple of 8 |
| 56 | 0x38 | `sc` | `sc rt, imm(rs)` | if the link is intact: M32[…] ← rt and rt ← 1; else rt ← 0 | completes `ll` |
| 57 | 0x39 | `swc1` | `swc1 ft, imm(rs)` | M32[rs + SE(imm)] ← ft | |
| 61 | 0x3D | `sdc1` | `sdc1 ft, imm(rs)` | 64-bit M[rs + SE(imm)] ← ft:ft+1 | |

## J-type instructions

| op | Mnemonic | Assembly | Operation |
| --- | --- | --- | --- |
| 2 (0x02) | `j` | `j label` | PC ← JTA |
| 3 (0x03) | `jal` | `jal label` | `$ra` ← PC + 4; PC ← JTA |

The target must lie in the same 256 MB region as PC + 4; `addr` = JTA[27:2].

## Coprocessor 0 (op = 16 = 0x10): exception support

| Encoding | Mnemonic | Assembly | Operation |
| --- | --- | --- | --- |
| rs = 0 | `mfc0` | `mfc0 rt, rd` | rt ← coprocessor-0 register rd |
| rs = 4 | `mtc0` | `mtc0 rt, rd` | coprocessor-0 register rd ← rt |
| word 0x42000018 | `eret` | `eret` | return from exception: PC ← EPC, leave exception level |

Useful coprocessor-0 registers: 12 = Status, 13 = Cause, 14 = EPC. Exception codes in Cause (bits 6:2; the Cause value is ExcCode × 4): 0 interrupt (0x00), 4/5 address error on load/store (0x10/0x14), 8 syscall (0x20), 9 breakpoint (0x24), 10 reserved instruction (0x28), 12 arithmetic overflow (0x30), 13 trap (0x34). The handler is at 0x80000180. These instructions are privileged.

## Floating-point instructions (op = 17 = 0x11, coprocessor 1)

Thirty-two 32-bit registers `$f0`–`$f31`; a double occupies an even/odd pair and is named by the even register. The `fmt` field (bits 25:21) gives the operand type of F-type instructions: **16 = S** (single), **17 = D** (double), **20 = W** (32-bit integer). In F-type, `ft` is bits 20:16, `fs` bits 15:11, `fd` bits 10:6. Assembly order is destination first: `add.s fd, fs, ft`.

### Arithmetic and conversion (F-type), by funct

| funct | Mnemonic (`.s` or `.d`) | Assembly | Operation |
| --- | --- | --- | --- |
| 0 (0x00) | `add.fmt` | `add.s fd, fs, ft` | fd ← fs + ft |
| 1 (0x01) | `sub.fmt` | `sub.s fd, fs, ft` | fd ← fs − ft |
| 2 (0x02) | `mul.fmt` | `mul.s fd, fs, ft` | fd ← fs × ft |
| 3 (0x03) | `div.fmt` | `div.s fd, fs, ft` | fd ← fs / ft |
| 4 (0x04) | `sqrt.fmt` | `sqrt.s fd, fs` | fd ← √fs (`ft` = 0) |
| 5 (0x05) | `abs.fmt` | `abs.s fd, fs` | fd ← \|fs\| |
| 6 (0x06) | `mov.fmt` | `mov.s fd, fs` | fd ← fs |
| 7 (0x07) | `neg.fmt` | `neg.s fd, fs` | fd ← −fs |
| 12 (0x0C) | `round.w.fmt` | `round.w.s fd, fs` | fd ← fs rounded to the nearest integer (word) |
| 13 (0x0D) | `trunc.w.fmt` | `trunc.w.s fd, fs` | fd ← fs rounded toward zero |
| 14 (0x0E) | `ceil.w.fmt` | `ceil.w.s fd, fs` | fd ← fs rounded toward +∞ |
| 15 (0x0F) | `floor.w.fmt` | `floor.w.s fd, fs` | fd ← fs rounded toward −∞ |
| 17 (0x11) | `movf.fmt` / `movt.fmt` | `movf.s fd, fs, cc` | if condition cc false / true: fd ← fs |
| 18 (0x12) | `movz.fmt` | `movz.s fd, fs, rt` | if GPR rt = 0: fd ← fs |
| 19 (0x13) | `movn.fmt` | `movn.s fd, fs, rt` | if GPR rt ≠ 0: fd ← fs |
| 32 (0x20) | `cvt.s.fmt` | `cvt.s.w fd, fs` / `cvt.s.d` | convert fs (format `fmt`) to single |
| 33 (0x21) | `cvt.d.fmt` | `cvt.d.s fd, fs` / `cvt.d.w` | convert to double |
| 36 (0x24) | `cvt.w.fmt` | `cvt.w.s fd, fs` / `cvt.w.d` | convert to a 32-bit integer (current rounding mode) |
| 48–63 | `c.cond.fmt` | `c.lt.s fs, ft` | FP condition flag ← (fs cond ft); `fd` field holds cc and two zero bits (0 for flag 0) |

In a conversion the `fmt` field is the **source** format: `cvt.s.w` has fmt = 20 (W), `cvt.s.d` has fmt = 17 (D).

### Compare conditions (funct = 48 + cond)

| cond | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| name | `f` | `un` | `eq` | `ueq` | `olt` | `ult` | `ole` | `ule` |
| cond | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 |
| name | `sf` | `ngle` | `seq` | `ngl` | `lt` | `nge` | `le` | `ngt` |

The three used in practice are `c.eq` (funct 50 = 0x32), `c.lt` (60 = 0x3C) and `c.le` (62 = 0x3E). Conditions 8–15 behave like 0–7 but also signal an invalid-operation exception when an operand is a NaN.

### Moves and branches (op = 17, selected by the rs/fmt field)

| rs field | Mnemonic | Assembly | Operation |
| --- | --- | --- | --- |
| 0 | `mfc1` | `mfc1 rt, fs` | GPR rt ← bits of fs (no conversion) |
| 2 | `cfc1` | `cfc1 rt, fs` | GPR rt ← FP control register fs (31 = FCSR) |
| 4 | `mtc1` | `mtc1 rt, fs` | fs ← bits of GPR rt |
| 6 | `ctc1` | `ctc1 rt, fs` | FP control register fs ← rt |
| 8, rt = 0 | `bc1f` | `bc1f label` | if FP condition flag is false: PC ← BTA |
| 8, rt = 1 | `bc1t` | `bc1t label` | if FP condition flag is true: PC ← BTA |

FP register conventions: results `$f0`, `$f2`; arguments `$f12`, `$f14`; temporaries `$f4`–`$f10`, `$f16`, `$f18`; saved `$f20`–`$f30`.

## Opcode and function maps

Rows give the upper three bits, columns the lower three bits. "·" means not covered here.

**op field (bits 31:26)**

| op[5:3] \ op[2:0] | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 0 (0–7) | R-type | REGIMM | `j` | `jal` | `beq` | `bne` | `blez` | `bgtz` |
| 1 (8–15) | `addi` | `addiu` | `slti` | `sltiu` | `andi` | `ori` | `xori` | `lui` |
| 2 (16–23) | COP0 | COP1 (FP) | · | · | `beql` | `bnel` | `blezl` | `bgtzl` |
| 3 (24–31) | · | · | · | · | SPECIAL2 | · | · | · |
| 4 (32–39) | `lb` | `lh` | `lwl` | `lw` | `lbu` | `lhu` | `lwr` | · |
| 5 (40–47) | `sb` | `sh` | `swl` | `sw` | · | · | `swr` | · |
| 6 (48–55) | `ll` | `lwc1` | · | · | · | `ldc1` | · | · |
| 7 (56–63) | `sc` | `swc1` | · | · | · | `sdc1` | · | · |

**funct field for op = 0 (bits 5:0)**

| funct[5:3] \ funct[2:0] | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 0 (0–7) | `sll` | `movf`/`movt` | `srl` | `sra` | `sllv` | · | `srlv` | `srav` |
| 1 (8–15) | `jr` | `jalr` | `movz` | `movn` | `syscall` | `break` | · | `sync` |
| 2 (16–23) | `mfhi` | `mthi` | `mflo` | `mtlo` | · | · | · | · |
| 3 (24–31) | `mult` | `multu` | `div` | `divu` | · | · | · | · |
| 4 (32–39) | `add` | `addu` | `sub` | `subu` | `and` | `or` | `xor` | `nor` |
| 5 (40–47) | · | · | `slt` | `sltu` | · | · | · | · |
| 6 (48–55) | `tge` | `tgeu` | `tlt` | `tltu` | `teq` | · | `tne` | · |
| 7 (56–63) | · | · | · | · | · | · | · | · |

Reading a map: `lw` sits in row 4, column 3, so op = 4·8 + 3 = 35 = 100011₂; `slt` sits in row 5, column 2, so funct = 42 = 101010₂.

## Common pseudoinstructions

These are assembler conveniences with no encoding of their own (one usual expansion is shown; `$at` is the scratch register).

| Pseudoinstruction | Expansion |
| --- | --- |
| `nop` | `sll $0, $0, 0` |
| `move rd, rs` | `addu rd, rs, $0` |
| `not rd, rs` | `nor rd, rs, $0` |
| `neg rd, rs` | `sub rd, $0, rs` |
| `li rd, imm16` | `addiu rd, $0, imm` (signed 16-bit) or `ori rd, $0, imm` (unsigned 16-bit) |
| `li rd, imm32` | `lui rd, upper` ; `ori rd, rd, lower` |
| `la rd, label` | `lui rd, upper(label)` ; `ori rd, rd, lower(label)` |
| `b label` | `beq $0, $0, label` |
| `beqz rs, label` / `bnez` | `beq rs, $0, label` / `bne rs, $0, label` |
| `blt rs, rt, L` / `bge` | `slt $at, rs, rt` ; `bne $at, $0, L` / `beq $at, $0, L` |
| `bgt rs, rt, L` / `ble` | `slt $at, rt, rs` ; `bne $at, $0, L` / `beq $at, $0, L` |
| `bltu`, `bgeu`, … | as above with `sltu` |

## Lab subset

The repository's teaching core implements only the following, not the publisher's instruction table:

| Class | Lab operations | Visible effect |
| --- | --- | --- |
| Register arithmetic and bitwise | ADDU, SUBU, AND, OR, SLT | Write destination register unless it is r0; SLT compares signed operands |
| Immediate arithmetic | ADDIU | Sign-extend 16-bit immediate and add modulo 2³² |
| Word transfer | LW, SW | Access aligned data word at base plus signed byte displacement |
| Conditional control | BEQ | If registers match, PC becomes PC+4+4×signed immediate |
| Lab controls | zero-write shift NOP, teaching HALT | NOP only advances PC; HALT stops at current PC |

For example, the first word of the lab's `program.hex`, `0x24010006`, decodes as op 9, rs 0, rt 1, imm 6: `addiu $at, $zero, 6`, i.e. register 1 ← 6.

## Encoding and decoding exercises

**B.1 (encode, R-type)** Encode `srav $t3, $s1, $a2`.

**Solution.** funct 7. In a variable shift the amount register is `rs`: rs = `$a2` = 6 = 00110, rt = `$s1` = 17 = 10001, rd = `$t3` = 11 = 01011, shamt = 0.

```text
000000 00110 10001 01011 00000 000111
0000 0000 1101 0001 0101 1000 0000 0111  = 0x00D15807
```

(Putting `$s1` in `rs` by habit would give the wrong word 0x02265807.)

**B.2 (encode, I-type store)** Encode `sh $t7, -6($gp)`.

**Solution.** op 41 = 101001; base rs = `$gp` = 28 = 11100; rt = `$t7` = 15 = 01111 (the register being stored); imm = −6 = 0xFFFA (6 = 0000 0000 0000 0110, invert 1111 1111 1111 1001, add 1 → 1111 1111 1111 1010).

```text
101001 11100 01111 1111111111111010
1010 0111 1000 1111 1111 1111 1111 1010  = 0xA78FFFFA
```

**B.3 (decode, with semantics)** Decode `0x0109001A`; then give `HI` and `LO` if `$t0` = 100 and `$t1` = −7 beforehand.

**Solution.** 0000 0001 0000 1001 0000 0000 0001 1010 → op 0, rs 01000 = 8 (`$t0`), rt 01001 = 9 (`$t1`), rd 0, shamt 0, funct 011010 = 26: **`div $t0, $t1`**. Signed division truncates toward zero: 100 / −7 = −14.28… → quotient −14, remainder 100 − (−14)(−7) = 100 − 98 = 2. So `LO = 0xFFFFFFF2` (−14) and `HI = 0x00000002`; the remainder has the sign of the dividend.

**B.4 (decode, special opcodes)** Decode `0x46264101`, and decode `0x0501FFFD` located at address `0x00400050` (give its target).

**Solution.** `0x46264101` = 010001 10001 00110 01000 00100 000001: op 17 (floating point), fmt 17 = D, ft = 6, fs = 8, fd = 4, funct 1 = `sub`: **`sub.d $f4, $f8, $f6`** (`$f4:$f5` ← `$f8:$f9` − `$f6:$f7`). `0x0501FFFD` = 000001 01000 00001 1111111111111101: op 1 (REGIMM), rs = 8 (`$t0`), rt = 1 → `bgez`; imm = 0xFFFD = −3. BTA = 0x00400054 + (−3 × 4) = 0x00400054 − 0xC = **0x00400048**: **`bgez $t0, 0x00400048`**.

**B.5 (encode targets)** A `beq $s0, $s1, L1` and a `j L2` are each to be placed at address `0x00400ABC`, with L1 = `0x00400B00` and L2 = `0x00400008`. Encode both.

**Solution.** Branch: imm = (0x00400B00 − (0x00400ABC + 4))/4 = (0xB00 − 0xAC0)/4 = 0x40/4 = 16 = 0x0010; op 4, rs = `$s0` = 16, rt = `$s1` = 17:

```text
000100 10000 10001 0000000000010000
0001 0010 0001 0001 0000 0000 0001 0000  = 0x12110010
```

Jump: (PC + 4)[31:28] = 0000 matches L2[31:28] = 0000, so it is reachable; addr = 0x00400008 >> 2 = 0x0100002:

```text
000010 00000100000000000000000010
0000 1000 0001 0000 0000 0000 0000 0010  = 0x08100002
```

The final word sentinel and no-delay-slot convention are educational choices, not statements about historical MIPS. See [runnable examples](../examples/README.md#mips) or the [first-edition source](https://www.sciencedirect.com/science/book/9780123704979).
