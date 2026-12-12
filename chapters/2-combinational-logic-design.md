# 2. Combinational Logic Design

*2007 first edition · MIPS track · Independent notes*

## Learning goals

After this chapter you should be able to:

- State the rules that make a circuit combinational, and tell combinational from sequential behaviour.
- Write canonical sum-of-products (SOP) and product-of-sums (POS) equations from a truth table, using minterm and maxterm notation.
- State the Boolean axioms and theorems, prove any of them by perfect induction, prove De Morgan's theorem algebraically, and simplify equations step by step.
- Turn equations into gate schematics, factor them into multilevel logic, and use bubble pushing to read and convert NAND/NOR circuits.
- Explain X (contention or unknown) and Z (floating), and use tristate buffers correctly.
- Minimise functions of up to four variables with Karnaugh maps, including don't-cares, in both SOP and POS form, and identify prime and essential prime implicants.
- Build any function from multiplexers or decoders.
- Compute propagation and contamination delays along critical and short paths, explain why glitches happen, and remove a glitch with a consensus term.

Notation (as in chapter 1): A' is NOT A, AB is AND, A + B is OR, ⊕ is XOR. Precedence: NOT binds tightest, then AND, then OR, so AB + C' means (A·B) + (C'). In truth tables and maps, inputs are listed MSB first: for inputs A, B, C, row number = 4A + 2B + C.

## 2.1 Combinational contracts

A **combinational** circuit's outputs depend only on the *current* values of its inputs: it has no memory. A **sequential** circuit's outputs depend on the current inputs *and* on past inputs, which it stores as *state* (chapter 3). Every circuit is described by its inputs, its outputs, a *functional specification* (what the outputs should be) and a *timing specification* (how quickly they respond).

**Rules of combinational composition.** A circuit built from interconnected elements is guaranteed to be combinational if:

1. Every element is itself combinational.
2. Every node is either a primary input to the circuit or connects to *exactly one* output terminal of an element (no node is driven by two outputs, and none is left undriven).
3. The circuit contains no cyclic paths: every path through the circuit visits each node at most once.

The rules are sufficient but not necessary. Some cleverly designed loops do behave combinationally, but the rules make analysis safe and simple. The classic violation is two cross-coupled inverters (a loop). That circuit has two stable states and so remembers a bit: it is the heart of the latches in chapter 3. A *bus* is a bundle of related wires, drawn as one thick line with a slash and a number giving its width.

## 2.2 Boolean equations

### Terminology

| Term | Meaning | Example (variables A, B, C) |
|---|---|---|
| Complement | the inverse of a variable | A' |
| Literal | a variable in true or complementary form | A, A', C |
| Product (implicant) | AND of one or more literals | AB', ABC |
| Minterm | a product containing *every* input exactly once | AB'C |
| Sum | OR of one or more literals | A + C' |
| Maxterm | a sum containing *every* input exactly once | A' + B + C' |

**Minterm mᵢ** is TRUE in exactly one row i of the truth table. Write each variable in true form if it is 1 in that row, and complemented if it is 0. For three variables, m₅ (row 101) = AB'C.

**Maxterm Mᵢ** is FALSE in exactly one row i. Write each variable complemented if it is 1 in that row, and true if it is 0. So M₅ = A' + B + C'. By De Morgan, Mᵢ = (mᵢ)'.

### Canonical forms

- **Sum of products (SOP):** OR together the minterms of every row where F = 1. Written F = Σm(…). It is natural when F has few 1s.
- **Product of sums (POS):** AND together the maxterms of every row where F = 0. Written F = ΠM(…). It is natural when F has few 0s. Each maxterm "kills" one row by being 0 there and 1 everywhere else.
- **Relationship:** F' = Σm(rows where F = 0). Applying De Morgan to that SOP of F' gives exactly the POS of F. The two forms describe the same function. Pick whichever is smaller or better suits the gate library.

### Worked example 1: truth table → SOP and POS

F(A, B, C) is 1 in rows 1, 3, 4, 5 and 7.

| Row | A B C | F | minterm | maxterm (only for F = 0) |
|---|---|---|---|---|
| 0 | 0 0 0 | 0 | | A + B + C |
| 1 | 0 0 1 | 1 | A'B'C | |
| 2 | 0 1 0 | 0 | | A + B' + C |
| 3 | 0 1 1 | 1 | A'BC | |
| 4 | 1 0 0 | 1 | AB'C' | |
| 5 | 1 0 1 | 1 | AB'C | |
| 6 | 1 1 0 | 0 | | A' + B' + C |
| 7 | 1 1 1 | 1 | ABC | |

```text
Canonical SOP:  F = A'B'C + A'BC + AB'C' + AB'C + ABC        = Σm(1,3,4,5,7)
Canonical POS:  F = (A + B + C)(A + B' + C)(A' + B' + C)      = ΠM(0,2,6)

Simplify the SOP (theorems from 2.3). Use AB'C twice (idempotency: X = X + X):
  F = (A'B'C + A'BC) + (AB'C + ABC) + (AB'C' + AB'C)
    =      A'C       +      AC      +      AB'          combining: XY + XY' = X
    = C(A' + A) + AB' = C + AB'                         combining again

Simplify the POS. Use maxterm (A + B' + C) twice (idempotency: X = X·X):
  (A + B + C)(A + B' + C)   = A + C                     combining (dual): (X + B)(X + B') = X
  (A + B' + C)(A' + B' + C) = B' + C                    combining (dual)
  F = (A + C)(B' + C)

Check: (A + C)(B' + C) = AB' + AC + B'C + C = AB' + C   (covering: AC + B'C + C = C) ✓
```

Check one row of each kind. Row 6 (1, 1, 0): C + AB' = 0 + 0 = 0 ✓. Row 4 (1, 0, 0): 0 + 1 = 1 ✓. (All 8 rows were checked by program.)

## 2.3 Algebra

### Axioms

Boolean algebra works over the set {0, 1}. Its axioms simply define the operators:

```text
Binary field:  B = 0 if B ≠ 1            (dual: B = 1 if B ≠ 0)
NOT:           0' = 1                    (dual: 1' = 0)
AND/OR:        0·0 = 0                   (dual: 1 + 1 = 1)
               1·1 = 1                   (dual: 0 + 0 = 0)
               0·1 = 1·0 = 0             (dual: 1 + 0 = 0 + 1 = 1)
```

**Duality principle:** if a statement is true, the statement obtained by swapping AND ↔ OR and 0 ↔ 1 is also true. Every theorem below therefore comes in a pair. Note that variables are *not* complemented when forming the dual.

### Theorems

| Name | Statement | Dual |
|---|---|---|
| Identity | B·1 = B | B + 0 = B |
| Null element | B·0 = 0 | B + 1 = 1 |
| Idempotency | B·B = B | B + B = B |
| Involution | (B')' = B | — |
| Complements | B·B' = 0 | B + B' = 1 |
| Commutativity | B·C = C·B | B + C = C + B |
| Associativity | (B·C)·D = B·(C·D) | (B + C) + D = B + (C + D) |
| Distributivity | B·(C + D) = BC + BD | **B + CD = (B + C)(B + D)** |
| Covering (absorption) | B·(B + C) = B | B + BC = B |
| Combining | BC + BC' = B | (B + C)(B + C') = B |
| Consensus | BC + B'D + CD = BC + B'D | (B + C)(B' + D)(C + D) = (B + C)(B' + D) |
| De Morgan | (B₀·B₁·B₂ ⋯)' = B₀' + B₁' + B₂' + ⋯ | (B₀ + B₁ + B₂ + ⋯)' = B₀'·B₁'·B₂' ⋯ |
| Useful extra | B + B'C = B + C | B(B' + C) = BC |

