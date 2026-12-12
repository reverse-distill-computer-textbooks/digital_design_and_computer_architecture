# 8. Memory Systems

*2007 first edition · MIPS track · Independent notes*

## Learning goals

After working through this chapter you should be able to:

- Explain temporal and spatial locality and why a hierarchy of cache, main memory and disk gives the illusion of a memory that is both large and fast.
- Compute hit rate, miss rate and average memory access time (AMAT) for one-level, two-level and virtual-memory hierarchies.
- Split an address into tag, set, block offset and byte offset for direct-mapped, N-way set associative and fully associative caches, and trace a sequence of loads and stores through each, including LRU replacement.
- Compare write-through and write-back caches, with and without write allocation, by counting memory traffic.
- Classify misses as compulsory, capacity or conflict and name the design change that reduces each.
- Translate virtual addresses to physical addresses with single-level and two-level page tables and a TLB, explain page faults and memory protection, and size a page table.
- Design the address decoding for memory-mapped I/O and write MIPS code that talks to a device.

Notation used throughout (all sizes in 32-bit words unless stated): **C** = cache capacity, **b** = block size, **B** = C/b = number of blocks, **N** = associativity (blocks per set), **S** = B/N = number of sets. Addresses are 32-bit MIPS byte addresses, so the low 2 bits of a word address are the byte offset.

## 8.1 Hierarchy and locality

A processor would like a memory that is as fast as its registers and as big as its disk. No single technology is both: fast memories (SRAM) are small and expensive per bit, big memories (DRAM, and even more so magnetic disk) are slow. Over the years processor speed has also grown faster than DRAM speed, so the gap keeps widening. The solution is a **memory hierarchy**:

| Level | Technology | Typical access time (orders of magnitude) | Typical size |
|---|---|---|---|
| Cache | SRAM, on the processor chip | about 1 ns (one to a few cycles) | KB to a few MB |
| Main memory | DRAM | tens to about a hundred ns | hundreds of MB to GB |
| Virtual memory | hard disk | milliseconds (millions of cycles) | hundreds of GB |

The hierarchy works because programs show **locality**:

- **Temporal locality**: a location used recently is likely to be used again soon (loop variables, loop instructions, the stack). The hierarchy exploits it by keeping recently used data in the faster level.
- **Spatial locality**: locations near a recently used one are likely to be used soon (sequential instructions, walking an array). The hierarchy exploits it by moving a whole **block** of neighbouring words at a time.

When the data is found in a level, it is a **hit**; otherwise a **miss**, and the request goes to the next level down. Each level holds a subset of the level below it. A program with poor locality (for example, random accesses over a huge array) can lose most of the benefit and run at the speed of the slow level.

## 8.2 Performance arithmetic

```text
miss rate MR = misses / total accesses = 1 − hit rate
hit rate  HR = hits / total accesses

AMAT = t_cache + MR_cache · (t_MM + MR_MM · t_VM)
```

Here t_cache, t_MM and t_VM are the access times of the cache, main memory and virtual memory (disk), and MR_MM is the fraction of main-memory accesses that miss in main memory (page faults). Every access pays the cache time; only misses pay the main-memory time; only the misses of those misses pay the disk time. This is a simple blocking model: one access at a time, no overlap of misses.

Quick check from the original note: hit time 1 ns, 5% miss rate, 40 ns extra miss penalty: AMAT = 1 + 0.05 × 40 = 3 ns.

#### Worked example 8.1: AMAT with and without page faults

A cache hits in 1 cycle and has a 4% miss rate; main memory takes 80 cycles.

```text
AMAT = 1 + 0.04 × 80 = 1 + 3.2 = 4.2 cycles
```

Now add virtual memory: 0.01% of main-memory accesses (MR_MM = 0.0001) are page faults costing 5,000,000 cycles.

```text
AMAT = 1 + 0.04 × (80 + 0.0001 × 5,000,000)
     = 1 + 0.04 × (80 + 500)
     = 1 + 0.04 × 580 = 24.2 cycles
```

A fault rate of one in ten thousand main-memory accesses makes the average access almost six times slower. Page faults must be extremely rare for virtual memory to be usable. Working backwards in the cache-only case: to reach AMAT = 2 cycles the miss rate must be at most (2 − 1)/80 = 1.25%.

#### Worked example 8.2: hit rate of a loop

This MIPS loop runs five times and loads three words per iteration (instruction fetches go to a separate instruction cache and are not counted):

```mips
        addi $t0, $0, 5          # loop counter
loop:   beq  $t0, $0, done
        lw   $t1, 0x20($0)       # word address 0x20
        lw   $t2, 0x24($0)       # word address 0x24
        lw   $t3, 0x60($0)       # word address 0x60
        addi $t0, $t0, -1
        j    loop
done:
```

The data cache has C = 8 words and b = 2 words (8-byte blocks), so B = 4 blocks.

Direct mapped (S = 4): byte offset = bits 1:0, block offset = bit 2, set = bits 4:3, tag = bits 31:5.

