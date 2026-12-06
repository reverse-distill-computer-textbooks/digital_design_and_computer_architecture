# Appendix B: MIPS Instructions

The printed instruction appendix is a lookup aid. In a quick decode, identify the opcode format first, then the field roles and any opcode-specific interpretation such as sign extension or signed comparison. The following is the subset implemented here, not a copy of the publisher’s instruction table.

| Class | Lab operations | Visible effect |
| --- | --- | --- |
| Register arithmetic and bitwise | ADDU, SUBU, AND, OR, SLT | Write destination register unless it is r0; SLT compares signed operands |
| Immediate arithmetic | ADDIU | Sign-extend 16-bit immediate and add modulo 2³² |
| Word transfer | LW, SW | Access aligned data word at base plus signed byte displacement |
| Conditional control | BEQ | If registers match, PC becomes PC+4+4×signed immediate |
| Lab controls | zero-write shift NOP, teaching HALT | NOP only advances PC; HALT stops at current PC |

The final word sentinel and no-delay-slot convention are educational choices, not statements about historical MIPS. See [runnable examples](../examples/README.md#mips) or the [first-edition source](https://www.sciencedirect.com/science/book/9780123704979).