The second distributive law (OR distributes over AND) has no counterpart in ordinary arithmetic. That is exactly why it is easy to forget and easy to examine.

### Proof by perfect induction

There are only finitely many inputs, so any identity can be proved by checking *every* row of the truth table. This is called **perfect induction**. Here it is for the second distributive law:

| B C D | CD | B + CD | B + C | B + D | (B + C)(B + D) |
|---|---|---|---|---|---|
| 0 0 0 | 0 | 0 | 0 | 0 | 0 |
| 0 0 1 | 0 | 0 | 0 | 1 | 0 |
| 0 1 0 | 0 | 0 | 1 | 0 | 0 |
| 0 1 1 | 1 | 1 | 1 | 1 | 1 |
| 1 0 0 | 0 | 1 | 1 | 1 | 1 |
| 1 0 1 | 0 | 1 | 1 | 1 | 1 |
| 1 1 0 | 0 | 1 | 1 | 1 | 1 |
| 1 1 1 | 1 | 1 | 1 | 1 | 1 |

The two marked columns agree in all 8 rows, which completes the proof. (Every theorem in the table above was checked this way by a short program.)

### Worked example 2: De Morgan's theorem, proved two ways

**Claim:** (AB)' = A' + B'.

**(a) Perfect induction.**

| A B | AB | (AB)' | A' | B' | A' + B' |
|---|---|---|---|---|---|
| 0 0 | 0 | 1 | 1 | 1 | 1 |
| 0 1 | 0 | 1 | 1 | 0 | 1 |
| 1 0 | 0 | 1 | 0 | 1 | 1 |
| 1 1 | 1 | 0 | 0 | 0 | 0 |

The (AB)' and A' + B' columns are identical, so the theorem holds. ∎

**(b) Algebraic proof from the axioms.** First a lemma: *a complement is unique*. If X + Y = 1 and X·Y = 0, then Y = X'. The proof uses only identity, complements, distributivity and commutativity:

```text
Y = Y·1 = Y(X + X') = YX + YX'          identity, complements, distributivity
  = 0 + YX' = XX' + YX'                  given XY = 0; complements (XX' = 0)
  = X'(X + Y) = X'·1 = X'                distributivity, given X + Y = 1, identity  ∎
```

Now take X = AB and Y = A' + B', and check both conditions.

```text
X + Y = AB + A' + B'
      = (A + A')(B + A') + B'            second distributive law on AB + A'
      = 1·(A' + B) + B' = A' + (B + B') = A' + 1 = 1        ✓
X · Y = AB(A' + B') = ABA' + ABB' = 0·B + A·0 = 0           ✓
```

By the lemma, A' + B' is the complement of AB, which is (AB)' = A' + B'. The OR form (A + B)' = A'B' follows by duality. With n variables, apply the two-variable result repeatedly, for example (ABC)' = (AB)' + C' = A' + B' + C'.

In words, De Morgan says that **a NAND is an OR with inverted inputs, and a NOR is an AND with inverted inputs**. The bubble moves from the output to the inputs and the gate shape flips. This one idea underlies bubble pushing (section 2.5) and CMOS pull-up networks (chapter 1).

### Worked example 3: simplifying with the theorems

(a) Simplify Y = A'BC + AB'C + ABC' + ABC (the 3-input majority function).

```text
Y = A'BC + AB'C + ABC' + ABC
  = A'BC + ABC + AB'C + ABC + ABC' + ABC  idempotency: ABC = ABC + ABC + ABC
  = BC(A' + A) + AC(B' + B) + AB(C' + C)  distributivity
  = BC + AC + AB                          complements, identity
```

The trick of duplicating a term with idempotency lets one minterm join several combinations.

(b) Prove the consensus theorem algebraically: BC + B'D + CD = BC + B'D.

```text
BC + B'D + CD = BC + B'D + CD(B + B')     complements, identity
              = BC + BCD + B'D + B'CD      distributivity
              = BC(1 + D) + B'D(1 + C)     distributivity
              = BC + B'D                   null element, identity  ∎
```