```text
0x20 = ...0010 0000 → set 0, tag 1, word 0 of the block
0x24 = ...0010 0100 → set 0, tag 1, word 1 (same block as 0x20)
0x60 = ...0110 0000 → set 0, tag 3   (different block, same set)

iteration 1:  0x20 miss (compulsory), 0x24 hit (spatial locality), 0x60 miss, evicts tag 1
iteration 2+: 0x20 miss (evicts tag 3), 0x24 hit, 0x60 miss (evicts tag 1)
misses = 2 per iteration × 5 = 10 of 15 → MR = 66.7%, HR = 33.3%
```

Two-way set associative with the same C and b (S = 2, set = bit 3): 0x20 and 0x60 still both map to set 0, but the set now holds two blocks. Only the first iteration misses (twice): MR = 2/15 = 13.3%. (Both traces were run in a Python cache simulator.)

## 8.3 Caches

A cache answers three questions: **what data is held**, **how is it found**, and **what is replaced** when the cache is full.

### What data is held

Ideally the cache would hold exactly the data the processor will need next; it cannot know the future, so it uses the past. It keeps recently used data (temporal locality) and fetches a whole block around each missed word (spatial locality). Every block slot has a **valid bit** (V) saying whether it holds real data; at reset all valid bits are 0.

### How is data found: the address breakdown

Memory addresses are divided into fields. From least to most significant:

```text
| tag | set index | block offset | byte offset |
         log₂S       log₂b           2
tag bits = 32 − log₂S − log₂b − 2
```

- The **byte offset** picks a byte within the 4-byte word (ignored for word accesses).
- The **block offset** picks the word within the b-word block.
- The **set index** picks the set, the only place in the cache the block may live.
- The **tag** is stored with the block and compared with the address to tell which of the many memory blocks that map to this set is actually present.

A **hit** occurs when some way of the selected set has V = 1 and a stored tag equal to the address tag.

#### Direct mapped (N = 1)

Each set holds one block, so S = B and each memory block has exactly one possible place. Hardware: index the set, compare one tag, check V. Simple and fast, but two blocks that map to the same set evict each other even if the rest of the cache is empty: these are **conflict misses**.

#### N-way set associative

Each set holds N blocks (ways), S = B/N. A block may be in any way of its set. Hardware: read all N ways of the set in parallel, compare N tags with N comparators, OR the matches to form Hit, and use a mux to select the data from the matching way. Fewer conflict misses than direct mapped, at the cost of comparators, a data mux (slower hit time) and a replacement policy.

#### Fully associative (S = 1)

One set containing all B blocks: there are no set bits, and every tag in the cache is compared on every access. No conflict misses, but B comparators make it expensive, so it is used only for small structures such as TLBs.

All three are the same structure with different N: direct mapped is 1-way set associative, and fully associative is B-way set associative.

#### Worked example 8.3: address breakdown for three organizations

A 16 KiB cache with 16-byte blocks: C = 4096 words, b = 4 words, B = 1024 blocks. Split the address 0x0040A6F8.

```text
                      N     S      byte  block  set  tag   storage for tag+V
Direct mapped         1     1024    2     2     10   18    1024 × 19 = 19,456 bits
4-way set assoc.      4     256     2     2      8   20    1024 × 21 = 21,504 bits
Fully associative     1024  1       2     2      0   28    1024 × 29 = 29,696 bits

0x0040A6F8 = 0000 0000 0100 0000 1010 0110 1111 1000
byte offset (bits 1:0) = 00, block offset (bits 3:2) = 10 → word 2 of the block

Direct mapped:     set = bits 13:4  = 0x26F (623)   tag = bits 31:14 = 0x102
4-way:             set = bits 11:4  = 0x6F  (111)   tag = bits 31:12 = 0x40A
Fully associative: no set field                     tag = bits 31:4  = 0x40A6F
```

The data itself is 16 KiB = 131,072 bits in every case; higher associativity costs more tag storage and more comparators. (Field values computed in Python.)

#### Worked example 8.4: one trace, three organizations

C = 16 words, b = 1 word. A loop reads 0x100, 0x104, 0x140 four times (12 accesses).

```text
Direct mapped, S = 16: set = bits 5:2, tag = bits 31:6
  0x100 → set 0, tag 0x4      0x104 → set 1, tag 0x4      0x140 → set 0, tag 0x5

access   1:0x100 2:0x104 3:0x140 4:0x100 5:0x104 6:0x140 ... 12:0x140
result   miss    miss    miss    miss    hit     miss    ...
set 0    tag4    tag4    tag5    tag4    tag4    tag5    (ping-pongs every access)
→ iterations 2–4 each miss on 0x100 and 0x140: 3 + 3×2 = 9 misses, MR = 75%

2-way, S = 8: set = bits 4:2, tag = bits 31:5
  0x100 → set 0, tag 0x8      0x104 → set 1, tag 0x8      0x140 → set 0, tag 0xA
  Set 0 holds both 0x100 and 0x140: only the 3 compulsory misses, MR = 3/12 = 25%

Fully associative (16 ways, one set): also 3 misses, MR = 25%
```

