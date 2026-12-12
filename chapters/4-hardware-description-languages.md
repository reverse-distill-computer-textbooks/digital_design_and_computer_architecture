# 4. Hardware Description Languages

*2007 first edition · MIPS track · Independent notes*

## Learning goals

After this chapter you should be able to:

- Write combinational modules in Verilog and SystemVerilog using operators, conditional assignment, internal signals, numbers, Z/X and bit swizzling, and predict their values, including operator precedence.
- Build hierarchical designs by instantiating modules, and write the idioms for flip-flops, resettable and enabled registers, synchronizers and latches.
- Use `always` blocks with `if` and `case` correctly. Apply the blocking/nonblocking rules, and explain the races and wrong hardware that come from breaking them.
- Code a Moore or Mealy FSM in HDL from its state transition diagram.
- Write parameterized modules and `generate` loops.
- Write simple, self-checking and test-vector-driven testbenches.
- Say which constructs synthesize to hardware and which exist only for simulation.

There is no HDL simulator in this repository's toolchain, so every code example here was checked by careful reading and by modelling the same logic in Python. The models cover the truth tables, the cycle traces and both orderings of the race examples.

## 4.1 HDL models

A **hardware description language (HDL)** describes hardware as text. The two industry families are **Verilog** (IEEE 1364, extended as **SystemVerilog**, IEEE 1800) and **VHDL** (IEEE 1076). The textbook teaches a Verilog-family language side by side with VHDL. These notes use Verilog-2001 and SystemVerilog (SV), shown side by side where they differ.

**Modules.** The unit of design is a **module**: a block with named input and output **ports**. A module can be described in two ways:

- **Behaviourally**: what it does, using assignments and operators.
- **Structurally**: how it is built from smaller instantiated modules.

Real designs mix both, in a hierarchy.

```verilog
// Verilog-2001: majority of three inputs
module majority(input a, b, c,
                output y);
  assign y = a & b | b & c | a & c;
endmodule
```

```systemverilog
// SystemVerilog: same module; 'logic' replaces Verilog's wire/reg
module majority(input  logic a, b, c,
                output logic y);
  assign y = a & b | b & c | a & c;
endmodule
```

**Concurrency.** Every `assign` and every `always` block runs concurrently, like gates on a chip. Their order in the file does not matter. Only statements *inside* one `always` block are ordered.

**Simulation vs synthesis.**

- A **simulator** applies inputs and computes outputs over time. It understands the whole language, including delays, `initial` blocks, `$display` and file I/O.
- A **synthesis** tool translates a **synthesizable subset** into a netlist of gates and flip-flops. It ignores delays, and cannot build hardware from testbench-only constructs.

Write hardware in a small set of idioms that synthesize predictably. Imagine the circuit first, then describe it. Code that simulates "correctly" but describes no sensible hardware is a bug. So is code whose sensitivity list makes simulation behave differently from the synthesized gates (example in §4.5).

| Topic | Verilog-2001 | SystemVerilog |
|---|---|---|
| signal types | `wire` (driven by `assign` or ports), `reg` (assigned in `always`). A `reg` is *not* necessarily a register | `logic` for almost everything. Use `tri` for nets with several (tristate) drivers |
| combinational block | `always @(*)` | `always_comb` |
| flip-flop block | `always @(posedge clk)` | `always_ff @(posedge clk)` |
| latch block | `always @(clk, d)` | `always_latch` |
| named states | `parameter S0 = 2'b00, ...` | `typedef enum logic [1:0] {S0, S1, ...} statetype;` |

The SV `always_*` keywords state your intent. Tools then warn you if, for example, an `always_comb` block would infer a latch.

## 4.2 Combinational code

### Bitwise operators

`~` (NOT), `&` (AND), `|` (OR), `^` (XOR) and `~^` (XNOR) operate bit by bit on buses. With `a = 4'b1100` and `b = 4'b1010`:

```text
a & b  = 1000     a | b   = 1110     a ^ b = 0110
~(a|b) = 0001     a ~^ b  = 1001     ~a & b = 0010
```

Don't confuse these with the **logical** operators `!`, `&&` and `||`, which treat a whole bus as one true/false value (nonzero means true) and return 1 bit. For example, `~4'b0101 = 4'b1010` but `!4'b0101 = 1'b0`.

### Reduction operators

A unary `&`, `|`, `^`, `~&`, `~|` or `~^` combines all bits of one bus into a single bit. For `v = 4'b1101`:

```text
&v = 0   |v = 1   ^v = 1 (three 1s, odd parity)   ~&v = 1   ~|v = 0   ~^v = 0
```

`^v` is the parity bit, and `|v` asks "is any bit set?".

### Conditional assignment

`assign y = s ? d1 : d0;` describes a 2:1 multiplexer. Conditionals nest to make wider muxes:

```systemverilog
assign y = s[1] ? (s[0] ? d3 : d2) : (s[0] ? d1 : d0);   // 4:1 mux
```

### Internal variables

Declare internal signals for intermediate results, just as you would label internal wires on a schematic. A full adder written with **propagate** p and **generate** g:

```systemverilog
module fulladder(input  logic a, b, cin,
                 output logic s, cout);
  logic p, g;                 // internal signals
  assign p = a ^ b;
  assign g = a & b;
  assign s    = p ^ cin;
  assign cout = g | (p & cin);
endmodule
```

The four assigns are concurrent. Whenever `a` changes, `p` and `g` update, and then `s` and `cout` do. That is exactly how the gates behave.

### Precedence

From highest to lowest. Operators on the same line have equal precedence.

```text
!  ~  and unary reduction & ~& | ~| ^ ~^, unary + -      (highest)
**
*  /  %
+  -                       (binary)
<<  >>  <<<  >>>
<  <=  >  >=
==  !=  ===  !==
&                          (binary)
^  ~^                      (binary)
|                          (binary)
&&
||
?:                                                         (lowest)
```

Consequences:

- `~a | b & c` means `(~a) | (b & c)`, because NOT is highest and AND binds tighter than OR.
- `a + b << 1` means `(a + b) << 1`.
- **Trap:** `a == b & c` means `(a == b) & c`, because equality binds tighter than bitwise AND, as in C.

Use parentheses whenever you are not certain.

### Numbers

The format is `N'Bvalue`: N is the width in bits, B is the base (`b`, `o`, `d` or `h`), and underscores are ignored.

| Literal | Width | Bits | Value |
|---|---|---|---|
| `3'b101` | 3 | 101 | 5 |
| `'b11` | 32 (unsized) | 000…0011 | 3 |
| `8'b11` | 8 | 00000011 | 3 (zero-extended) |
| `8'b1010_1011` | 8 | 10101011 | 171 |
| `3'd6` | 3 | 110 | 6 |
| `6'o42` | 6 | 100010 | 34 |
| `8'hAB` | 8 | 10101011 | 171 |
| `42` | 32 | 0…0101010 | 42 |

Rules:

- Unsized constants are at least 32 bits. A sized constant with too few digits is zero-extended, but if its leftmost digit is `x` or `z` it is extended with x or z (`8'bz` is `zzzzzzzz`).
- A value too large for its width is **truncated** from the left, usually with only a warning (`5'd35` becomes `00011`).
- An `s` marks a signed literal (`8'shF3` is −13), and `$signed(x)` reinterprets a signal as signed. The arithmetic right shift `>>>` copies the sign bit only when its operand is signed: `8'sb1001_0110 >>> 2 = 8'b1110_0101` (−106 → −27), whereas `>> 2` gives `0010_0101`.
- SV adds the fill literals `'0` and `'1`, which set every bit of any width to 0 or 1.

### Z and X

Simulators use four values: `0`, `1`, `z` and `x`.

- **z (floating, high impedance)** means nothing drives the node. A **tristate buffer** produces it:

```systemverilog
module tristate4(input  logic [3:0] a,
                 input  logic       en,
                 output tri   [3:0] y);   // 'tri': may have several drivers
  assign y = en ? a : 4'bz;
endmodule
```

- **x (unknown or illegal)** appears when a node is driven to 0 and 1 at once (**contention**), when a flop has not been initialised, or as the result of an operation the simulator cannot resolve. A gate's inputs treat z like x.

```text
AND | 0 1 x z        OR | 0 1 x z
 0  | 0 0 0 0         0 | 0 1 x x
 1  | 0 1 x x         1 | 1 1 1 1
 x  | 0 x x x         x | x 1 x x
 z  | 0 x x x         z | x 1 x x
```

A controlling value still wins: `0 & x = 0` and `1 | x = 1`. Seeing x in simulation almost always means a bug, such as a missing reset, two drivers, or an unconnected input. In synthesized hardware there is no x. The wire has some real voltage, possibly invalid. An `x` in a `case` item or assigned as an output can be used as a **don't care**, giving synthesis freedom to minimise.

### Bit swizzling

Concatenation `{...}` joins buses, and replication `{n{...}}` repeats one. With `c = 3'b101` and `d = 3'b010`:

```systemverilog
assign y = {c[2:1], {3{d[0]}}, c[0], 3'b101};
// c[2:1]=10 | d[0]=0 repeated 3 times=000 | c[0]=1 | 101  ->  y = 9'b10_000_1_101
```

The width of y is 2 + 3 + 1 + 3 = 9. Sign extension of a 16-bit immediate, used all over the MIPS datapath, is written `{{16{imm[15]}}, imm}`.

### Delays

In simulation, `#n` delays an assignment by n time units. The units are set with `` `timescale unit/precision ``. Synthesis **ignores** delays. They are only for modelling and for testbenches.

```verilog
`timescale 1ns/1ps
module delaydemo(input a, b, c, output y);
  wire nc, ab;
  assign #1 nc = ~c;
  assign #2 ab = a & b;
  assign #3 y  = ab | nc;
endmodule
```

**Worked trace.** Start settled with a = b = 0 and c = 1, so nc = 0, ab = 0 and y = 0.

| Time (ns) | Event | Consequence |
|---|---|---|
| 10 | c → 0 | nc → 1 at 11, y → 1 at 14 |
| 20 | a, b → 1 | ab → 1 at 22. y is already 1, so no change |
| 30 | c → 1 | nc → 0 at 31. y = ab \| nc is still 1 |
| 40 | a → 0 | ab → 0 at 42, then y → 0 at 45 |

