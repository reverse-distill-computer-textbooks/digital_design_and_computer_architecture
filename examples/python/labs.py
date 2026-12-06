"""Original no-delay-slot MIPS teaching subset and logic experiments."""
from pathlib import Path

MASK = 0xFFFFFFFF
HALT = MASK


def signed(value, width):
    return (value & ((1 << (width - 1)) - 1)) - (value & (1 << (width - 1)))


def add(a, b, width):
    mask = (1 << width) - 1
    a, b = a & mask, b & mask
    full = a + b
    out = full & mask
    carry = full > mask
    overflow = ((a ^ b) & (1 << (width - 1))) == 0 and ((a ^ out) & (1 << (width - 1))) != 0
    return out, carry, overflow


def sequence(state, reset, enabled):
    return 0 if reset else (state + 1) & 3 if enabled else state


def cache_misses(trace, sets, line_bytes):
    tags = [None] * sets
    misses = 0
    for address in trace:
        tag, index = divmod(address // line_bytes, sets)
        if tags[index] != tag:
            tags[index] = tag
            misses += 1
    return misses


class Core:
    def __init__(self, program):
        self.pc, self.retired = 0, 0
        self.regs, self.ram = [0] * 32, [0] * 32
        self.program = program
        self.stopped = False

    def run(self, limit=200):
        while not self.stopped and self.retired < limit:
            self.step()
        if not self.stopped:
            raise ValueError("instruction budget exhausted")

    def step(self):
        if self.stopped:
            return
        pc = self.pc
        if pc % 4 or pc // 4 >= len(self.program):
            raise ValueError("bad instruction address")
        word = self.program[pc // 4]
        op, rs, rt, rd = (word >> 26), ((word >> 21) & 31), ((word >> 16) & 31), ((word >> 11) & 31)
        a, b = self.regs[rs], self.regs[rt]
        imm, next_pc = signed(word & 0xffff, 16), (pc + 4) & MASK
        dest = value = 0
        if word == HALT:
            self.stopped, next_pc = True, pc
        elif word == 0:
            pass  # exact encoding of sll $0,$0,0
        elif op == 0 and (word >> 6) & 31 == 0:
            func = word & 63
            funcs = {
                33: lambda: a + b, 35: lambda: a - b,
                36: lambda: a & b, 37: lambda: a | b,
                42: lambda: int(signed(a, 32) < signed(b, 32)),
            }
            if func not in funcs:
                raise ValueError("unsupported function")
            dest, value = rd, funcs[func]()
        elif op == 9:
            dest, value = rt, a + imm
        elif op in (35, 43):
            address = (a + imm) & MASK
            if address % 4 or address // 4 >= len(self.ram):
                raise ValueError("bad data address")
            if op == 35:
                dest, value = rt, self.ram[address // 4]
            else:
                self.ram[address // 4] = b
        elif op == 4:
            if a == b:
                next_pc = (next_pc + 4 * imm) & MASK
        else:
            raise ValueError("unsupported instruction")
        if dest:
            self.regs[dest] = value & MASK
        self.pc = next_pc
        self.retired += 1


def main():
    assert add(14, 3, 4) == (1, True, False)
    assert add(7, 1, 4) == (8, False, True)
    assert signed(0xfe, 8) == -2
    assert [sequence(s, r, e) for s, r, e in [(2, 1, 1), (3, 0, 0), (3, 0, 1)]] == [0, 3, 0]
    assert cache_misses([0, 4, 0, 64, 0], 4, 16) == 3
    assert cache_misses([0, 64, 0, 64], 4, 16) == 4
    program = [int(line, 16) for line in Path(__file__).parents[1].joinpath("program.hex").read_text().splitlines()]
    core = Core(program)
    core.run()
    assert core.regs[:11] == [0, 6, MASK-1, 4, 4, 0, 12, 1, 5, 4, 8]
    assert core.ram[2:4] == [4, 12]
    assert (core.pc, core.retired) == (80, 27)
    for bad in [0x00010840, 0xFC000000, 0x8C010002]:
        try:
            Core([bad]).step()
        except ValueError as error:
            assert str(error) != "instruction budget exhausted"
        else:
            raise AssertionError("unsupported or misaligned word retired")
    print("bits, sequence, cache, MIPS state and rejects: ok")


if __name__ == "__main__":
    main()