All the misses removed by associativity were conflict misses. These results come from the Python simulator.

### Block size

A block of b words exploits spatial locality: one miss brings in b neighbouring words. With b > 1 the block offset field appears in the address, and on a miss the whole block is fetched from memory.

#### Worked example 8.5: block size and a sequential scan

Read 16 consecutive words starting at 0x200, with C = 16 words, direct mapped.

```text
b = 1 (16 sets): every word is a different block → 16 compulsory misses, MR = 100%
b = 4 (4 sets: block offset bits 3:2, set bits 5:4, tag bits 31:6):
  0x200 miss (fetch 0x200–0x20C), 0x204 hit, 0x208 hit, 0x20C hit,
  0x210 miss (fetch 0x210–0x21C), 3 hits, ... → 4 misses, MR = 25%
```

Larger blocks lower the miss rate only up to a point. For a fixed capacity, larger blocks mean fewer blocks, so more of them collide and data that is never used gets fetched; and each miss takes longer because more words must be transferred (a larger **miss penalty**). Miss rate as a function of block size therefore falls and then rises again, especially in small caches.

### What data is replaced

In a direct-mapped cache there is no choice: the new block replaces the one in its set. In an associative cache the controller picks a victim among the N ways of the set.

- **Least recently used (LRU)**: evict the block whose last use is oldest. It exploits temporal locality. For a 2-way cache one **use bit U** per set suffices: it names the least recently used way and flips on every access to the other way. For higher associativity exact LRU needs more state, so caches use **pseudo-LRU** approximations.
- **FIFO** (oldest loaded block) and **random** replacement are cheaper alternatives.

#### Worked example 8.6: LRU traced

(a) Two-way set associative, C = 8 words, b = 1 (S = 4, set = bits 3:2, tag = bits 31:4). The addresses 0x20, 0x60 and 0xA0 all map to set 0 (tags 0x2, 0x6, 0xA). U names the LRU way.

```text
access  result                     way 0   way 1   U (LRU way)
0x20    miss, fill way 0           0x20    –       1
0x60    miss, fill way 1           0x20    0x60    0
0x20    hit in way 0               0x20    0x60    1
0xA0    miss, evict way 1 (0x60)   0x20    0xA0    0
0x60    miss, evict way 0 (0x20)   0x60    0xA0    1
0x20    miss, evict way 1 (0xA0)   0x60    0x20    0
```

Three blocks cycling through a two-way set defeat LRU: after the first hit every access misses.

(b) LRU versus FIFO in a fully associative cache of four one-word blocks, blocks referenced in the order A B C D A E A B F A (most recently used on the right):

```text
ref    LRU result  LRU contents      FIFO result  FIFO contents (oldest left)
A      miss        A                 miss         A
B      miss        AB                miss         AB
C      miss        ABC               miss         ABC
D      miss        ABCD              miss         ABCD
A      hit         BCDA              hit          ABCD
E      miss (B)    CDAE              miss (A)     BCDE
A      hit         CDEA              miss (B)     CDEA
B      miss (C)    DEAB              miss (C)     DEAB
F      miss (D)    EABF              miss (D)     EABF
A      hit         EBFA              hit          EABF
```

LRU: 7 misses; FIFO: 8 misses. FIFO evicted A at the sixth reference even though A had just been used, because A was the oldest block loaded. (Both columns were produced by the Python simulator.)

### Write policies

Stores raise two questions.

**When is memory updated?**

- **Write-through**: every store writes both the cache and main memory. Memory is always up to date, but every store costs a memory write (usually softened by a write buffer).
- **Write-back**: a store writes only the cache and sets the block's **dirty bit** D. The block is written to memory only when it is evicted, and only if D = 1. Repeated stores to the same block cost one memory write.

**What happens on a write miss?**

- **Write allocate**: fetch the block into the cache, then write it (natural partner of write-back).
- **No-write-allocate** (write around): write the word to memory and leave the cache unchanged (natural partner of write-through).

#### Worked example 8.7: counting memory traffic

Direct-mapped cache, C = 8 words, b = 4 words (S = 2: block offset bits 3:2, set bit 4, tag bits 31:5). The program does:

```text
sw 0x00, sw 0x04, lw 0x08, sw 0x00, lw 0x20, lw 0x00, sw 0x24
```

All of 0x00–0x0C (block 0) and 0x20–0x2C (block 2) map to set 0.

Write-back with write allocate:

```text
sw 0x00  miss: fetch block 0 (4 words), write, D = 1
sw 0x04  hit,  D = 1
lw 0x08  hit
sw 0x00  hit
lw 0x20  miss: block 0 is dirty → write back 4 words, fetch block 2 (4 words)
lw 0x00  miss: block 2 clean → just fetch block 0 (4 words)
sw 0x24  miss: block 0 clean → fetch block 2 (4 words), write, D = 1
Total: 4 misses, 3 hits; 16 words read, 4 words written (+4 more when the dirty
block 2 is eventually evicted)
```

Write-through with no-write-allocate:

```text
sw 0x00  miss: write 1 word to memory, cache unchanged
sw 0x04  miss: write 1 word to memory
lw 0x08  miss: fetch block 0 (4 words)
sw 0x00  hit:  update cache and write 1 word to memory
lw 0x20  miss: fetch block 2 (4 words), replacing clean block 0
lw 0x00  miss: fetch block 0 (4 words)
sw 0x24  miss: write 1 word to memory
Total: 6 misses, 1 hit; 12 words read, 4 words written
```

Where write-back really wins is repeated stores to hot data. A loop that does `lw`/`addi`/`sw` on one counter variable ten times: write-through writes memory 10 times; write-back writes the block once, when it is finally evicted (4 words for a 4-word block). (All counts are from the Python simulator.)

### Advanced cache design

#### Multilevel caches

A large cache has a lower miss rate but a longer hit time. Modern systems use a small, fast **L1** cache (often split into instruction and data caches so that fetch and load/store do not compete) backed by a larger, slower **L2** cache, and sometimes an L3. The L1 is kept small so that it hits in a cycle or two; the L2 catches most L1 misses before they go to DRAM.

```text
AMAT = t_L1 + MR_L1 · (t_L2 + MR_L2 · t_MM)
```

Here MR_L2 is the **local** miss rate of L2 (misses in L2 divided by accesses that reach L2). The **global** L2 miss rate, the fraction of all processor accesses that go to main memory, is MR_L1 × MR_L2.

**Worked example 8.8: adding an L2.**

L1: 1 cycle, 5% miss rate. Main memory: 100 cycles. An L2 with 10-cycle access and a 20% local miss rate is added.

```text
Without L2:  AMAT = 1 + 0.05 × 100 = 6.0 cycles
With L2:     AMAT = 1 + 0.05 × (10 + 0.20 × 100) = 1 + 0.05 × 30 = 2.5 cycles
Global L2 miss rate = 0.05 × 0.20 = 1% of all accesses reach DRAM
```

A 20% local miss rate looks bad in isolation, but the L2 sees only the hard 5% of accesses; it still more than halves the AMAT.

#### Reducing miss rate: compulsory, capacity, conflict

| Miss type | Definition | Remedy | Side effect |
|---|---|---|---|
| Compulsory (cold) | first reference to a block; would miss in any cache | larger blocks, prefetching | larger miss penalty; fewer blocks |
| Capacity | cache too small to hold everything the program uses repeatedly; would miss even in a fully associative cache of the same size | larger cache | longer hit time, more area |
| Conflict | too many blocks map to the same set; would hit in a fully associative cache of the same size | higher associativity | comparators, slower hit, more power |

To classify a miss in a trace, simulate a fully associative LRU cache of the same capacity alongside: a first-ever reference is compulsory; otherwise, if the fully associative cache also misses it is capacity, and if it hits it is conflict.

#### The write policy in a hierarchy

Write-back is the usual choice for caches close to large, slow memories (and always for virtual memory), because it turns many stores into one block write. Write-through is simpler and keeps memory consistent, which helps with I/O and multiprocessors; it relies on a write buffer to avoid stalling on every store.

## 8.4 Virtual memory

**Virtual memory** uses the disk as the bottom level of the hierarchy and main memory as a cache for it. Each program sees a large private **virtual address space**; hardware and the operating system map the parts in use onto **physical memory** (DRAM). Benefits: programs can be bigger than physical memory, many programs share memory safely, and each program can be written as if it owned the whole address space.

Vocabulary maps onto cache terms: a **page** is the block (typically 4 KiB), a **page fault** is the miss, and **address translation** finds where a page lives. Because a page fault costs millions of cycles, virtual memory is fully associative (any virtual page may go in any physical page), uses write-back (with a dirty bit), and leaves the miss handling and replacement decisions to operating-system software.

### Address translation and page tables

```text
virtual address  = | virtual page number (VPN) | page offset |
physical address = | physical page number (PPN) | page offset |
page offset bits = log₂(page size)      (unchanged by translation)
```

The **page table** has one entry per virtual page, indexed by VPN. Each **page table entry (PTE)** holds a valid bit and, if the page is in memory, its PPN (plus protection, dirty and use bits). The page table itself lives in main memory, and a **page table register** holds its base address. Translation:

1. Split the virtual address into VPN and offset.
2. Read PTE = page_table[VPN].
3. If V = 0, raise a **page fault**: the OS loads the page from disk (evicting another if needed), updates the PTE and restarts the instruction.
4. Otherwise PA = {PPN, offset}.

#### Worked example 8.9: translating addresses

A system has 32-bit virtual addresses, 1 GiB of physical memory (30-bit physical addresses) and 4 KiB pages. So the offset is 12 bits, the VPN 20 bits and the PPN 18 bits. Part of the page table:

| VPN | V | PPN |
|---|---|---|
| 0x00400 | 1 | 0x0A3C1 |
| 0x00401 | 1 | 0x0A3C2 |
| 0x00403 | 1 | 0x2B1F5 |
| 0x10008 | 1 | 0x00F17 |
| 0x10010 | 0 | (on disk) |
| 0x7FFFF | 1 | 0x31D04 |