The term CD is redundant because whenever C = D = 1, either B = 1 (so BC = 1) or B = 0 (so B'D = 1). Remember this redundancy: section 2.9 deliberately *adds* such a term back to remove a glitch.

### What "simplest" means

An implicant is **prime** if it cannot be combined with another implicant into a product with fewer literals. Equivalently, no literal can be removed without the product covering a 0. A **minimal SOP** uses the fewest implicants and, among those choices, the fewest literals. Every implicant in a minimal SOP is prime. Algebra can find minimal forms but gives no signal that you are done. Karnaugh maps (section 2.7) make the search systematic.

## 2.4 Equations to gates

A **schematic** shows gates and wires. The conventions are: inputs on the left (or top) and outputs on the right (or bottom); gates flow left to right; wires are straight with right-angle bends; a wire meeting another in a T is connected; wires crossing with a dot are connected; and wires crossing *without* a dot are *not* connected.

A minimised SOP maps directly onto **two-level logic**: a column of inverters for the complemented literals, a column of AND gates (one per product) and one OR gate. This regular structure is the basis of programmable logic arrays (PLAs, chapter 5). The minimised F = C + AB' from worked example 1 needs one inverter, one AND2 and one OR2. The canonical SOP would need five 3-input ANDs and a 5-input OR, so minimisation pays.

**Truth tables with don't-cares on the inputs.** A table can be shortened by writing X for an input that does not affect the output. Consider a 4-input *priority circuit*. Inputs A₃ … A₀ are requests, and the outputs Y₃ … Y₀ grant the highest-numbered active request:

| A₃ A₂ A₁ A₀ | Y₃ Y₂ Y₁ Y₀ |
|---|---|
| 1 X X X | 1 0 0 0 |
| 0 1 X X | 0 1 0 0 |
| 0 0 1 X | 0 0 1 0 |
| 0 0 0 1 | 0 0 0 1 |
| 0 0 0 0 | 0 0 0 0 |

Reading each output directly gives Y₃ = A₃, Y₂ = A₃'A₂, Y₁ = A₃'A₂'A₁ and Y₀ = A₃'A₂'A₁'A₀. The 5-row table replaces 16 rows. (An input X means "either value". An output X, used in 2.7, means "we don't care what the output is". Keep the two apart.)

An equivalent circuit with fewer gates is not automatically better. Factoring shares logic, but it can make the slowest path longer or overload a heavily used signal (high fanout). Always check timing (section 2.9) after restructuring.

## 2.5 Multilevel networks

Two-level SOP is not always the cheapest form. **Multilevel** logic uses more levels of gates to save hardware.

- **Factoring:** AC + AD + BC + BD (four AND2 and an OR4) = (A + B)(C + D) (two OR2 and an AND2).
- **XOR chains:** an N-input XOR (parity) is 1 for exactly half the rows. Its minimal SOP therefore has 2ᴺ⁻¹ minterms of N literals each, and no two of them can combine. For N = 8 that is 128 eight-input ANDs. A tree of N − 1 = 7 XOR2 gates does the same job.
- CMOS favours inverting gates (a NAND2 is 4 transistors, while an AND2 is 6). So designers convert AND/OR logic into NAND/NOR logic, using bubble pushing to keep the function unchanged.

### Bubble pushing

Two facts drive everything:

1. **De Morgan:** pushing bubbles through a gate in either direction flips its shape. NAND ≡ OR with bubbled inputs, and NOR ≡ AND with bubbled inputs. An AND with a bubbled output and inputs becomes an OR, and so on.
2. **Two bubbles on the same wire cancel.**

To **read** a circuit, start at the output and work backward:

- If the output has a bubble, push it back onto the gate's inputs (flipping the gate) so the equation is written for Y rather than Y'.
- At each gate, aim to have bubbles meet bubbles. If a gate has bubbled inputs, redraw the gates driving it with bubbled outputs so they cancel. If a gate has plain inputs, redraw its drivers with plain outputs.
- Any bubble left alone on a wire is a genuine inversion of that literal.

### Worked example 4: bubble pushing

(a) **Read** the circuit n₁ = NAND(A, B), n₂ = NOR(C, D'), Y = NAND(n₁, n₂).

```text
Step 1: Y = NAND(n1, n2) = OR with bubbled inputs:  Y = n1' + n2'
Step 2: n1 is a NAND, so its output bubble meets the bubble on Y's input → cancel:
        n1' = AB
Step 3: n2 is a NOR (bubbled output) feeding a bubbled input → cancel:
        n2' = C + D'
Result: Y = AB + C + D'
```

The program check over all 16 rows agrees. Without bubble pushing you would get ((AB)'·(C + D')')', which is correct but unreadable.

(b) **Convert** Y = AB + CD to NAND gates only. Draw the AND–OR form, then add a bubble at each AND output and a matching bubble at each OR input. The pairs cancel, so the function is unchanged. An OR with bubbled inputs is a NAND, so

```text
Y = NAND( NAND(A,B), NAND(C,D) )        three NAND2 = 12 transistors
    vs AND2+AND2+OR2 = 6+6+6 = 18 transistors
```

By duality, any POS (OR–AND) circuit becomes NOR–NOR. For example, (A + B)(C' + D) = NOR(NOR(A, B), NOR(C', D)).

## 2.6 Unknown and high-impedance values

Real nodes have voltages. Two extra symbols describe nodes that are not a clean 0 or 1.

**X: illegal or unknown.** In a circuit, X means *contention*: two outputs drive the same node to opposite values. The node settles somewhere in between, possibly in the forbidden zone, and a large current flows from VDD to GND that wastes power and can damage the chip. Contention breaks combinational rule 2. Simulators also print X for uninitialised state and for values they cannot determine, which usually signals a bug. Context tells you whether an X in a *truth table* means "don't care" instead.

**Z: high impedance (floating).** A node that no output drives floats at an undefined, drifting voltage. Floating is not a valid value. Reading a floating node into a CMOS gate is dangerous: an input stuck in mid-range can switch on both the pull-up and pull-down networks partly, causing static current and an unpredictable output. Real boards use pull-up or pull-down resistors to keep otherwise undriven lines defined.

**Tristate buffer.** A tristate buffer has data input A, enable E and output Y.

| E | A | Y |
|---|---|---|
| 0 | 0 | Z |
| 0 | 1 | Z |
| 1 | 0 | 0 |
| 1 | 1 | 1 |

There is also an active-low version, drawn with a bubble on E, that drives when E = 0. Several tristate outputs can share one wire (a *tristate bus*) provided that **exactly one** is enabled at a time. If two are enabled with different data, the result is X (contention). If none is enabled, the result is Z. Modern on-chip designs prefer multiplexers, but tristate busses survive in off-chip shared busses and memory data pins.

**Simulator semantics** (Verilog/SystemVerilog four-value logic: 0, 1, x, z) are useful to know for chapter 4. A controlling value wins: 0 AND x = 0 and 1 OR x = 1. Otherwise the unknown spreads: 1 AND x = x, 0 OR x = x and NOT x = x. A z arriving at a gate input is treated as x. A design whose reset leaves registers at x, or a mux whose select is x, will propagate x through the simulation. Use default assignments and reset tests to flush out such real bugs.

## 2.7 Karnaugh maps

A Karnaugh map (K-map) redraws a truth table as a grid. Rows and columns are labelled in **Gray code** (00, 01, 11, 10), so any two neighbouring cells differ in exactly one variable. The map **wraps around**: the left edge is adjacent to the right edge and the top to the bottom. Two neighbouring 1s therefore always combine, by the combining theorem XY + XY' = X, into one product with one variable removed. The map is a picture of that theorem.

### Procedure (SOP)

1. Draw the map. For three variables use 2 × 4 (A down, BC across). For four use 4 × 4 (AB down, CD across). Cell (row r, column c) holds minterm 4r + c (in binary, the row bits followed by the column bits).
2. Fill in 1s, 0s and Xs (don't-cares) from the truth table.
3. Circle the 1s using rectangles whose sides are powers of two (1, 2, 4 or 8 cells), wrapping across edges where helpful. Make each circle **as large as possible**: it is then a prime implicant. Circles may overlap. Use **as few circles as possible**. A don't-care may be inside a circle if that makes the circle bigger, but no circle is needed just to cover an X.
4. Read each circle as a product of the variables that stay **constant** across it. Write a variable plainly if it is constant at 1 and complemented if it is constant at 0. A circle of 2ᵏ cells drops k variables.
5. First take every **essential prime implicant** (a prime that is the only one covering some 1). Then cover any remaining 1s with the fewest additional primes. When several choices tie, every tied choice is a correct minimal answer.

**POS from a K-map:** circle the **0s** instead. That gives a minimal SOP for F'. Apply De Morgan to get a minimal POS for F. Equivalently, read each circle of 0s as a *sum*, with a variable complemented when it is constant at 1.

The method is practical up to four variables (five or six with stacked maps). Beyond that, computer algorithms do the job (Quine–McCluskey and the heuristic tool Espresso, for example).

### Worked example 5: four-variable map with wrap-around

Minimise F(A, B, C, D) = Σm(0, 1, 2, 5, 8, 9, 10, 13) in SOP and POS form.

| AB \ CD | 00 | 01 | 11 | 10 |
|---|---|---|---|---|
| **00** | 1 | 1 | 0 | 1 |
| **01** | 0 | 1 | 0 | 0 |
| **11** | 0 | 1 | 0 | 0 |
| **10** | 1 | 1 | 0 | 1 |

```text
Prime implicants:
  Column CD=01, all four rows (m1, m5, m13, m9): A and B vary, C=0, D=1   → C'D
  The four corners (m0, m2, m8, m10): rows 00/10 (B=0), cols 00/10 (D=0)   → B'D'
  Rows 00/10 × cols 00/01 (m0, m1, m8, m9): B=0, C=0                       → B'C'
Essential: C'D (only prime covering m5, m13) and B'D' (only prime covering m2, m10).
Together they cover all eight 1s, so B'C' is not needed.
Minimal SOP:  F = B'D' + C'D          (2 terms, 4 literals)

POS: the 0s are m3, m4, m6, m7, m11, m12, m14, m15.
  Rows 01/11 × cols 00/10 (m4, m6, m12, m14): B=1, D=0   → BD'
  Column CD=11 (m3, m7, m15, m11): C=1, D=1               → CD
  F' = BD' + CD   ⇒   F = (B' + D)(C' + D')
```

**Check.** Take m9 = 1001, so B = 0, C = 0, D = 1. B'D' = 1·0 = 0 and C'D = 1·1 = 1, so F = 1 ✓. Take m7 = 0111, so B = 1, C = 1, D = 1. The SOP gives 0 + 0 = 0 ✓, and the POS gives (0 + 1)(0 + 0) = 0 ✓. (A brute-force search over all prime-implicant covers by program confirms that this answer is minimal.)

### Worked example 6: don't-cares (BCD prime detector)

A 4-bit input ABCD carries a single decimal digit in BCD (binary-coded decimal), so the codes 10–15 never occur. Output P = 1 when the digit is prime (2, 3, 5, 7). The unused codes are don't-cares.

| AB \ CD | 00 | 01 | 11 | 10 |
|---|---|---|---|---|
| **00** | 0 | 0 | 1 | 1 |
| **01** | 0 | 1 | 1 | 0 |
| **11** | X | X | X | X |
| **10** | 0 | 0 | X | X |

```text
Without don't-cares (treat X as 0):
  m2,m3   → A'B'C        m5,m7 → A'BD          P = A'B'C + A'BD   (6 literals)

With don't-cares:
  m2, m3, m10, m11 (rows 00/10, cols 11/10): B=0, C=1          → B'C
  m5, m7, m13, m15 (rows 01/11, cols 01/11): B=1, D=1          → BD
  P = B'C + BD                                                  (4 literals)

POS with don't-cares: 0s are m0, m1, m4, m6, m8, m9.
  m0, m1, m8, m9 (rows 00/10, cols 00/01): B=0, C=0             → B'C'
  m4, m6 + X12, X14 (rows 01/11, cols 00/10): B=1, D=0          → BD'
  P' = B'C' + BD'   ⇒   P = (B + C)(B' + D)
```

**Check** on every valid code. 2 = 0010: B'C = 1 ✓. 3 = 0011: B'C = 1 ✓. 5 = 0101: BD = 1 ✓. 7 = 0111: BD = 1 ✓. 0, 1, 4, 6, 8, 9: B'C = 0 and BD = 0 in each case ✓. The SOP and POS agree because (B + C)(B' + D) = BD + B'C + CD = BD + B'C (consensus). For inputs 10–15 the circuit outputs whatever the chosen circles give. That is acceptable only because the specification promises those inputs never occur.

## 2.8 Muxes and decoders

### Multiplexers

A **2:1 multiplexer** (mux) chooses one of two data inputs with a select line:

```text
Y = S'·D0 + S·D1          (S = 0 → Y = D0;  S = 1 → Y = D1)
```

It can be built as two-level logic (SOP), as two tristate buffers enabled by S' and S, or as two transmission gates (chapter 1) plus an inverter for S'. A **4:1 mux** has two select bits:

```text
Y = S1'S0'·D0 + S1'S0·D1 + S1S0'·D2 + S1S0·D3
```

It can be built as a tree of three 2:1 muxes (S0 at the first level and S1 at the second), as AND–OR logic, or as four tristates enabled by a 2:4 decoder. An N:1 mux needs ⌈log₂ N⌉ select bits. Wider data (for example a 32-bit 2:1 mux in a MIPS datapath) just means 32 one-bit muxes sharing the select.

**Mux logic (a mux as a lookup table).**

- A 2ᴺ:1 mux implements *any* function of N variables. Connect the variables to the selects and tie each data input Dᵢ to the constant F(row i).
- A 2ᴺ⁻¹:1 mux is enough. Use N − 1 variables as selects. For each select combination, the function of the remaining variable is one of 0, 1, that variable, or its complement, so wire that to the data input.

### Decoders

An **N:2ᴺ decoder** has N inputs and 2ᴺ outputs, and exactly one output is 1 (the outputs are *one-hot*). Output Yᵢ is minterm mᵢ of the inputs. For a 2:4 decoder: Y₀ = A₁'A₀', Y₁ = A₁'A₀, Y₂ = A₁A₀', Y₃ = A₁A₀. Decoders often have an enable input that forces all outputs to 0. They select memory rows from an address (chapter 5) and drive tristate bus enables.

**Decoder logic:** because each output is a minterm, any function is an OR of decoder outputs: F = OR(Yᵢ for every i with F(i) = 1). If F has many 1s, use a NOR of the outputs where F = 0 instead, since F' = OR of those outputs.

### Worked example 7: one function, three implementations

Implement F(A, B, C) = Σm(1, 3, 4, 5, 7) = C + AB' (worked example 1) with (a) an 8:1 mux, (b) a 4:1 mux and (c) a 3:8 decoder.

```text
(a) 8:1 mux, selects A,B,C:  D0..D7 = F(row) = 0,1,0,1,1,1,0,1

(b) 4:1 mux, selects A,B; data = F as a function of C:
    AB=00: rows 0,1 → F = 0,1  → D0 = C
    AB=01: rows 2,3 → F = 0,1  → D1 = C
    AB=10: rows 4,5 → F = 1,1  → D2 = 1
    AB=11: rows 6,7 → F = 0,1  → D3 = C
    (A 2:1 mux on A works too: A=0 → F = C;  A=1 → F = B' + C.)

(c) 3:8 decoder on A,B,C:  F = Y1 + Y3 + Y4 + Y5 + Y7   (5-input OR)
    or, since F has only three 0s:  F = NOR(Y0, Y2, Y6)   (3-input NOR)
```

Check (b) on row 6 (A, B, C = 1, 1, 0). The select 11 picks D₃ = C = 0, and F(6) = 0 ✓. All eight rows of (a), (b) and the 2:1 variant were checked by program.

Which implementation is best depends on the library cells available, on whether the select or the data signals arrive late (selects usually have the longer path through a mux), and on fanout. In an FPGA, everything becomes a small lookup table, which is exactly mux logic (chapter 5).

## 2.9 Timing and hazards

A gate's output does not change instantly when an input changes. Load capacitance must charge, and signals take time to travel along wires. Two numbers characterise each gate or circuit.

- **Propagation delay tpd:** the *maximum* time from when an input changes until the output(s) reach their final value. Delays are measured between the 50 % points of the signal swings.
- **Contamination delay tcd:** the *minimum* time from when an input changes until any output *starts* to change.

Between tcd and tpd after an input change, the output is in transition and should not be trusted. For a circuit made of gates:

```text
tpd(circuit) = Σ tpd along the CRITICAL path (the longest, slowest path)
tcd(circuit) = Σ tcd along the SHORT path    (the shortest, fastest path)
```

Real delays differ for rising and falling outputs and grow with load (fanout and wire length). These notes use one tpd and one tcd per gate, as most exam problems do. Chapter 3 combines these numbers with flip-flop timing to find the minimum clock period (from tpd) and to check hold times (from tcd).

### Worked example 8: critical and short paths

The circuit is n₁ = NAND2(A, B), n₂ = INV(C), n₃ = NAND2(n₁, n₂), Y = NOR2(n₃, D).

| Gate | tpd (ps) | tcd (ps) |
|---|---|---|
| INV | 20 | 12 |
| NAND2 | 30 | 20 |
| NOR2 | 35 | 22 |

```text
Function (bubble pushing):  n3 = (n1·n2)' = n1' + n2' = AB + C
                            Y  = (n3 + D)' = (AB + C + D)'

Paths to Y:
  A or B → NAND2 → NAND2 → NOR2 :  tpd 30+30+35 = 95 ps   tcd 20+20+22 = 62 ps
  C      → INV   → NAND2 → NOR2 :  tpd 20+30+35 = 85 ps   tcd 12+20+22 = 54 ps
  D      → NOR2                 :  tpd 35 ps              tcd 22 ps

Critical path: A (or B) → n1 → n3 → Y,  tpd = 95 ps
Short path:    D → Y,                    tcd = 22 ps
```

So after any input change, Y may start changing as early as 22 ps and is guaranteed settled by 95 ps. Speeding up the circuit means working on the A/B path, for example by merging gates into one compound AOI cell. Making the circuit safe against hold problems in chapter 3 means looking at the D path.

### Glitches

A **glitch** (hazard) is when a single input change makes an output change more than once before it settles. It happens when two paths from the changing input reconverge with different delays. For a short time the "old" term has turned off and the "new" term has not yet turned on.

**K-map view:** a glitch can occur when an input change moves between two adjacent 1-cells that are covered by *different* circles, with no single circle containing both. The fix is to add a redundant circle (the consensus term) over that boundary. It holds the output at 1 during the transition.

### Worked example 9: finding and fixing a glitch

F = AB + A'C with B = C = 1. Logically F = A + A' = 1 whatever A does, yet A falling can cause a brief 0. Assume fixed delays (tpd = tcd): INV 15 ps, AND2 30 ps and OR2 35 ps, with A' produced by an inverter.

```text
t =  0   A falls 1 → 0
t = 15   A' rises (inverter)
t = 30   AB falls  (AND responds to A at t=0)
t = 45   A'C rises (AND responds to A' at t=15)
         30 ≤ t < 45: both OR inputs are 0
t = 65   F falls  (OR responds at 30 + 35)
t = 80   F rises  (OR responds at 45 + 35)   → 15 ps low glitch on F
```

On the K-map of AB + A'C, cells ABC = 111 (circle AB) and 011 (circle A'C) are adjacent, but no circle contains both. The consensus of AB and A'C is BC, which covers both cells. With F = AB + A'C + BC, the BC term stays at 1 throughout the transition and the glitch disappears. The theorem of 2.3 says BC is logically redundant, so the function is unchanged. With these delays a *rising* A produces no glitch (AB rises at 30 ps, before A'C falls at 45 ps). With different delays it could, and the consensus term protects both directions. (This timeline was reproduced by a small event-driven simulation.)

**Do glitches matter?** In synchronous design (chapter 3), registers sample only after tpd has elapsed, so glitches on data paths are harmless and designers usually ignore them. Glitches *do* matter on any signal that acts the moment it changes, such as a clock, an asynchronous reset, a chip-select or a write-enable, and they waste dynamic power by charging capacitance for nothing.

## 2.10 Review

For F = AB + NOT(A)C and B = C = 1, identify why A toggling might cause a low glitch and why adding BC can cover the transition. Sample only inside the guaranteed timing window.

**Answer.** With B = C = 1, F = A + A', which should stay 1. When A falls, the AB term turns off after one AND delay, while the A'C term turns on only after an inverter *plus* an AND delay. During that gap both OR inputs are 0, so F dips. BC is the consensus of AB and A'C. It is 1 whenever B = C = 1, independent of A, so it holds F high across the transition, and it adds no new 1s to the function. Even without the fix, a synchronous system is safe if it samples F only after tpd from the last input change, and before the next change can propagate (tcd).

## Common mistakes / exam traps

- **Maxterm literals are the "opposite" of minterm literals.** For row 101, m₅ = AB'C but M₅ = A' + B + C'. The POS uses rows where F = **0**.
- **Forgetting the second distributive law** B + CD = (B + C)(B + D). It is the key step in many simplifications and in the De Morgan proof.
- **Dual ≠ complement.** The dual swaps AND/OR and 0/1 but leaves the variables alone. The complement also inverts each variable (De Morgan).
- **De Morgan breaks the bar, changes the operator, and applies to the whole group.** (AB + C)' = (AB)'C' = (A' + B')C', not A'B' + C'.
- **K-map ordering is 00, 01, 11, 10.** Labelling columns 00, 01, 10, 11 makes "adjacent" cells differ in two bits and gives wrong groups.
- **Forgetting wrap-around** (edges and the four corners are adjacent) produces too many terms.
- **Circles must be rectangles of 1, 2, 4, 8 … cells.** A group of 3 or 6, or an L shape, is not an implicant. Diagonal cells are not adjacent.
- **Don't-cares are optional.** Never add a circle just to cover an X. Do use an X when it enlarges a circle.
- **The minimal answer may not be unique.** If two covers tie, say so. Either earns full credit.
- **Reading the product from a circle:** keep only variables that stay constant over the circle. A circle of 4 in a 4-variable map leaves 2 literals.
- **Bubble pushing:** pushing a bubble *through* a gate flips AND ↔ OR. A lone bubble on a wire is a real inversion and cannot simply be deleted.
- **X vs Z:** X is contention or unknown (two drivers fighting, or the simulator cannot tell). Z is nobody driving. Neither is a valid logic level.
- **tpd uses the slowest path and tpd values. tcd uses the fastest path and tcd values.** Don't mix the two columns, and don't assume the short path is the one with the fewest gates without adding up its delays.
- **A glitch-free circuit needs the consensus term even though algebra calls it redundant.** Minimising a circuit can re-introduce a hazard.

## Summary / cheat sheet

```text
Combinational rules: elements combinational; each node = input or exactly one output; no cycles.
mᵢ: product, 1 only in row i (var true if 1).   Mᵢ: sum, 0 only in row i (var complemented if 1).
SOP = Σm(rows F=1)    POS = ΠM(rows F=0)    F' = Σm(rows F=0)    Mᵢ = mᵢ'

Theorems (each with dual):
 B·1=B  B·0=0  BB=B  (B')'=B  BB'=0 | B+0=B  B+1=1  B+B=B  B+B'=1
 B(C+D)=BC+BD          B+CD=(B+C)(B+D)
 B(B+C)=B              B+BC=B                (covering)
 BC+BC'=B              (B+C)(B+C')=B         (combining)
 BC+B'D+CD=BC+B'D      (B+C)(B'+D)(C+D)=(B+C)(B'+D)   (consensus)
 (AB…)'=A'+B'+…        (A+B+…)'=A'B'…        (De Morgan)
 B+B'C = B+C
Proof by perfect induction = check every row.

Bubble pushing: NAND = OR with bubbled inputs; NOR = AND with bubbled inputs;
 bubbles on both ends of a wire cancel; AND-OR ⇒ NAND-NAND; OR-AND ⇒ NOR-NOR.
X = contention/unknown; Z = floating; tristate: E=1 → Y=A, E=0 → Z.

K-map: Gray order 00 01 11 10, wraps; circles of 2ᵏ drop k variables;
 biggest circles, fewest circles; essential primes first; X optional; 0s → POS.
Mux: 2:1 Y=S'D0+SD1; 2ᴺ:1 mux = any N-input function; 2ᴺ⁻¹:1 with last var as data.
Decoder: output i = mᵢ (one-hot); F = OR of outputs where F=1.
tpd = Σ tpd on critical path; tcd = Σ tcd on short path.
Glitch: reconvergent paths with unequal delay; fix with consensus term over the boundary.
```

## Worked examples

Use the [paired experiments](../examples/README.md#bits) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

## Practice problems

**1. (Canonical forms)** G(A, B, C) = 1 for rows 0, 3, 6 and 7 only. Write G as a canonical SOP and a canonical POS, then give a minimal SOP and a minimal POS.

**Solution.** Canonical SOP: G = A'B'C' + A'BC + ABC' + ABC = Σm(0, 3, 6, 7). Canonical POS (0s at rows 1, 2, 4, 5): G = (A + B + C')(A + B' + C)(A' + B + C)(A' + B + C') = ΠM(1, 2, 4, 5). Minimal SOP: m₆ and m₇ give AB, m₃ and m₇ give BC, and m₀ has no neighbouring 1, so it stays A'B'C'. G = A'B'C' + AB + BC. Minimal POS: circle the 0s. m₄ and m₅ give AB', m₁ and m₅ give B'C, and m₂ is alone, giving A'BC'. So G' = AB' + B'C + A'BC', and G = (A' + B)(B + C')(A + B' + C). Check row 3 (0, 1, 1): (1 + 1)(1 + 0)(0 + 0 + 1) = 1 ✓. Row 5 (1, 0, 1): (0 + 0) = 0, so G = 0 ✓.