Continuous-assignment delays are **inertial**: if the right-hand side changes again before the delayed update happens, the pending update is replaced, so pulses shorter than the delay are swallowed.

### Worked example 4.A — evaluating expressions

Let `a = 4'b0110`, `b = 4'b0011`, `c = 1'b1`. Evaluate (i) `a & b | ~a`, (ii) `^a`, (iii) `a == b & c`, (iv) `{a[1:0], {2{c}}, b[3]}`, (v) `a + b >> 1`.

**Solution.**

- (i) `a & b = 0010` and `~a = 1001`. The OR gives **1011**.
- (ii) a has two 1s, so the parity is **0**.
- (iii) This parses as `(a == b) & c = 0 & 1` = **0**. It is *not* `a == (b & c)`. That would compare 0110 with 0011 & 0001, where c is zero-extended to 4 bits, and also give 0 here, but by a different route.
- (iv) `a[1:0] = 10`, `{2{c}} = 11`, `b[3] = 0`, so the result is **5'b10110**.
- (v) + binds tighter than >>, so this is `(0110 + 0011) >> 1 = 1001 >> 1` = **0100**, keeping the 4-bit result width if assigned to a 4-bit signal.

(All five were checked in Python.)

## 4.3 Structural hierarchy

**Structural modelling** instantiates modules inside other modules: `modulename instancename(port connections);`. Connections can be **positional** (in the declared port order) or **named** (`.port(signal)`). Named connections are safer, because a reordered port list cannot silently swap signals.

```systemverilog
module halfadder(input  logic a, b,
                 output logic s, c);
  assign s = a ^ b;
  assign c = a & b;
endmodule

module fulladder_s(input  logic a, b, cin,
                   output logic s, cout);
  logic s1, c1, c2;
  halfadder ha1(.a(a),  .b(b),   .s(s1), .c(c1));  // named
  halfadder ha2(s1, cin, s, c2);                   // positional: a, b, s, c
  assign cout = c1 | c2;
endmodule
```

**Check:** for a = 1, b = 1, cin = 1, ha1 gives s1 = 0 and c1 = 1, ha2 gives s = 0 ^ 1 = 1 and c2 = 0, so cout = 1. Sum 3 = binary 11 ✓.

**Partial buses** connect slices of a bus. An 8-bit 2:1 mux built from two 4-bit muxes, where `mux2` is the parameterized mux of §4.7:

```systemverilog
module mux2_8(input  logic [7:0] d0, d1,
              input  logic       s,
              output logic [7:0] y);
  mux2 #(4) lsbmux(d0[3:0], d1[3:0], s, y[3:0]);
  mux2 #(4) msbmux(d0[7:4], d1[7:4], s, y[7:4]);
endmodule
```

A 4:1 mux built from three 2:1 muxes follows the same pattern: two first-level muxes select on `s[0]`, and a third selects between their outputs on `s[1]`.

**Good structure:**

- Each level of the hierarchy should be either purely structural (instances and wires) or purely behavioural.
- Give every instance a meaningful name.
- Check bus widths at every port. A width mismatch is usually only a warning, and it silently truncates or zero-extends.

## 4.4 Sequential code

The idioms below describe flip-flops. Synthesis tools recognise them, so write them exactly like this.

**Register.** On the rising edge, q takes d.

```verilog
// Verilog
module flop(input clk, input [3:0] d, output reg [3:0] q);
  always @(posedge clk)
    q <= d;
endmodule
```

```systemverilog
// SystemVerilog
module flop(input  logic       clk,
            input  logic [3:0] d,
            output logic [3:0] q);
  always_ff @(posedge clk)
    q <= d;
endmodule
```

`@(posedge clk)` is the **sensitivity list**: the block runs only on a rising edge, so q changes only then. `<=` is the **nonblocking** assignment used for every clocked signal (§4.5).

**Resettable register: asynchronous vs synchronous.**

```systemverilog
// asynchronous reset: reset is in the sensitivity list
always_ff @(posedge clk, posedge reset)
  if (reset) q <= 4'b0;
  else       q <= d;

// synchronous reset: only clk is in the sensitivity list
always_ff @(posedge clk)
  if (reset) q <= 4'b0;
  else       q <= d;
```

In Verilog, write `always @(posedge clk, posedge reset)` (or `posedge clk or posedge reset`) with `q` declared `reg`.

**Enabled, resettable register.** Reset has priority, then enable. With en = 0, q keeps its value: the synthesizer builds the recirculating mux from Chapter 3, not a gated clock.

```systemverilog
always_ff @(posedge clk, posedge reset)
  if      (reset) q <= 4'b0;
  else if (en)    q <= d;
```

**Multiple registers in one block: a two-flop synchronizer.**

```systemverilog
module sync(input  logic clk, d,
            output logic q);
  logic n1;
  always_ff @(posedge clk) begin
    n1 <= d;     // first flop
    q  <= n1;    // second flop: gets n1's OLD value
  end
endmodule
```

Because both assignments are nonblocking, the right-hand sides are read before either left-hand side updates. This describes two flops in series.