```text
VA 0x00403A7C: VPN = 0x00403, offset = 0xA7C
               PTE valid, PPN = 0x2B1F5 → PA = 0x2B1F5 << 12 | 0xA7C = 0x2B1F5A7C
VA 0x10008004: VPN = 0x10008, offset = 0x004 → PA = 0x00F17004
VA 0x00400FFC: VPN = 0x00400, offset = 0xFFC → PA = 0x0A3C1FFC
VA 0x00401000: VPN = 0x00401, offset = 0x000 → PA = 0x0A3C2000
               (byte 0x00401000 follows 0x00400FFF but lives in a different physical page)
VA 0x10010020: VPN = 0x10010, V = 0 → page fault
```

**Page table size.** 2²⁰ entries. If each holds V plus an 18-bit PPN, that is 2²⁰ × 19 bits ≈ 19.9 Mbit ≈ 2.375 MiB; real PTEs are rounded up to 32 bits to hold protection and status bits, giving 4 MiB per process. That is a lot of memory for one process's translation table, which is the motivation for multilevel page tables below. (All translations above were checked in Python.)

### Translation lookaside buffers (TLBs)

With a page table in memory, every load or store would need two memory accesses: one to read the PTE and one for the data. Page-table accesses have excellent locality (a 4 KiB page covers 1024 consecutive words), so processors cache recent translations in a **translation lookaside buffer**: a small (typically 16 to 512 entries), usually fully associative cache whose tag is the VPN and whose data is the PPN. A TLB hit translates in a fraction of a cycle; on a TLB miss the page table is read and the TLB updated. A TLB miss is not a page fault: the PTE may well be valid. (Real MIPS processors handle TLB misses in software through an exception handler; many other processors walk the page table in hardware.)

#### Worked example 8.10: a TLB trace

A 4-entry fully associative TLB with LRU replacement, starting empty, using the page table of example 8.9.

```text
VA           VPN      result                        PA           TLB after (LRU first)
0x00400010   0x00400  TLB miss, PTE valid           0x0A3C1010   400
0x00400014   0x00400  hit                           0x0A3C1014   400
0x10008004   0x10008  miss                          0x00F17004   400 10008
0x00400018   0x00400  hit                           0x0A3C1018   10008 400
0x7FFFF014   0x7FFFF  miss                          0x31D04014   10008 400 7FFFF
0x00403A7C   0x00403  miss                          0x2B1F5A7C   10008 400 7FFFF 403
0x10008008   0x10008  hit                           0x00F17008   400 7FFFF 403 10008
0x00401000   0x00401  miss, evict 0x00400           0x0A3C2000   7FFFF 403 10008 401
0x00400FFC   0x00400  miss, evict 0x7FFFF           0x0A3C1FFC   403 10008 401 400
0x10010020   0x10010  miss, PTE invalid → page fault
```

3 hits, 7 misses, 1 page fault. Real programs touch far fewer distinct pages per instruction, and TLB hit rates above 99% are typical. (Trace produced by the Python model.)

### Memory protection

Each process has its own page table, so its virtual addresses can only reach the physical pages the OS mapped for it; one process cannot even name another's memory. PTEs also carry permission bits (for example read-only, or accessible only in kernel mode), checked on every translation; a violation raises an exception. Only the operating system, running in privileged (kernel) mode, may change page tables or the page table register. Sharing is possible by mapping the same physical page into two page tables.

### Replacement policies

When physical memory is full, a page fault must evict a resident page. True LRU is too expensive to track for millions of accesses, so systems approximate it with a **use bit** (also called reference bit) in each PTE: hardware sets it whenever the page is accessed, and the OS periodically clears all use bits; on a fault, it evicts a page whose use bit is 0, meaning not recently used. Because disk writes are slow, pages are written back only if their **dirty bit** is set. Evicting a clean page costs no disk write.

### Multilevel page tables

A single-level table must have an entry for every virtual page even though most of a program's address space (the gap between code, heap and stack) is unused. A **two-level page table** splits the VPN:

```text
32-bit VA, 4 KiB pages:
| page table number (10) | page table offset (10) | page offset (12) |
```

The first-level table (1024 entries) is indexed by the page table number; each valid entry points to a second-level table (1024 PTEs, one 4 KiB page). Second-level tables are allocated only for regions in use. The cost is an extra memory access on a TLB miss.

#### Worked example 8.11: two-level translation and its memory saving

Using the pages of example 8.9:

```text
VA 0x00403A7C: VPN = 0x00403 = 00 0000 0001 | 00 0000 0011
               page table number = 0x001, page table offset = 0x003, offset = 0xA7C
VA 0x10008004: VPN = 0x10008 → number = 0x040 (64), offset = 0x008
VA 0x7FFFF014: VPN = 0x7FFFF → number = 0x1FF (511), offset = 0x3FF
```

All the mapped pages in the example fall under first-level entries 0x001, 0x040 and 0x1FF, so only three second-level tables exist. With 4-byte entries: first level 4 KiB + 3 × 4 KiB = 16 KiB, against 4 MiB for the single-level table.