**2. (Proofs)** (a) Prove B + B'C = B + C by perfect induction. (b) Prove the same identity algebraically. (c) Write its dual.

**Solution.** (a) The rows (B, C) = 00, 01, 10, 11 give B + B'C = 0, 1, 1, 1 and B + C = 0, 1, 1, 1. They are equal in every row ∎. (b) B + B'C = (B + B')(B + C) by the second distributive law, = 1·(B + C) = B + C ∎. (c) The dual is B(B' + C) = BC. Check: BB' + BC = 0 + BC.

**3. (Algebraic simplification)** Simplify Y = (A + B')(A + B)(A' + C), naming each theorem.

**Solution.** (A + B')(A + B) = A + B'B by the second distributive law (equivalently the dual combining theorem), = A + 0 = A by complements and identity. Then Y = A(A' + C) = AA' + AC = 0 + AC = AC (distributivity, complements, identity). So Y = AC. Spot-check A = 1, B = 0, C = 1: (1)(1)(0 + 1) = 1 and AC = 1 ✓. A = 0, B = 1: (0 + 0) = 0 and AC = 0 ✓.

**4. (K-map with two minimal answers)** Minimise F(A, B, C) = Σm(0, 1, 2, 5, 6, 7).

**Solution.**

| A \ BC | 00 | 01 | 11 | 10 |
|---|---|---|---|---|
| **0** | 1 | 1 | 0 | 1 |
| **1** | 0 | 1 | 1 | 1 |

Each 1 has two neighbouring 1s, and the six prime implicants are all pairs: A'B' (m0, m1), A'C' (m0, m2), B'C (m1, m5), BC' (m2, m6), AC (m5, m7) and AB (m6, m7). None of them is essential, because every 1 is covered by two primes. Three pairs suffice, and there are two ways to choose them: **F = A'B' + BC' + AC** or **F = A'C' + B'C + AB**. Both have 3 terms and 6 literals, and both are correct and minimal. No group of four exists, because the two 0s (m3, m4) break every possible rectangle of four.

**5. (Don't-cares, SOP vs POS)** Minimise F(A, B, C, D) = Σm(1, 3, 7, 11, 15) with don't-cares d(0, 2, 5) as a minimal SOP and as a minimal POS. Which is cheaper?

**Solution.**

| AB \ CD | 00 | 01 | 11 | 10 |
|---|---|---|---|---|
| **00** | X | 1 | 1 | X |
| **01** | 0 | X | 1 | 0 |
| **11** | 0 | 0 | 1 | 0 |
| **10** | 0 | 0 | 1 | 0 |

The column CD = 11 (m3, m7, m15, m11) gives CD, which is essential (it is the only cover for m15 and m11). The remaining 1 is m1. It can be covered by the top row with X0 and X2, giving A'B' (m0, m1, m3, m2), or by A'D (m1, m3, m5, m7, using X5). So F = CD + A'B' or F = CD + A'D: two terms and 4 literals either way. POS: the 0s are m4, m6, m8, m9, m10, m12, m13, m14. The columns CD = 00 and CD = 10 contain only 0s and Xs, and together they form the wrap-around group D', which uses X0 and X2. m9 and m13 with m8 and m12 form AC' (rows 11/10 × columns 00/01). So F' = D' + AC', and F = D(A' + C). That is 3 literals, the cheapest form. Expanding it gives A'D + CD, the second SOP answer.

**6. (Design from words)** Design a circuit with inputs A = A₁A₀ and B = B₁B₀ (2-bit unsigned numbers) whose output GT = 1 when A > B. Give the minimal SOP.

**Solution.** List the 1-rows, using index A₁A₀B₁B₀: A = 1 > B = 0 is m4. A = 2 > B = 0 or 1 gives m8 and m9. A = 3 > B = 0, 1 or 2 gives m12, m13 and m14. Map, with rows A₁A₀ and columns B₁B₀:

| A₁A₀ \ B₁B₀ | 00 | 01 | 11 | 10 |
|---|---|---|---|---|
| **00** | 0 | 0 | 0 | 0 |
| **01** | 1 | 0 | 0 | 0 |
| **11** | 1 | 1 | 0 | 1 |
| **10** | 1 | 1 | 0 | 0 |

The groups are: rows 11/10 × columns 00/01, giving **A₁B₁'** (m8, m9, m12, m13); row 11 × columns 00 and 10 (wrap), giving **A₁A₀B₀'** (m12, m14); and rows 01/11 × column 00, giving **A₀B₁'B₀'** (m4, m12). All three are essential: they are needed for m9 (or m8), m14 and m4 respectively. GT = A₁B₁' + A₁A₀B₀' + A₀B₁'B₀'. The intuition: A wins on the high bit, or the high bits tie in a way covered by the other two terms. A program check against "A > B" agrees on all 16 rows.

**7. (Bubble pushing)** A circuit computes n₁ = NOR(A, B), n₂ = NOR(C', D) and Y = NOR(n₁, n₂). Find Y in simplest form and say what kind of two-level logic this is.

**Solution.** Y = NOR(n₁, n₂) = AND with bubbled inputs, so Y = n₁'·n₂'. The bubbles on the outputs of the NORs driving it cancel those inputs: n₁' = A + B and n₂' = C' + D. So Y = (A + B)(C' + D). This is OR–AND (POS) logic built as NOR–NOR, the dual of the NAND–NAND form. Expanding gives AC' + AD + BC' + BD, but the POS form is already minimal at 4 literals.

**8. (Mux and decoder logic)** (a) Implement F(A, B, C, D) = Σm(0, 4, 5, 6, 7, 13, 15) with one 8:1 mux whose selects are A, B, C. (b) Implement a full adder (S = A ⊕ B ⊕ Cin, Cout = majority) with a 3:8 decoder and OR gates.

**Solution.** (a) For each ABC, look at the rows D = 0 and D = 1. 000 covers m0 and m1, values 1 and 0, so the input is D'. 001 covers m2 and m3, values 0 and 0, so 0. 010 covers m4 and m5, values 1 and 1, so 1. 011 covers m6 and m7, values 1 and 1, so 1. 100 covers m8 and m9, so 0. 101 covers m10 and m11, so 0. 110 covers m12 and m13, values 0 and 1, so D. 111 covers m14 and m15, values 0 and 1, so D. The data inputs D₀ … D₇ are D', 0, 1, 1, 0, 0, D, D. (For comparison, the minimal SOP is A'B + A'C'D' + BD.) (b) With the decoder on A, B, Cin, S is 1 when an odd number of inputs is 1: S = Y₁ + Y₂ + Y₄ + Y₇. Cout is 1 when two or more inputs are 1: Cout = Y₃ + Y₅ + Y₆ + Y₇. This needs two 4-input OR gates.

**9. (Timing and glitches)** A full adder is built as S = XOR(XOR(A, B), Cin) and Cout = OR(AND(A, B), AND(Cin, XOR(A, B))), sharing the first XOR. Delays: XOR2 tpd 60 / tcd 40 ps, AND2 40 / 25 ps, OR2 45 / 30 ps. (a) Find tpd and tcd for Cout and for S, and for the adder as a whole. (b) A different circuit computes F = A'C' + AB. Which single-input transition can glitch, and what term fixes it?

**Solution.** (a) Cout paths: A or B → XOR → AND → OR = 60 + 40 + 45 = **145 ps** (critical). A or B → AND → OR = 40 + 45 = 85 ps. Cin → AND → OR = 85 ps. Cout tcd: the shortest path is A, B or Cin → AND → OR = 25 + 30 = **55 ps**. The XOR path gives 40 + 25 + 30 = 95 ps. S paths: A or B → XOR → XOR = 120 ps (tpd), and Cin → XOR = 40 ps (tcd). The whole adder has tpd = max(145, 120) = **145 ps** and tcd = min(55, 40) = **40 ps**. (b) With B = 1 and C = 0, F = A' + A, and the two terms are fed through paths of different delay (one has an extra inverter). So A changing, especially A falling when A' comes from an inverter, can produce a brief 0. On the K-map, cells ABC = 010 (circle A'C') and 110 (circle AB) are adjacent but not in a common circle. The consensus of A'C' and AB is **BC'**. Adding it gives F = A'C' + AB + BC', which is glitch-free for that transition and still the same function.

**10. (X and Z)** Two tristate buffers drive a shared bus line. Buffer 1 has data 1 and enable E₁. Buffer 2 has data 0 and enable E₂. (a) Give the bus value for each (E₁, E₂). (b) The bus feeds Y = Bus AND G in a four-value simulator. What is Y when the bus is undriven and G = 0? When G = 1?

**Solution.** (a) (0, 0): nobody drives, so Z (floating). (0, 1): buffer 2 drives 0, so 0. (1, 0): buffer 1 drives 1, so 1. (1, 1): both drive opposite values, which is contention, so X (and a real circuit draws a large current). The control logic must make E₁ and E₂ never both 1, for example by deriving them from a decoder. (b) A z at a gate input is treated as x. With G = 0, the controlling 0 wins, so Y = 0. With G = 1, Y = x. In hardware, a floating CMOS input can also cause static current, so a real design would add a pull-up/pull-down or guarantee that some driver is always enabled.

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