**Latch** (level-sensitive; avoid unless you mean it):

```verilog
always @(clk, d)            // Verilog
  if (clk) q <= d;
```

```systemverilog
always_latch                // SystemVerilog
  if (clk) q <= d;
```

When clk = 1 the latch is transparent. When clk = 0 no assignment happens, so q keeps its old value, which is a latch. The same "no assignment means remember" rule is what creates *accidental* latches in combinational code (§4.5).

## 4.5 Conditional logic

`always` blocks allow `if`/`else` and `case`, which make complex combinational logic much easier to read. In SV use `always_comb`. In Verilog use `always @(*)`, which re-evaluates whenever any signal read in the block changes. Inside a combinational block, use **blocking** assignments `=`, which take effect immediately, in order.

```verilog
// Verilog full adder with internal variables inside always @(*)
module fulladder(input a, b, cin, output reg s, cout);
  reg p, g;
  always @(*) begin
    p = a ^ b;          // blocking: p is updated before the next line reads it
    g = a & b;
    s = p ^ cin;
    cout = g | (p & cin);
  end
endmodule
```

### case

A `case` statement selects on one expression. **Every output must be assigned on every path**, so include a `default`.

```systemverilog
// 3-bit binary to Gray code, as a lookup table
module bin2gray(input  logic [2:0] b,
                output logic [2:0] g);
  always_comb
    case (b)
      3'd0: g = 3'b000;   3'd1: g = 3'b001;
      3'd2: g = 3'b011;   3'd3: g = 3'b010;
      3'd4: g = 3'b110;   3'd5: g = 3'b111;
      3'd6: g = 3'b101;   3'd7: g = 3'b100;
      default: g = 3'bxxx;   // unreachable; x lets synthesis treat it as don't care
    endcase
endmodule
```

The table equals `g = b ^ (b >> 1)` (checked in Python for all 8 inputs). Synthesis turns either form into the same two XOR gates.

### if/else and casez — priority logic

`if`/`else if` chains imply **priority**. `casez` treats `?` as a don't-care bit. Below is a 4-input priority encoder: idx is the number of the highest-numbered request bit that is set, and valid says whether any bit is set.

```systemverilog
module prienc4(input  logic [3:0] req,
               output logic [1:0] idx,
               output logic       valid);
  always_comb begin
    valid = 1'b1;              // default first: avoids latches
    casez (req)
      4'b1???: idx = 2'd3;
      4'b01??: idx = 2'd2;
      4'b001?: idx = 2'd1;
      4'b0001: idx = 2'd0;
      default: begin idx = 2'd0; valid = 1'b0; end
    endcase
  end
endmodule
```

The same logic as an if-chain is `if (req[3]) idx = 3; else if (req[2]) idx = 2; else if (req[1]) idx = 1; else idx = 0;` with `valid = |req`. Both versions were checked against a Python reference for all 16 inputs (the table appears in §4.8).

### The accidental-latch trap

```systemverilog
always_comb
  if (en) y = d;          // no else: when en = 0, y must "remember"
```

This describes a **latch**, not a gate. The fix is to assign y on every path: add `else y = 1'b0;`, or put a default assignment `y = 1'b0;` before the `if`. A `case` without a `default` (or without covering every value) has the same problem. `always_comb` makes tools flag it.

### Blocking vs nonblocking assignment

**Semantics within one simulation time step.**

- `a = b;` (blocking) evaluates b and updates a **immediately**, before the next statement runs.
- `a <= b;` (nonblocking) evaluates b now, but schedules the update to a for the end of the time step. The updates happen after every block triggered at that time has read its right-hand sides.

Nonblocking assignments therefore model flip-flops: all flops sample their D inputs at the edge, and only then do all Qs change.

**The rules (follow them every time):**

1. Clocked logic: `always_ff @(posedge clk)` (or `always @(posedge clk)`) with **nonblocking** `<=`.
2. Simple combinational logic: continuous `assign`.
3. Complicated combinational logic: `always_comb` (or `always @(*)`) with **blocking** `=`. Assign each output on every path.
4. Do not assign the same signal in more than one `always` block or `assign` statement.

### Worked example 4.B — a race caused by blocking assignments

```verilog
// BAD: two clocked blocks, blocking assignments
always @(posedge clk) a = b;
always @(posedge clk) b = a;
```

Start with a = 0 and b = 1, then apply one rising edge. Both blocks are triggered at the same time, and the simulator may run them in **either order**:

| Order | Step 1 | Step 2 | Result |
|---|---|---|---|
| block 1 first | a = b → a = 1 | b = a → b = 1 | a = 1, b = 1 |
| block 2 first | b = a → b = 0 | a = b → a = 0 | a = 0, b = 0 |

The outcome depends on scheduling. That is a **race**, and different simulators (or versions) can disagree. With nonblocking `a <= b; b <= a;`, both right-hand sides are read first (b = 1, a = 0), then both update, giving **a = 1, b = 0**: a clean swap, which is what two cross-connected flops do in hardware. (Both orders and the nonblocking result were modelled in Python.)

### Worked example 4.C — blocking assignments collapse registers

Rewrite the synchronizer with blocking assignments:

```systemverilog
always_ff @(posedge clk) begin   // BAD
  n1 = d;
  q  = n1;     // reads the NEW n1, which already equals d
end
```

At each edge q receives the d sampled at that same edge, so this describes **one** flop. n1 is optimised away. Trace with d = 1, 0, 0, 1, 1, 0, 1, 1 at successive edges (q shown after each edge, starting from 0):

```text
d (at edge)            : 1 0 0 1 1 0 1 1
q, nonblocking (2 flops): 0 1 0 0 1 1 0 1     (q = d from the previous edge)
q, blocking (1 flop)    : 1 0 0 1 1 0 1 1     (q = d from this edge)
```

A 3-stage shift register written `q0 = d; q1 = q0; q2 = q1;` collapses the same way: q2 simply follows d. Writing the statements in reverse order happens to work, but depends on statement order, which is fragile. Use `<=` and the order stops mattering. (Traces modelled in Python.)

**The opposite mistake**, nonblocking assignments in combinational logic, is slower and can be wrong. Suppose the Verilog full adder above used `<=` with the sensitivity list `always @(a, b, cin)`. When a changes from 0 to 1 (with b = cin = 0), the block computes `p <= 1` but `s <= p ^ cin` using the **old** p = 0. So s stays 0, although 0 + 1 + 0 = 1. Because p is not in the sensitivity list, the block never re-runs and s stays wrong. With `@(*)` the block re-runs when p updates and the final answer is right, but only after extra evaluations, and synthesis would build the correct adder anyway. That is a simulation/synthesis mismatch. Follow rule 3 and the problem never arises.

## 4.6 FSMs in HDL

Code an FSM as three parts that mirror the Chapter 3 block diagram:

1. a **state register** (`always_ff`, with reset);
2. **next-state logic** (`always_comb` with a `case` on the state);
3. **output logic** (`assign`, or inside the case).

Here is the Mealy "1101" detector from Chapter 3, worked example 3.C.

```systemverilog
// SystemVerilog
module det1101(input  logic clk, reset, a,
               output logic y);
  typedef enum logic [1:0] {S0, S1, S2, S3} statetype;
  statetype state, nextstate;

  // state register
  always_ff @(posedge clk, posedge reset)
    if (reset) state <= S0;
    else       state <= nextstate;

  // next-state logic
  always_comb
    case (state)
      S0:      nextstate = a ? S1 : S0;
      S1:      nextstate = a ? S2 : S0;
      S2:      nextstate = a ? S2 : S3;
      S3:      nextstate = a ? S1 : S0;
      default: nextstate = S0;
    endcase

  // output logic: Mealy, because it uses input a
  assign y = (state == S3) & a;
endmodule
```

```verilog
// Verilog-2001
module det1101(input clk, reset, a, output y);
  reg [1:0] state, nextstate;
  parameter S0 = 2'b00, S1 = 2'b01, S2 = 2'b10, S3 = 2'b11;

  always @(posedge clk, posedge reset)
    if (reset) state <= S0;
    else       state <= nextstate;

  always @(*)
    case (state)
      S0:      nextstate = a ? S1 : S0;
      S1:      nextstate = a ? S2 : S0;
      S2:      nextstate = a ? S2 : S3;
      S3:      nextstate = a ? S1 : S0;
      default: nextstate = S0;
    endcase

  assign y = (state == S3) & a;
endmodule
```

The `enum` assigns S0..S3 the codes 0..3 by default. Synthesis tools may re-encode states (for example as one-hot) unless told otherwise. Because the code names states rather than bits, the encoding is a tool option rather than a rewrite. A Python model of this exact case statement reproduces the Chapter 3 trace: input 1 1 0 1 1 0 1 0 1 gives y = 0 0 0 1 0 0 1 0 0.

A **Moore** machine computes outputs from the state alone. Here is the crossing controller from Chapter 3, worked example 3.B:

```systemverilog
module crossing(input  logic clk, reset, b,
                output logic green, yellow, red, walk);
  typedef enum logic [1:0] {GO, SLOW, WALK, CLEAR} statetype;
  statetype state, nextstate;

  always_ff @(posedge clk, posedge reset)
    if (reset) state <= GO;
    else       state <= nextstate;

  always_comb
    case (state)
      GO:      nextstate = b ? SLOW : GO;
      SLOW:    nextstate = WALK;
      WALK:    nextstate = b ? WALK : CLEAR;
      CLEAR:   nextstate = GO;
      default: nextstate = GO;
    endcase

  assign green  = (state == GO);
  assign yellow = (state == SLOW);
  assign red    = (state == WALK) | (state == CLEAR);
  assign walk   = (state == WALK);
endmodule
```

## 4.7 Parameters

**Parameters** make a module generic, for example in its width. Give each parameter a default, and override it when you instantiate the module.

```systemverilog
module mux2 #(parameter WIDTH = 8)
             (input  logic [WIDTH-1:0] d0, d1,
              input  logic             s,
              output logic [WIDTH-1:0] y);
  assign y = s ? d1 : d0;
endmodule

// instances
mux2          m8 (a8,  b8,  s, y8);     // default WIDTH = 8
mux2 #(12)    m12(a12, b12, s, y12);    // positional override
mux2 #(.WIDTH(32)) m32(.d0(x), .d1(z), .s(s), .y(w));   // named override
```