## 8.5 Memory-mapped I/O

Processors talk to I/O devices (keyboards, displays, timers, network interfaces) through device registers. With **memory-mapped I/O**, a range of addresses is reserved for devices, and ordinary `lw` and `sw` instructions read and write those registers. An **address decoder** watches the address bus and steers each access either to memory or to a device.

Suppose a simple serial output device has a status register at 0xFFFFFF00 (bit 0 = 1 when ready to accept a character) and a data register at 0xFFFFFF04. Hardware:

```text
IO     = (A[31:8] == 0xFFFFFF)                  device region
WE_M   = MemWrite · ~IO                         write enable for RAM
WE_TX  = MemWrite · (A == 0xFFFFFF04)           load the data register
RDsel  = 1 if A == 0xFFFFFF00 else 0            read mux: status register or RAM
```

Software (`$t1` holds the character):

```mips
wait:   lw   $t0, -256($0)      # 0xFFFFFF00: status register
        andi $t0, $t0, 1        # ready bit
        beq  $t0, $0, wait      # poll until ready
        sw   $t1, -252($0)      # 0xFFFFFF04: send the character
```

The offset field is 16 bits and sign-extended, so −256 = 0xFF00 becomes 0xFFFFFF00 and the register is reachable from `$0` in one instruction. Encoded: `lw $t0, -256($0)` = op 100011, rs 00000, rt 01000, imm 1111 1111 0000 0000 = 0x8C08FF00, and `sw $t1, -252($0)` = 0xAC09FF04 (checked with a Python encoder).

Differences from ordinary memory that an exam may probe:

- Device registers can have **side effects**: reading a receive register may consume the character, writing a register may start an operation. Reading twice is not the same as reading once.
- Device registers must **not be cached** (or the processor will keep reading a stale status bit), so the I/O region is marked uncacheable.
- In C, a pointer to a device register must be declared `volatile` so the compiler re-reads it every time, for example `volatile int *status = (int *) 0xFFFFFF00;`.
- Repeatedly reading a status register is **polling**; the alternative is for the device to raise an **interrupt** (an exception, Chapter 6), which avoids wasting cycles.

## 8.6 IA-32 memory comparison

The same ideas appear in Intel's IA-32 (x86) processors, with different historical details:

- **Caches.** Early IA-32 chips (the 80386) relied on off-chip caches. The 80486 brought a unified on-chip cache of about 8 KB; the Pentium split it into separate instruction and data caches; later generations added a second-level cache, first in the package and then on the die, and grew both levels steadily. Treat exact sizes as illustrative: they changed with every generation.
- **Virtual memory.** IA-32 combines segmentation with paging. With paging enabled and 4 KiB pages, the 32-bit linear address is translated by a two-level table exactly like example 8.11: a 10-bit page directory index, a 10-bit page table index and a 12-bit offset, with the control register CR3 holding the page directory base. Large 4 MiB pages skip the second level. Physical Address Extension (PAE) allows 36-bit physical addresses (64 GiB) using 64-bit entries and an extra level (a 2-bit, 9-bit, 9-bit, 12-bit split).
- **I/O.** Besides memory-mapped I/O, IA-32 has a separate I/O address space of 64 Ki byte-wide ports, accessed with the special `in` and `out` instructions (programmed I/O). MIPS has only memory-mapped I/O.

Compare the roles (translation, protection, caching, device access) separately from the specific table formats and instructions, which are architecture-specific.

## Common mistakes and exam traps

- **AMAT adds the miss penalty to the hit time** for misses; do not write HR·t_hit + MR·t_miss unless t_miss is defined to include the hit time. Use the formula t_cache + MR·t_MM.
- **Words versus bytes.** C and b are in words in these notes; convert before taking logarithms, and remember the 2 byte-offset bits for 32-bit words.
- **Set count is B/N, not C/N.** A 16 KiB cache with 16-byte blocks has 1024 blocks; 4-way gives 256 sets, not 1024.
- **Fully associative has no set bits**; direct mapped has no choice of victim.
- **More associativity is not automatic improvement.** If more blocks than ways map to one set (as in the 0x20/0x60/0xA0 trace), LRU still misses every time.
- **Spatial locality appears only with b > 1.** With one-word blocks a sequential scan misses on every access.
- **Write-back counts whole blocks** when a dirty block is evicted; write-through counts single words per store.
- **Dirty means modified since it was loaded**, not "invalid".
- **Miss classification order:** compulsory (first reference ever) first; then capacity (would miss even in a fully associative cache of the same size); everything else is conflict.
- **A TLB miss is not a page fault.** The page may be resident; only an invalid PTE is a fault.
- **The page offset is not translated.** Only VPN → PPN changes; offsets keep the same bit width and value.
- **Page table size** uses the number of virtual pages (2^VPN bits), not physical pages.
- **Device registers are not RAM:** they need uncached, `volatile` accesses and may change on their own.
- **Sign extension of the 16-bit offset** is what lets `lw $t0, -256($0)` reach 0xFFFFFF00; writing 0xFF00 as a positive offset with `$0` would need a different instruction sequence.

