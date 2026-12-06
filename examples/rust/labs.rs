//! Original teaching subset, no delay slots, no third-party crates.
const HALT: u32 = u32::MAX;

fn add(a: u32, b: u32, width: u32) -> (u32, bool, bool) {
    assert!((1..=32).contains(&width));
    let mask = (1_u64 << width) - 1;
    let (a, b) = (u64::from(a) & mask, u64::from(b) & mask);
    let full = a + b;
    let result = full & mask;
    let sign = 1 << (width - 1);
    (result as u32, full > mask, (a ^ b) & sign == 0 && (a ^ result) & sign != 0)
}

fn sequence(state: u32, reset: bool, enabled: bool) -> u32 {
    if reset { 0 } else if enabled { (state + 1) & 3 } else { state }
}

fn cache_misses(trace: &[usize], sets: usize, block: usize) -> usize {
    let mut tags = vec![None; sets];
    let mut misses = 0;
    for &address in trace {
        let line = address / block;
        let slot = &mut tags[line % sets];
        let tag = line / sets;
        if *slot != Some(tag) {
            *slot = Some(tag);
            misses += 1;
        }
    }
    misses
}

#[derive(Default)]
struct Core {
    pc: u32,
    regs: [u32; 32],
    ram: [u32; 32],
    retired: usize,
    stopped: bool,
}

impl Core {
    fn step(&mut self, program: &[u32]) -> Result<(), &'static str> {
        if self.stopped { return Ok(()); }
        let pc = self.pc;
        if pc % 4 != 0 { return Err("misaligned instruction address"); }
        let word = *program.get((pc / 4) as usize).ok_or("bad instruction address")?;
        let (op, rs, rt, rd) = (word >> 26, (word >> 21) & 31, (word >> 16) & 31, (word >> 11) & 31);
        let (a, b) = (self.regs[rs as usize], self.regs[rt as usize]);
        let imm = word as i16 as i32 as u32;
        let mut next = pc.wrapping_add(4);
        let mut write = None;
        match (word, op) {
            (HALT, _) => { self.stopped = true; next = pc; }
            (0, _) => {}
            (_, 0) if (word >> 6) & 31 == 0 => {
                let value = match word & 63 {
                    33 => a.wrapping_add(b), 35 => a.wrapping_sub(b),
                    36 => a & b, 37 => a | b,
                    42 => if (a as i32) < (b as i32) { 1 } else { 0 },
                    _ => return Err("unsupported function"),
                };
                write = Some((rd, value));
            }
            (_, 9) => write = Some((rt, a.wrapping_add(imm))),
            (_, 35 | 43) => {
                let address = a.wrapping_add(imm);
                if address % 4 != 0 { return Err("misaligned data address"); }
                let slot = self.ram.get_mut((address / 4) as usize).ok_or("bad data address")?;
                if op == 35 { write = Some((rt, *slot)); } else { *slot = b; }
            }
            (_, 4) => {
                if a == b { next = next.wrapping_add(imm.wrapping_mul(4)); }
            }
            _ => return Err("unsupported instruction"),
        }
        if let Some((dest, value)) = write {
            if dest != 0 { self.regs[dest as usize] = value; }
        }
        self.pc = next;
        self.retired += 1;
        Ok(())
    }

    fn run(&mut self, program: &[u32], limit: usize) -> Result<(), &'static str> {
        for _ in 0..limit {
            self.step(program)?;
            if self.stopped { return Ok(()); }
        }
        Err("instruction budget exhausted")
    }
}

fn main() {
    assert_eq!(add(14, 3, 4), (1, true, false));
    assert_eq!(add(7, 1, 4), (8, false, true));
    assert_eq!(0xfe_u8 as i8, -2);
    assert_eq!([sequence(2, true, true), sequence(3, false, false), sequence(3, false, true)], [0, 3, 0]);
    assert_eq!(cache_misses(&[0, 4, 0, 64, 0], 4, 16), 3);
    assert_eq!(cache_misses(&[0, 64, 0, 64], 4, 16), 4);
    let program: Vec<_> = include_str!("../program.hex").lines()
        .map(|s| u32::from_str_radix(s, 16).unwrap()).collect();
    let mut core = Core::default();
    core.run(&program, 200).unwrap();
    assert_eq!(core.regs[..11], [0, 6, u32::MAX-1, 4, 4, 0, 12, 1, 5, 4, 8]);
    assert_eq!(core.ram[2..4], [4, 12]);
    assert_eq!((core.pc, core.retired), (80, 27));
    for bad in [0x00010840, 0xFC000000, 0x8C010002] {
        let mut core = Core::default();
        assert!(core.step(&[bad]).is_err());
        assert_eq!((core.pc, core.retired), (0, 0));
    }
    println!("bits, sequence, cache, MIPS state and rejects: ok");
}