In Verilog-2001 the header is `module mux2 #(parameter WIDTH = 8) (input [WIDTH-1:0] d0, d1, ...)`, which is the same idea.

**A decoder with N inputs and 2ᴺ outputs:**

```systemverilog
module decoder #(parameter N = 3)
                (input  logic [N-1:0]    a,
                 output logic [2**N-1:0] y);
  always_comb begin
    y    = '0;        // all outputs low ...
    y[a] = 1'b1;      // ... then set the selected one (blocking: the later line wins)
  end
endmodule
```

**generate** builds repeated hardware from a loop evaluated at elaboration time (before simulation or synthesis). Here is an N-bit parity chain:

```systemverilog
module parityN #(parameter WIDTH = 8)
                (input  logic [WIDTH-1:0] a,
                 output logic             y);
  logic [WIDTH-1:0] x;
  genvar i;
  assign x[0] = a[0];
  generate
    for (i = 1; i < WIDTH; i = i + 1) begin : chain
      assign x[i] = x[i-1] ^ a[i];
    end
  endgenerate
  assign y = x[WIDTH-1];     // same function as ^a
endmodule
```

`generate if (...)` can also select between implementations based on a parameter. Test parameterized modules at their edge values (WIDTH = 1 as well as typical widths) and avoid parameter values that would declare zero-width buses. (The decoder and the parity chain were checked against Python references for several widths.)

## 4.8 Testbenches

A **testbench** is an HDL module, never synthesized, that instantiates the **device under test (DUT)**, applies inputs and checks outputs. It may use any simulation construct: `initial`, `#delays`, `$display`, `$readmemb`/`$readmemh`, `$finish`, and the case-equality operators `===`/`!==`, which compare x and z literally. Always compare with `!==`, so that an x output counts as a failure instead of slipping through.

**1. Simple testbench** (apply stimuli, then inspect waveforms by eye):

```systemverilog
module tb_prienc4_simple();
  logic [3:0] req;  logic [1:0] idx;  logic valid;
  prienc4 dut(req, idx, valid);
  initial begin
    req = 4'b0000; #10;
    req = 4'b0001; #10;
    req = 4'b0110; #10;
    req = 4'b1011; #10;
  end
endmodule
```

**2. Self-checking testbench**, here for the Mealy FSM of §4.6. It checks y *between* clock edges, after the input has been applied and before the next edge, because a Mealy output depends on the current input.

```systemverilog
module tb_det1101();
  logic clk, reset, a, y;
  logic [8:0] seq      = 9'b110110101;  // applied left to right
  logic [8:0] expected = 9'b000100100;
  integer i, errors = 0;

  det1101 dut(clk, reset, a, y);

  always begin clk = 0; #5; clk = 1; #5; end   // rising edges at 5, 15, 25, ...

  initial begin
    reset = 1; a = 0; #12; reset = 0;          // release reset between edges
    for (i = 8; i >= 0; i = i - 1) begin
      a = seq[i];
      #2;                                       // let y settle
      if (y !== expected[i]) begin
        $display("cycle %0d: y = %b, expected %b", 8 - i, y, expected[i]);
        errors = errors + 1;
      end
      @(posedge clk); #1;                       // move just past the edge
    end
    $display("finished with %0d errors", errors);
    $finish;
  end
endmodule
```

The expected string is the Mealy row of the Chapter 3 trace, and the Python model confirms it. Note how the bench never samples exactly *at* an edge.

**3. Test-vector testbench.** Put inputs and expected outputs in a text file, one vector per line. `$readmemb` loads the file into an array. A clock paces the test: apply a vector just after each rising edge, check on the falling edge, and stop at the first entry that was never loaded (all x).

`prienc4.tv` (format `req_idx_valid`; the underscores are ignored), generated and checked in Python:

```text
0000_00_0
0001_00_1
0010_01_1
0011_01_1
0100_10_1
0101_10_1
0110_10_1
0111_10_1
1000_11_1
1001_11_1
1010_11_1
1011_11_1
1100_11_1
1101_11_1
1110_11_1
1111_11_1
```

```systemverilog
module tb_prienc4();
  logic        clk, reset;
  logic [3:0]  req;
  logic [1:0]  idx, idx_exp;
  logic        valid, valid_exp;
  logic [31:0] vectornum, errors;
  logic [6:0]  testvectors[0:99];     // 4 + 2 + 1 = 7 bits per line, room to spare

  prienc4 dut(req, idx, valid);

  always begin clk = 1; #5; clk = 0; #5; end

  initial begin
    $readmemb("prienc4.tv", testvectors);
    vectornum = 0; errors = 0;
    reset = 1; #12; reset = 0;        // no checks during the first cycle
  end

  always @(posedge clk) begin         // apply a vector just after the edge
    #1; {req, idx_exp, valid_exp} = testvectors[vectornum];
  end

  always @(negedge clk)               // check in mid-cycle
    if (~reset) begin
      if (idx !== idx_exp || valid !== valid_exp) begin
        $display("Error: req = %b", req);
        $display("  outputs %b %b, expected %b %b", idx, valid, idx_exp, valid_exp);
        errors = errors + 1;
      end
      vectornum = vectornum + 1;
      if (testvectors[vectornum] === 7'bx) begin
        $display("%0d tests completed with %0d errors", vectornum, errors);
        $finish;
      end
    end
endmodule
```