## 8.7 Review

### Cheat sheet

```text
Locality:   temporal (reuse soon) → keep recent data; spatial (neighbours) → fetch blocks
MR = misses/accesses, HR = 1 − MR
AMAT = t_cache + MR_cache·(t_MM + MR_MM·t_VM)
Two levels: AMAT = t_L1 + MR_L1·(t_L2 + MR_L2,local·t_MM); global MR_L2 = MR_L1·MR_L2,local
Parameters: B = C/b, S = B/N; direct mapped N=1 (S=B); fully associative N=B (S=1)
Address:    | tag | set: log₂S | block offset: log₂b | byte offset: 2 |
Hit:        V = 1 and stored tag = address tag in some way of the set
Replacement: LRU (2-way: one U bit per set), pseudo-LRU, FIFO, random
Writes:     write-through (memory every store) vs write-back (dirty bit, write on evict)
            write allocate (fetch on write miss) vs no-write-allocate (write around)
Misses:     compulsory → bigger blocks/prefetch; capacity → bigger cache;
            conflict → more associativity
VM:         VA = {VPN, offset}, PA = {PPN, offset}; PT indexed by VPN; V=0 → page fault
            PT size = 2^(VPN bits) × PTE size; TLB = small fully associative cache of PTEs
            two-level: {PT number, PT offset, page offset}
MMIO:       address decoder → device write enables + read-data mux; lw/sw; uncached, volatile
```

### Original check question

In a four-set direct-mapped cache with 16-byte blocks, 0 and 64 are different tags in the same set. Alternating between them causes conflict misses even before the cache is full.

(Checked in the simulator: the trace 0, 64, 0, 64 gives four misses, while 0, 4, 0, 64, 0 gives three, because 0 and 4 share a block.)

## Worked examples

