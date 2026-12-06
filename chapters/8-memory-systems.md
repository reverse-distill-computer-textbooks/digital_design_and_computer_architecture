# 8. Memory Systems

*2007 first edition · MIPS track · Independent notes*

## 8.1 Hierarchy and locality

Hardware combines small fast storage and large slower storage because programs often reuse values or nearby addresses. Poor locality can erase much of the expected benefit.

## 8.2 Performance arithmetic

Average memory access time = hit time + miss rate × extra miss penalty in a simple blocking model. If hit is 1 ns and 5% miss with 40 ns extra, average is 3 ns, excluding queued overlap.

## 8.3 Caches

Offset addresses a byte inside a block, index selects a set, and tag distinguishes blocks mapping there. Capacity, compulsory and conflict misses have different remedies. Write policies choose whether updates propagate immediately and whether write misses allocate.

## 8.4 Virtual memory

Page tables translate virtual pages to frames and enforce permissions. TLBs cache translations. A TLB miss may find a valid resident page; it is not automatically a storage-backed page fault.

## 8.5 Memory-mapped I/O

A device register may have read or write side effects unlike ordinary RAM. Use the platform's defined ordering and mapping APIs for real software. The examples only model memory; they do not touch live I/O.

## 8.6 IA-32 memory comparison

Address translation and protection are architecture-specific. Compare layer roles and rights separately from historical page-table formats and device I/O instruction choices.

## 8.7 Review

In a four-set direct-mapped cache with 16-byte blocks, 0 and 64 are different tags in the same set. Alternating between them causes conflict misses even before the cache is full.

## Worked examples

Use the [paired experiments](../examples/README.md#cache) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