The DUT is combinational, so the clock only paces the test. For a sequential DUT the same bench drives `clk` into the DUT as well. In Verilog-2001, declare the bench's driven signals as `reg` and the DUT outputs as `wire`. Independence matters: generate expected outputs from a separate reference (a different program, as here, or a hand-checked table), never from the design under test.

## 4.9 Review

**Self-check.** Classify each assignment in the `crossing` module of §4.6 as combinational or clocked, and give an input sequence that exercises reset, holding, and advancing.

**Answer.** `state <= ...` inside `always_ff` is clocked (2 flops). The `always_comb` block that computes `nextstate` and the four output `assign`s are combinational. Sequence:

1. Assert reset, so state is GO and green = 1.
2. b = 0 for two edges: **holds** in GO.
3. b = 1 for one edge: **advances** to SLOW, then automatically to WALK on the next edge.
4. Keep b = 1: **holds** in WALK, with walk = 1.
5. b = 0: goes to CLEAR, then GO.
6. Assert reset in the middle of WALK: async reset returns to GO immediately, without waiting for an edge.

Check every output after each edge, sampling just after the edge.

## Common mistakes / exam traps

- **`reg` does not mean register.** In Verilog, `reg` is any signal assigned in an `always` block. Whether it becomes a flop depends on the sensitivity list and the assignments.
- **Blocking `=` in clocked blocks** collapses pipelines and synchronizers (example 4.C). Two clocked blocks with blocking assignments to each other's signals race (example 4.B).
- **Nonblocking `<=` in combinational blocks** reads stale values and needs extra re-evaluations. With an incomplete sensitivity list it gives wrong simulation results that disagree with synthesis.
- **Missing `else` or `default`** in combinational `always` blocks infers latches.
- **Incomplete Verilog sensitivity lists** (`always @(a, b)` when the block also reads c) cause simulation to differ from synthesis. Use `@(*)` or `always_comb`.
- **Multiple drivers.** Assigning the same signal from two blocks gives x in simulation and contention or a synthesis error in hardware. An SV `logic` cannot have two continuous drivers. Use `tri` only for genuine tristate buses.
- **Precedence.** `a == b & c` is `(a == b) & c`, and `a + b << 1` is `(a + b) << 1`. `&` binds tighter than `^`, which binds tighter than `|`.
- **Logical vs bitwise.** `!x` and `~x` differ for multi-bit x. `&&` returns 1 bit.
- **Widths.** Unsized literals are 32 bits, oversize values are truncated, and a mismatched port width only produces a warning.
- **`>>>` is arithmetic only on signed operands.** For unsigned operands it behaves like `>>`.
- **Delays and `initial` blocks are ignored by synthesis.** Do not rely on `#` for correct hardware behaviour.
- **Testbenches** that check exactly at a clock edge race with nonblocking updates. Use `!==`, not `!=`, so x outputs are caught.

## Summary / cheat sheet

```text
Combinational    assign y = expr;                   always_comb / always @(*)  with  =
Flop             always_ff @(posedge clk)            q <= d;
Async reset      always_ff @(posedge clk, posedge reset) if (reset) q <= 0; else q <= d;
Sync reset       always_ff @(posedge clk)            if (reset) q <= 0; else q <= d;
Enable           ... else if (en) q <= d;
Latch            always_latch if (clk) q <= d;       (Verilog: always @(clk, d))
Tristate         assign y = en ? a : 'z;   output tri
Mux              assign y = s ? d1 : d0;
Swizzle          {a, b}  {n{x}}  sign-extend {{16{imm[15]}}, imm}
Numbers          N'Bvalue  b o d h  unsized = 32 bits  'x 'z  8'sh..
FSM              state reg (always_ff) + next-state case (always_comb) + outputs (assign)
Parameters       module m #(parameter W = 8) (...);   m #(16) u(...);   generate for
Testbench        initial, #delay, $readmemb, $display, $finish, compare with !==

Rules: clocked → <= in always_ff;  simple comb → assign;
       complex comb → = in always_comb, every output on every path;
       one driver per signal.
Precedence high→low: unary  **  * / %  + -  shifts  relational  == !=  &  ^ ~^  |  &&  ||  ?:
4-valued: 0&x = 0, 1|x = 1, otherwise x/z inputs give x.
```

## Worked examples