Use the [paired experiments](../examples/README.md#cache) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

## Practice problems

**1. AMAT.** A cache has a 2-cycle hit time and an 8% miss rate; main memory takes 60 cycles. (a) Find the AMAT. (b) What miss rate would give an AMAT of 4 cycles?

**Solution.** (a) AMAT = 2 + 0.08 × 60 = 2 + 4.8 = 6.8 cycles. (b) 4 = 2 + MR × 60 ⇒ MR = 2/60 = 3.33%.

**2. Address fields.** A 64 KiB, 8-way set associative cache has 32-byte blocks and 32-bit addresses. (a) Find b, B, S and the width of each address field. (b) How many bits of tag, valid and dirty storage does a write-back version need? (c) Split the address 0xDEADBEEC.

**Solution.** (a) C = 65536/4 = 16384 words; b = 32/4 = 8 words; B = 16384/8 = 2048 blocks; S = 2048/8 = 256 sets. Byte offset 2 bits, block offset log₂8 = 3 bits, set log₂256 = 8 bits, tag 32 − 2 − 3 − 8 = 19 bits. (b) Per block: 19 + 1 + 1 = 21 bits; total 2048 × 21 = 43,008 bits. (c) Byte offset = bits 1:0 = 0; block offset = bits 4:2 = 3; set = bits 12:5 = 0xF7 (247); tag = bits 31:13 = 0x6F56D.

**3. Trace three organizations.** A cache has C = 8 words and b = 2 words. Trace the word reads 0x00, 0x04, 0x10, 0x20, 0x24, 0x00, 0x30, 0x14, 0x20, 0x00 for (a) direct mapped, (b) 2-way set associative with LRU, (c) fully associative with LRU. Give the miss rate of each.

**Solution.** Block number = address / 8: 0x00, 0x04 → block 0; 0x10, 0x14 → block 2; 0x20, 0x24 → block 4; 0x30 → block 6.

(a) Direct mapped, S = 4 (set = bits 4:3, tag = bits 31:5): blocks 0 and 4 map to set 0; blocks 2 and 6 map to set 2.

```text
0x00 M (set0←blk0)  0x04 H  0x10 M (set2←blk2)  0x20 M (set0←blk4)  0x24 H
0x00 M (set0←blk0)  0x30 M (set2←blk6)  0x14 M (set2←blk2)  0x20 M  0x00 M
```

8 misses, MR = 80%.

(b) 2-way, S = 2 (set = bit 3): blocks 0, 2, 4 and 6 are all even, so all map to set 0, which holds two of them.

```text
0x00 M {0}  0x04 H  0x10 M {0,2}  0x20 M evict 0 {2,4}  0x24 H
0x00 M evict 2 {4,0}  0x30 M evict 4 {0,6}  0x14 M evict 0 {6,2}
0x20 M evict 6 {2,4}  0x00 M evict 2 {4,0}
```

Still 8 misses, MR = 80%: four blocks compete for one two-way set.

(c) Fully associative (4 blocks): only the four first references miss (blocks 0, 2, 4, 6); everything else fits. 4 misses, MR = 40%. (All three traces were run in the Python simulator.)

**4. Classify the misses.** Classify every miss of 3(a). Then give one extra trace for the same direct-mapped cache that produces a capacity miss.

**Solution.** In 3(a) the compulsory misses are the first references to blocks 0, 2, 4 and 6 (0x00, 0x10, 0x20, 0x30). The other four misses (the second 0x00, 0x14, the second 0x20, the last 0x00) all hit in the fully associative cache of 3(c), so they are conflict misses: 4 compulsory + 4 conflict. For a capacity miss, read 0x00, 0x08, 0x10, 0x18, 0x20, 0x00: five distinct blocks (0 to 4) pass through a 4-block cache. The first five misses are compulsory; the final 0x00 misses even in a fully associative LRU cache (block 0 was the least recently used when block 4 arrived), so it is a capacity miss. (Classified with the simulator running both caches side by side.)

**5. Write policies.** A loop executes `lw $t0, 0x80($0)`, `addi $t0, $t0, 1`, `sw $t0, 0x80($0)` ten times. The data cache has 4-word blocks and nothing else touches that block. How many words are written to main memory under write-through and under write-back, and when?

**Solution.** Write-through: every `sw` writes memory, 10 single-word writes during the loop. Write-back with write allocate: the first `lw` misses and fetches the block; all later accesses hit; the stores only set the dirty bit. Memory receives one 4-word block write, and only when the block is eventually evicted. Both versions read the block from memory once (4 words).

**6. Two-level hierarchy.** L1 hits in 1 cycle with a 4% miss rate. L2 takes 12 cycles with a 25% local miss rate. Main memory takes 120 cycles. Find the AMAT with and without the L2, and the global L2 miss rate.

**Solution.** With L2: AMAT = 1 + 0.04 × (12 + 0.25 × 120) = 1 + 0.04 × 42 = 2.68 cycles. Without L2: 1 + 0.04 × 120 = 5.8 cycles. Global L2 miss rate = 0.04 × 0.25 = 1%.

**7. Page table translation.** A system has 32-bit virtual addresses, 16 KiB pages and 28-bit physical addresses. (a) How many bits are in the page offset, VPN and PPN? (b) How large is a single-level page table if each entry stores only a valid bit and the PPN? (c) PT[6] is valid with PPN 0x3A1. Translate VA 0x0001ABCD. (d) PT[0x3FF] is invalid. What happens on an access to VA 0x00FFC010?

**Solution.** (a) Offset = log₂16384 = 14 bits; VPN = 32 − 14 = 18 bits; PPN = 28 − 14 = 14 bits. (b) 2¹⁸ entries × (1 + 14) bits = 3,932,160 bits = 480 KiB. (c) 0x0001ABCD = 109,517; VPN = 109,517 >> 14 = 6; offset = 0x1ABCD AND 0x3FFF = 0x2BCD. PA = 0x3A1 << 14 | 0x2BCD = 0xE86BCD (a 28-bit address, 0x0E86BCD). (d) VPN = 0x00FFC010 >> 14 = 0x3FF (1023), offset 0x0010. The PTE is invalid, so the access causes a page fault: the OS fetches the page from disk into a free (or evicted) physical page, updates PT[0x3FF] and restarts the instruction. (Checked in Python.)

**8. TLB effectiveness.** A TLB lookup takes 1 cycle and hits 98% of the time. On a TLB miss, the hardware reads a two-level page table (two memory accesses of 100 cycles each) and then completes the lookup. (a) What is the average translation time? (b) A TLB has 64 entries and pages are 4 KiB. How much memory can it map at once (the TLB reach)?

**Solution.** (a) 0.98 × 1 + 0.02 × (1 + 2 × 100) = 0.98 + 4.02 = 5.0 cycles per translation. Even a 2% miss rate quintuples the translation cost, which is why TLB hit rates must be very high. (b) 64 × 4 KiB = 256 KiB; accesses spread over more than 256 KiB will start to miss in the TLB.

**9. Memory-mapped I/O.** A board has an LED register (write-only) at 0xFFFFFF10 and a switch register (read-only) at 0xFFFFFF14. (a) Write the decoder equations for the RAM write enable, the LED write enable and the read-data mux select. (b) Write MIPS code that waits until switch bit 0 is 1, then lights the LED pattern 0101.

**Solution.** (a) IO = (A[31:8] == 0xFFFFFF). WE_M = MemWrite · ~IO. WE_LED = MemWrite · (A == 0xFFFFFF10). RDsel = (A == 0xFFFFFF14), choosing the switch register instead of RAM read data. Writes to the switch address and reads of the LED address are simply ignored by this decoder.

(b)

```mips
wait:   lw   $t0, -236($0)      # 0xFFFFFF14: switches
        andi $t0, $t0, 1        # keep bit 0
        beq  $t0, $0, wait      # poll until it is 1
        addi $t1, $0, 5         # pattern 0101
        sw   $t1, -240($0)      # 0xFFFFFF10: LEDs
```

−236 sign-extends to 0xFFFFFF14 and −240 to 0xFFFFFF10. The first instruction encodes as 0x8C08FF14 and the store as 0xAC09FF10.

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