Use the [paired experiments](../examples/README.md#sequence) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

## Practice problems

**P1 (expressions).** With `x = 4'b1011`, `y = 4'b0110`, evaluate: (a) `~x & y`, (b) `x ^ y | y`, (c) `|(x & y)`, (d) `{y[2:0], x[3], 2'b01}`, (e) `!y`, (f) `&x`.

**Solution.**

- (a) `~x = 0100`, and `0100 & 0110` = **0100**.
- (b) `^` binds tighter than `|`: `x ^ y = 1101`, then `1101 | 0110` = **1111**.
- (c) `x & y = 0010` and its OR-reduction is **1**.
- (d) `y[2:0] = 110`, `x[3] = 1`, then `01`, giving **6'b110101**.
- (e) y is nonzero, so `!y` = **0**.
- (f) x has a 0 bit, so `&x` = **0**.

**P2 (what hardware?).** What does each block synthesize to?

```systemverilog
always_comb  if (s) y = a; else y = b;          // (a)
always_comb  if (s) y = a;                      // (b)
always_ff @(posedge clk) if (s) y <= a;         // (c)
always_comb  case (sel) 2'b00: y = a; 2'b01: y = b; endcase   // (d)
```

**Solution.**

- (a) A 2:1 mux.
- (b) A **latch** with enable s, because y is not assigned when s = 0.
- (c) An enabled flip-flop (a mux feeding back q), which is fine because it is clocked.
- (d) A latch for sel = 10 and 11. Add `default: y = 'x;` (don't care) or a real value.

**P3 (fix the shift register).** This is meant to be a 3-stage shift register. Trace q2 for d = 1, 0, 1, 1 starting from all zeros, then fix it.

```systemverilog
always_ff @(posedge clk) begin
  q0 = d;  q1 = q0;  q2 = q1;
end
```

**Solution.** Blocking assignments pass the new value straight through, so after each edge q2 equals that edge's d: **1, 0, 1, 1**. It is one flop, not three. Fix: `q0 <= d; q1 <= q0; q2 <= q1;`. Then q2 after the edges is 0, 0, 1, 0, which is d delayed by three edges (the first 1 appears after the third edge).

**P4 (parameterized register).** Write an N-bit register with active-high synchronous reset and enable, defaulting to N = 16.

**Solution.**

```systemverilog
module regen #(parameter N = 16)
              (input  logic         clk, reset, en,
               input  logic [N-1:0] d,
               output logic [N-1:0] q);
  always_ff @(posedge clk)
    if      (reset) q <= '0;
    else if (en)    q <= d;
endmodule
```

`'0` fills all N bits regardless of N. Reset is synchronous because only `clk` is in the sensitivity list, and it has priority because it is tested first.

**P5 (FSM in HDL).** Write SystemVerilog for the Chapter 3 Moore machine (practice problem P4 there) whose output is 1 when the number of 1s seen is a multiple of 3.

**Solution.**

```systemverilog
module mod3(input  logic clk, reset, a,
            output logic y);
  typedef enum logic [1:0] {Z0, Z1, Z2} statetype;
  statetype state, nextstate;
  always_ff @(posedge clk, posedge reset)
    if (reset) state <= Z0;
    else       state <= nextstate;
  always_comb
    case (state)
      Z0:      nextstate = a ? Z1 : Z0;
      Z1:      nextstate = a ? Z2 : Z1;
      Z2:      nextstate = a ? Z0 : Z2;
      default: nextstate = Z0;      // also recovers from unused code 11
    endcase
  assign y = (state == Z0);
endmodule
```

The `default` sends the unused encoding to Z0, so this version is self-correcting, unlike the minimised equations, which kept 11 stuck when a = 0.

**P6 (test vectors).** Write the complete test-vector file for `gt2(input logic [1:0] a, b, output logic gt)`, where gt = (a > b) unsigned, in the format `a_b_gt`. How wide must the testbench's vector array elements be?

**Solution.** The elements are 2 + 2 + 1 = **5 bits** wide. The 16 vectors, generated in Python, are:

```text
00_00_0  00_01_0  00_10_0  00_11_0
01_00_1  01_01_0  01_10_0  01_11_0
10_00_1  10_01_1  10_10_0  10_11_0
11_00_1  11_01_1  11_10_1  11_11_0
```

In the file, put one vector per line. gt is 1 exactly 6 times, which equals C(4,2), the number of ordered pairs with a > b.

**P7 (numbers).** Give the bits and width of: (a) `6'o57`, (b) `8'shF3` (also as a signed decimal), (c) `'hA`, (d) `5'd35`.

**Solution.**

- (a) Octal 5 = 101 and 7 = 111, so **101111** (6 bits, 47).
- (b) **11110011** (8 bits), which as signed is 243 − 256 = **−13**.
- (c) An unsized literal, so **32 bits**: 0…01010.
- (d) 35 = 100011 needs 6 bits, so it is truncated to **00011** (value 3), with a warning at most. A classic silent bug.

**P8 (blocking vs nonblocking trace).** Start with x = 0 and y = 5. Give (x, y) after each of three rising edges for (a) `always_ff @(posedge clk) begin x <= y; y <= x + 1; end` and (b) the same block with `=`.

**Solution.**

- (a) The right-hand sides use old values, so the results are (5, 1), then (1, 6), then (6, 2). This is two cross-coupled registers, with an incrementer on one path.
- (b) y uses the *new* x (which already equals the old y), so the results are (5, 6), then (6, 7), then (7, 8). Effectively x ← old y and y ← old y + 1: y becomes an incrementing counter and x a copy of it, which is a different circuit. It also depends on statement order and breaks rule 1.

(Both traces were modelled in Python.)

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
