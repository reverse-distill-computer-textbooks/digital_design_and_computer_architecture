# 3. Sequential Logic Design

*2007 first edition · MIPS track · Independent notes*

## Learning goals

After this chapter you should be able to:

- Explain how a bistable element stores one bit, and analyse SR latches, D latches and D flip-flops, including enabled and resettable variants.
- State the rules for synchronous sequential circuits, say why they make timing analysis tractable, and spot circuits that break them (ring oscillators, races, gated clocks).
- Design a finite state machine end to end: state transition diagram, state and output tables, encoding (binary, one-hot), next-state and output equations, and a circuit, for both Moore and Mealy machines. Factor a large FSM, and recover an FSM from a schematic.
- Derive and apply the setup and hold constraints, with and without clock skew, and compute a maximum clock frequency.
- Explain metastability, compute synchronizer failure probability and MTBF, and size a synchronizer.
- Compute latency and throughput for spatial and temporal (pipelined) parallelism.

Notation used throughout: `~A` is NOT A, `A·B` (or `AB`) is AND, `A + B` is OR, `⊕` is XOR. A prime marks a **next-state** value: `S1'` is the value S1 will take after the next rising clock edge. Times are in picoseconds (ps) unless stated.

## 3.1 History in circuits

A **combinational** circuit's outputs depend only on its present inputs (Chapter 2). A **sequential** circuit's outputs depend on present inputs *and* on past inputs. The circuit summarises the relevant past in its **state**: a set of bits called **state variables**. The state holds exactly what is needed to predict future behaviour. It does not hold the whole history.

### The bistable element

The simplest memory is two inverters in a loop: the output Q of inverter I1 feeds inverter I2, whose output Q̄ ("Q-bar", written `Qb` below) feeds back to I1.

- Suppose Q = 0. Then I2 drives Qb = 1, so I1 drives Q = NOT 1 = 0. This agrees with the assumption, so the state holds.
- Suppose Q = 1. Then Qb = 0, so Q = NOT 0 = 1. This also holds.

There are two stable states, so the loop is **bistable** and stores one bit. N bistable elements give 2ᴺ states. There is also a third, **metastable**, equilibrium where both nodes sit at about VDD/2. Any noise pushes the loop away from it toward 0 or 1 (§3.5). The weakness of the bare loop is that it has **no inputs**. When power comes up it lands in an unpredictable state, and you cannot change it. Latches and flip-flops add inputs that control the state.

## 3.2 Latches and flip-flops

### SR latch

Two cross-coupled NOR gates: `Q = NOR(R, Qb)` and `Qb = NOR(S, Q)`. Recall that a NOR output is 1 only when both inputs are 0.

| S | R | Q (next) | Qb (next) | Name |
|---|---|---|---|---|
| 0 | 0 | Q (previous) | Qb (previous) | hold / memory |
| 1 | 0 | 1 | 0 | set |
| 0 | 1 | 0 | 1 | reset |
| 1 | 1 | 0 | 0 | invalid (Q = Qb) |

Why, case by case:

- **S = 1, R = 0.** S = 1 forces `Qb = NOR(1, Q) = 0`. Then `Q = NOR(0, 0) = 1`. The latch is *set*.
- **S = 0, R = 1.** R = 1 forces `Q = 0`. Then `Qb = NOR(0, 0) = 1`. The latch is *reset*.
- **S = R = 0.** Each NOR acts as an inverter of the other output, which is the bistable loop above. Whatever was stored stays stored.
- **S = R = 1.** Both NOR outputs are forced to 0, so Q and Qb are no longer complements. Worse, if S and R then fall to 0 at the same time, the latch races and may settle either way or go metastable. Designers avoid S = R = 1.

The SR latch's flaw is that it mixes up **what** to store with **when** to store it, and it has the awkward invalid input. (A cross-coupled NAND version, often written S̄R̄, uses active-low inputs and has its invalid case at S̄ = R̄ = 0.)

### D latch

A D latch separates data (D) from timing (CLK). Feed an SR latch with `S = D·CLK` and `R = ~D·CLK`:

- **CLK = 0:** S = R = 0, so the latch holds. It is **opaque**.
- **CLK = 1:** S = D and R = ~D, so Q = D. The latch is **transparent**: Q follows D, after a gate delay.

S and R can never both be 1, so the invalid case is gone. A D latch is **level-sensitive**: it passes data for the whole time CLK is high.

### D flip-flop

A D flip-flop is two D latches in series. The **master** latch L1 is clocked by ~CLK and the **slave** latch L2 by CLK, and N1 is the node between them.

- CLK = 0: the master is transparent (N1 follows D) and the slave is opaque (Q holds).
- CLK = 1: the master is opaque (N1 freezes at the D present just before the rise) and the slave is transparent (Q = N1).

Net effect: **Q takes the value D had at the rising edge of CLK and holds it for a full cycle.** A flip-flop is **edge-triggered**: D matters only near the edge. At no time is there a transparent path from D to Q, which is the key property for building safe loops. ("Flip-flop" or "flop" in these notes always means a positive-edge-triggered D flip-flop.)

### Register

An **N-bit register** is N flip-flops sharing one CLK. All bits update together on the rising edge. Registers hold the state of nearly every synchronous system, for example the MIPS program counter and register file in Chapter 7.

### Enabled flip-flop

Add an input EN: on a rising edge, Q ← D if EN = 1, otherwise Q keeps its value. Build it with a 2:1 multiplexer in front of an ordinary flop: `Dflop = EN ? D : Q`, equivalently `Dflop = EN·D + ~EN·Q`.

Do **not** build it by gating the clock (`CLKflop = CLK·EN`). The AND gate delays that flop's clock relative to every other flop (skew), and if EN changes while CLK is high it creates a false edge. Clock gating is a specialised, power-saving technique that needs careful timing analysis. It is outside the simple synchronous discipline.

### Resettable flip-flop

A RESET input forces Q = 0, giving a known starting state.

- **Synchronous reset:** reset takes effect only at a rising edge. Implementation: `Dflop = D·~RESET` (an AND gate in front of the flop). It is cheap and keeps all state changes on clock edges, but it adds a gate delay to the data path.
- **Asynchronous reset:** Q goes to 0 as soon as RESET is asserted, independent of CLK. This needs extra transistors inside the latches. It works even when the clock is not running, but releasing reset close to a clock edge can cause metastability, so the release is normally synchronised.
- A **settable** flop forces Q = 1 instead. The same synchronous and asynchronous choices apply.

When an exam or a specification says "resettable", check which kind is meant. The two give different waveforms when RESET rises between clock edges.

### Transistor-level idea

Counting gates shows why real libraries do not build latches from NAND/NOR blocks. A gate-built D latch with an inverter (2 transistors), two AND2 gates (NAND + inverter = 6 each) and two NOR2 gates (4 each) uses 2 + 12 + 8 = **22 transistors**. A flip-flop made from two such latches uses about 44.

A compact static CMOS latch is built from **transmission gates** instead. A transmission gate is an nMOS and a pMOS in parallel, driven by complementary clocks, and it passes 0 and 1 well. One common organisation:

1. Input inverter, then a transmission gate T1 that is ON when CLK = 1. This is the transparent path into storage node X.
2. Node X drives the output through an inverter.
3. A feedback inverter and a second transmission gate T2, ON when CLK = 0, close a bistable loop around X while the latch is opaque.

That is about 12 transistors (four inverters plus two transmission gates). The input inverter buffers the data and the output inverter isolates the storage node from output noise. Two such latches with opposite clock phases make a flip-flop of roughly 20–24 transistors. Without T2 and the feedback inverter you get a **dynamic** latch: charge on node X stores the bit, but it leaks away if the clock stops. These counts are for the organisation described here, and real cell libraries vary.

### Worked example 3.A — latch versus flip-flop

CLK has period 4 time slots and is high in slots 0–1, 4–5, 8–9 and 12–13, so rising edges fall at the start of slots 0, 4, 8 and 12. D is constant within each slot. Both elements start with Q = 0 and CLK was low before slot 0. Find Q for a D latch and for a D flip-flop.

```text
slot  :  0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15
CLK   :  1  1  0  0  1  1  0  0  1  1  0  0  1  1  0  0
D     :  1  0  0  1  1  1  0  0  0  1  1  0  1  0  1  1
latch :  1  0  0  0  1  1  1  1  0  1  1  1  1  0  0  0
flop  :  1  1  1  1  1  1  1  1  0  0  0  0  1  1  1  1
```

**Reasoning.** The latch copies D whenever CLK = 1 and freezes on the last value seen before CLK fell. For example, in slots 2–3 it holds the 0 from slot 1, even though D becomes 1 in slot 3. The flop samples D only at the rising edges: D = 1, 1, 0, 1 at slots 0, 4, 8 and 12, and Q holds each value for four slots. **Check:** the D changes in slots 1, 9 and 13 (CLK high, not at an edge) appear on the latch output but not on the flop output. That is the transparent-versus-edge difference. (This trace was checked with a short Python simulation.)

## 3.3 Synchronous discipline

### Circuits that misbehave

**Ring oscillator.** Connect an odd number N of inverters in a loop. No stable state exists, because the signal comes back inverted. The output toggles with period `T = 2·N·tpd`, since a transition must travel around the loop twice to return the output to its starting value. Example: 5 inverters with tpd = 60 ps give T = 2·5·60 = 600 ps, so f ≈ 1.67 GHz. The frequency depends on manufacturing, voltage and temperature. Ring oscillators are useful as on-chip process monitors, but a loop like this in ordinary logic is a bug.

**Race condition.** Try building a "latch" from gates as `Q = CLK·D + ~CLK·Qprev`, with Q fed back as Qprev and ~CLK made by an inverter. The truth table is correct, but suppose CLK falls from 1 to 0 while D = Q = 1:

1. The term CLK·D falls to 0 after one AND delay.
2. The term ~CLK·Qprev rises to 1 only after the inverter delay plus an AND delay.
3. If the inverter is slow, both terms are briefly 0. Q glitches to 0, the glitch feeds back, and the hold term then holds the wrong value, 0, for good.

Whether it works depends on which path wins, which is a **race**. Such circuits can pass simulation and fail on silicon, or fail only at some temperatures.

Both problems come from **cyclic paths with no register in them**. The output feeds back to the input through combinational logic only.

### Rules for synchronous sequential circuits

A circuit is a **synchronous sequential circuit** if:

1. every element is either a register (edge-triggered flip-flops) or a combinational circuit;
2. at least one element is a register;
3. all registers receive the **same clock** signal;
4. **every cyclic path contains at least one register.**

**Why these rules work.** A register breaks every loop, so between clock edges each register output is a constant and the logic between registers is acyclic, ordinary combinational logic. Timing analysis becomes: does every register-to-register path settle within one clock period, and does it not change too soon after the edge (§3.5)? The state changes only at clock edges, so you reason about one cycle at a time instead of about every possible gate delay.

Consequences and classification:

- A latch is neither a register nor combinational, so circuits built from latches do not satisfy these rules. They can work (two-phase latch design), but need a different, harder analysis.
- A flop clocked by `CLK·EN`, or by another flop's output (a "ripple" clock), breaks rule 3.
- **Asynchronous circuits** (no clock) are legal hardware but much harder to design and verify. They appear in specialised places such as synchronizer and arbiter design.
- **Clock domain crossing (CDC):** a signal from a block on a different, unrelated clock is asynchronous to this block. It must enter through a synchronizer (§3.5). A multi-bit bus needs a handshake or FIFO, because synchronising each bit separately can capture a mixture of old and new bits.

## 3.4 Finite state machines

A **finite state machine (FSM)** is a synchronous sequential circuit with k state bits (so at most 2ᵏ states), m inputs and n outputs, made of:

- a **state register** that holds the current state S;
- **next-state logic** that computes S' from the current state and the inputs (combinational);
- **output logic** that computes the outputs (combinational).

On each rising edge, S ← S'.

| | **Moore machine** | **Mealy machine** |
|---|---|---|
| Outputs depend on | current state only | current state **and** current inputs |
| Diagram labels | outputs written inside the state circles | outputs written on the arcs: `input / output` |
| Output timing | changes only after a clock edge, so it is glitch-free when the state bits change cleanly | can react in the same cycle the input arrives, and passes input glitches through |
| State count | often more states | often fewer states |

### Design procedure

1. Identify inputs and outputs, and what "reset" means.
2. Sketch the **state transition diagram**: every state has an exit for every input combination, and the reset state is marked.
3. Write the **state transition table** (current state + inputs → next state) and the **output table**.
4. Choose a **state encoding** (binary, one-hot or Gray) and rewrite the tables in bits.
5. Derive **Boolean equations** for each next-state bit and each output (Chapter 2: SOP, K-maps, don't cares for unused codes).
6. Draw the **schematic**: state register, next-state logic and output logic. Check it by tracing an input sequence.

### Worked example 3.B — Moore pedestrian-crossing controller

**Specification.** A road has a car light (green, yellow or red) and a pedestrian WALK lamp. Input B is a request/occupancy sensor: 1 when a pedestrian is waiting at, or still on, the crossing. Behaviour:

- **GO:** cars green. Stay while B = 0. When B = 1, go to SLOW.
- **SLOW:** cars yellow for one cycle, then WALK.
- **WALK:** cars red, WALK lamp on. Stay while B = 1 (someone is still crossing). When B = 0, go to CLEAR.
- **CLEAR:** cars red, WALK off, for one cycle, then GO.
- Reset goes to GO.

In a real controller one "cycle" would be several seconds, produced by a slow clock or a timer. Outputs depend only on the state, so this is a Moore machine.

**Diagram (as a list of arcs):**

```text
GO    --B=0--> GO      GO    --B=1--> SLOW
SLOW  --any--> WALK
WALK  --B=1--> WALK    WALK  --B=0--> CLEAR
CLEAR --any--> GO
Outputs: GO: G   SLOW: Y   WALK: R, W   CLEAR: R
```

**Binary encoding:** GO = 00, SLOW = 01, WALK = 10, CLEAR = 11 (bits S1 S0).

| S1 S0 | B | S1' S0' |
|---|---|---|
| 00 | 0 | 00 |
| 00 | 1 | 01 |
| 01 | 0 | 10 |
| 01 | 1 | 10 |
| 10 | 0 | 11 |
| 10 | 1 | 10 |
| 11 | 0 | 00 |
| 11 | 1 | 00 |

**Next-state equations.**

- S1' is 1 exactly in rows 01x and 10x, so `S1' = ~S1·S0 + S1·~S0 = S1 ⊕ S0`.
- S0' is 1 in rows (00, B = 1) and (10, B = 0), so `S0' = ~S1·~S0·B + S1·~S0·~B = ~S0·(S1 ⊕ B)`.

**Output equations** (from the state alone): `G = ~S1·~S0`, `Y = ~S1·S0`, `R = S1`, `W = S1·~S0`.

**Circuit:** two flops with reset to 00, one XOR for S1', one XOR plus an AND for S0', and a small 2:4 decoder for the outputs.

**One-hot encoding** uses one flop per state and resets to GO = 0001 (in the order CLEAR, WALK, SLOW, GO). Read each state's next-state equation straight off the diagram's incoming arcs:

```text
GO'    = GO·~B + CLEAR
SLOW'  = GO·B
WALK'  = SLOW + WALK·B
CLEAR' = WALK·~B
G = GO   Y = SLOW   R = WALK + CLEAR   W = WALK
```

Four flops instead of two, but each equation is tiny and the outputs need no decoding.

**Check by trace** (B sampled each cycle, starting from reset):

```text
cycle :   0     1     2     3     4     5     6     7     8
state :  GO    GO   SLOW  WALK CLEAR   GO   SLOW  WALK CLEAR
B     :   0     1     0     0     1     1     0     0     0
light :   G     G     Y    R+W    R     G     Y    R+W    R
```

In cycle 4, B = 1 is ignored because CLEAR always goes to GO. The request is still present in cycle 5 and is served then. Both encodings were checked against the table in Python, for every state and input.

### Worked example 3.C — Mealy detector for the sequence 1101

**Specification.** Input A arrives one bit per cycle. Output Y = 1 in the cycle in which the most recent four inputs are 1, 1, 0, 1. Overlaps count: in 1101101 the pattern ends twice.

**States** record the longest suffix of the input so far that is also a prefix of 1101:

- S0: no useful prefix.
- S1: seen "1".
- S2: seen "11".
- S3: seen "110".

**Transitions.** The trick is the "fall-back" on a mismatch: find the longest suffix of (history + new bit) that is a prefix of 1101.

| State | A = 0 | A = 1 |
|---|---|---|
| S0 | S0 / 0 | S1 / 0 |
| S1 ("1") | S0 / 0 ("10" matches nothing) | S2 / 0 |
| S2 ("11") | S3 / 0 | S2 / 0 ("111" ends in "11") |
| S3 ("110") | S0 / 0 ("1100" matches nothing) | **S1 / 1** ("1101" found, and its suffix "1" is a prefix) |

**Binary encoding** S0 = 00, S1 = 01, S2 = 10, S3 = 11:

| S1 S0 | A | S1' S0' | Y |
|---|---|---|---|
| 00 | 0 | 00 | 0 |
| 00 | 1 | 01 | 0 |
| 01 | 0 | 00 | 0 |
| 01 | 1 | 10 | 0 |
| 10 | 0 | 11 | 0 |
| 10 | 1 | 10 | 0 |
| 11 | 0 | 00 | 0 |
| 11 | 1 | 01 | 1 |

**Equations** (read the 1s and combine adjacent minterms):

```text
S1' = S1·~S0 + ~S1·S0·A                       (rows 10x and 011)
S0' = ~S1·~S0·A + S1·S0·A + S1·~S0·~A
    = A·~(S1 ⊕ S0) + S1·~S0·~A                (rows 001, 111, 100)
Y   = S1·S0·A
```

Y depends on A, which is what makes this a Mealy machine. One-hot version (states S0..S3 as four flops):

```text
S0' = ~A·(S0 + S1 + S3)   S1' = A·(S0 + S3)   S2' = A·(S1 + S2)   S3' = ~A·S2   Y = A·S3
```

**The Moore equivalent** needs a fifth state S4 meaning "just saw 1101", with output 1. Its transitions are: S3 goes to S4 on A = 1, S4 goes to S2 on A = 1 (the history ends "11") and to S0 on A = 0 (history "11010" ends "010", which matches nothing). Five states need 3 binary state bits.

**Trace check**, input 1 1 0 1 1 0 1 0 1:

```text
cycle       :  0   1   2   3   4   5   6   7   8
A           :  1   1   0   1   1   0   1   0   1
Mealy state : S0  S1  S2  S3  S1  S2  S3  S1  S0
Mealy Y     :  0   0   0   1   0   0   1   0   0
Moore state : S0  S1  S2  S3  S4  S2  S3  S4  S0
Moore Y     :  0   0   0   0   1   0   0   1   0
```

The Mealy output rises *during* cycles 3 and 6, while the final 1 is on the input. The Moore output rises one cycle later, in cycles 4 and 7. Both detect the overlapping second occurrence. Both machines were checked in Python against a brute-force "last four bits == 1101" reference on 2000 random input strings.

### Choosing a state encoding

| Encoding | Flops for N states | Strengths | Weaknesses |
|---|---|---|---|
| Binary | ⌈log₂ N⌉ | fewest flops | next-state and output logic may be larger |
| One-hot | N | next-state logic read straight off the diagram, outputs often a single flop or OR, fast | many flops, and illegal codes (two hot bits) are possible after an upset |
| Gray (adjacent states differ in one bit) | ⌈log₂ N⌉ | small logic for counting-like sequences | only helps when transitions follow a sequence |

Unused binary codes are **don't cares** in the K-maps, but check where the machine goes if it ever lands in one. A machine that returns to a legal state is **self-correcting**. Output encoding is a separate choice: for example, the light could be encoded as 2 bits instead of three one-hot lamps.

### Factoring state machines

**Factoring** splits one complex FSM into several simpler FSMs that exchange signals. The number of states in the combined (product) machine can be as large as the *product* of the component state counts, while the factored design costs only the *sum* of their flops and is far easier to understand and modify.

**Example (companion).** Add a **service mode** to the crossing controller of example 3.B. A pushbutton pulse T toggles between NORMAL and SERVICE. In SERVICE the car light flashes yellow (on, off, on, …) and WALK stays off. On leaving SERVICE the controller restarts at GO. Factor it into three small machines:

- **Mode FSM** (1 flop M): `M' = M ⊕ T`.
- **Light FSM**: the 4-state machine of 3.B, with a synchronous reset driven by M'. Whenever the next mode is SERVICE, it is forced to GO.
- **Flasher** (1 flop F): `F' = M'·~F`. It toggles while in service and clears in normal mode.
- **Outputs:** `G = ~M·GO`, `Y = M ? F : SLOW`, `R = ~M·(WALK + CLEAR)`, `W = ~M·WALK`.

Total: 4 flops, and each machine is trivial. A monolithic machine needs the 6 reachable combinations as states: NORMAL with each of the 4 light states, plus SERVICE-flash-on and SERVICE-flash-off. Its diagram has arcs depending on both B and T from every state, which is much harder to get right. (Reachability of exactly 6 combined states was checked in Python.)

### Worked example 3.D — deriving an FSM from a schematic

You are given a circuit with two flops S1 and S0 (reset to 00), input A, output Y, and these gate equations:

```text
S1' = A·(S1 + S0)        S0' = A·~S1·~S0        Y = S1
```

**Step 1: identify the type.** Y depends only on the state, so this is a Moore machine.

**Step 2: build the next-state table** by evaluating the equations for all 8 combinations:

| S1 S0 | A = 0 | A = 1 | Y |
|---|---|---|---|
| 00 | 00 | 01 | 0 |
| 01 | 00 | 10 | 0 |
| 10 | 00 | 10 | 1 |
| 11 | 00 | 10 | 1 |

**Step 3: find the reachable states.** From reset 00 you reach 01 and 10, and from those only 00, 10 or 01. State 11 is unreachable. If an upset ever puts the machine there, it leaves in one cycle (to 10 or 00), so the machine is self-correcting.

**Step 4: name the states by behaviour.** 00 = "last input was 0" (or reset), 01 = "one 1", 10 = "two or more 1s in a row".

**Step 5: describe the function.** Y = 1 exactly when A was 1 at each of the last two clock edges.

**Check:** simulated against that description on 1000 random sequences in Python, with no mismatch.

## 3.5 Sequential timing

### The dynamic discipline and flop timing parameters

A flop samples D at the rising edge. For a reliable sample, D must be stable from **tsetup** before the edge to **thold** after it. That window is the **aperture time**, `ta = tsetup + thold`. The **dynamic discipline** says the inputs of a synchronous sequential circuit must be stable during the setup-and-hold aperture around every clock edge. It is the time-domain counterpart of the static discipline (logic levels) from Chapter 1.

| Parameter | Meaning |
|---|---|
| tpcq | clock-to-Q **propagation** delay: Q is guaranteed stable by this time after the edge |
| tccq | clock-to-Q **contamination** delay: Q may start to change this soon after the edge |
| tsetup | D must be stable this long **before** the edge |
| thold | D must stay stable this long **after** the edge |

For combinational logic (Chapter 2), **tpd** is the delay of the **longest** (critical) path and **tcd** is the delay of the **shortest** path.

### Setup-time constraint (maximum delay)

Consider a path from register R1, through combinational logic, to register R2, with both registers on the same clock of period Tc.

1. At a rising edge, R1's output Q1 becomes valid at most **tpcq** later.
2. The new value ripples through the logic and reaches D2 at most **tpd** later.
3. It must arrive **tsetup** before the *next* edge, which comes Tc after the first.

```text
tpcq + tpd + tsetup ≤ Tc          ⇒  tpd ≤ Tc − (tpcq + tsetup)
```

`tpcq + tsetup` is the **sequencing overhead**: time in every cycle that does no useful logic. The largest allowed tpd sets the **maximum clock frequency** `fmax = 1 / Tc,min`. A setup violation is fixed by slowing the clock or shortening the critical path.

### Hold-time constraint (minimum delay)

At the *same* edge that R2 samples D2, R1 launches new data.

1. Q1 can start changing as early as **tccq** after the edge.
2. The change can reach D2 as early as **tccq + tcd** after the edge.
3. D2 must not change until **thold** after the edge.

```text
tccq + tcd ≥ thold                ⇒  tcd ≥ thold − tccq
```

**Tc does not appear.** A hold violation cannot be fixed by slowing the clock: the chip fails at every frequency. It is fixed by adding delay (buffers) to the short path. For two flops wired directly back to back (tcd = 0), the constraint becomes tccq ≥ thold. That is why flip-flops are designed with thold no larger than tccq.

### Worked example 3.E — maximum frequency and hold check

Flops: tpcq = 80, tccq = 50, tsetup = 60, thold = 70. Every gate: tpd = 40, tcd = 25. The longest register-to-register path goes through 5 gates and the shortest through 1 gate.

**Setup.** tpd = 5·40 = 200. `Tc ≥ 80 + 200 + 60 = 340 ps`, so fmax = 1/340 ps ≈ **2.94 GHz**. Overhead = 140/340 ≈ 41% of the cycle.

**Hold.** tcd = 1·25 = 25. Check `50 + 25 = 75 ≥ 70`. The constraint is met, with only **5 ps** of slack.

### Clock skew

**Skew** (tskew) is the largest difference in arrival time of the "same" clock edge at different registers, caused by wire lengths and buffer differences. Treat it as worst case in each direction.

- **Setup worst case:** R2's clock arrives *earlier* than R1's by tskew, which shortens the time available. `tpcq + tpd + tsetup + tskew ≤ Tc`.
- **Hold worst case:** R2's clock arrives *later* than R1's by tskew, so R2 is still sampling after R1 has launched. `tccq + tcd ≥ thold + tskew`.

Skew effectively adds to setup time and to hold time. It costs frequency, and it can create hold failures that no clock frequency fixes.

**Example 3.E continued, with tskew = 30 ps.**

- Setup: `Tc ≥ 340 + 30 = 370 ps`, so fmax ≈ **2.70 GHz**.
- Hold: we need `75 ≥ 70 + 30 = 100`. This **fails by 25 ps**. The largest skew the original circuit tolerates is `tccq + tcd − thold = 5 ps`.
- **Fix:** we need `tcd ≥ thold + tskew − tccq = 100 − 50 = 50 ps` on the short path. Adding one buffer (tcd = 25) makes the shortest path 2 gates, so `50 + 50 = 100 ≥ 100`. The fix is met with zero margin, so add two buffers if you want margin. Buffers on the short path do not lengthen the 5-gate critical path, as long as that path does not go through them.

### Metastability

If D changes inside the aperture, the flop's internal bistable loop can be left near its metastable point. The output may hover between 0 and 1, or take an unbounded time to settle. It **does** eventually resolve to a legal 0 or 1, but you cannot bound how long that takes, and you cannot predict which value it chooses.

**Resolution time.** Near the metastable point, the cross-coupled pair behaves like a linear amplifier with positive feedback: `dv/dt = v/τ`, so `v(t) = v0·e^(t/τ)`, where v0 is the initial imbalance. It resolves when |v| reaches about a logic swing ΔV, which takes `t = τ·ln(ΔV/|v0|)`. So resolution takes longer than t only if `|v0| < ΔV·e^(−t/τ)`, an exponentially shrinking window. With D changing at a random time relative to the clock:

```text
P(tres > t) = (T0 / Tc) · e^(−t/τ)
```

Here T0/Tc is roughly the probability that an asynchronous transition lands near enough to the edge to cause metastability. T0 and τ (the resolution time constant) are properties of the flop, and Tc is the clock period. The exponential is the whole story: every extra τ of waiting divides the failure probability by e.

### Synchronizers and MTBF

A **synchronizer** turns an asynchronous input D into a signal Q that obeys the dynamic discipline with very high probability. The standard circuit is **two flops in series** on the destination clock. The first flop may go metastable. It then has almost a whole cycle, `t = Tc − tsetup`, to resolve before the second flop samples it (ignoring the small tpcq).

```text
P(failure) per input change = (T0 / Tc) · e^(−(Tc − tsetup)/τ)
If the input changes N times per second:
  failures per second = N · P(failure)
  MTBF = 1 / (N · P(failure)) = Tc · e^((Tc − tsetup)/τ) / (N · T0)
```

A synchronizer **cannot make the failure probability zero**. It can only make the mean time between failures (MTBF) astronomically long. It also adds one to two cycles of latency, and it does not keep a multi-bit bus coherent.

### Worked example 3.F — synchronizer MTBF

A 1 GHz system (Tc = 1000 ps) synchronises a signal that changes N = 10⁶ times per second. The flops have tsetup = 100 ps, τ = 50 ps and T0 = 150 ps.

1. Exponent: `(Tc − tsetup)/τ = (1000 − 100)/50 = 18`.
2. `P(failure) = (150/1000) · e^(−18) = 0.15 × 1.523×10⁻⁸ = 2.28×10⁻⁹` per transition.
3. `MTBF = 1 / (10⁶ × 2.28×10⁻⁹) = 1/(2.28×10⁻³) ≈ 438 s ≈ 7.3 minutes`. That is useless for a real product.

**How much resolution time is needed for MTBF = 10 years?** 10 years ≈ 3.156×10⁸ s. Keeping the prefactor T0/Tc = 0.15, solve `e^(t/τ) = MTBF·N·T0/Tc = 3.156×10⁸ × 10⁶ × 0.15 = 4.73×10¹³`. That gives `t = 50 × ln(4.73×10¹³) = 50 × 31.49 ≈ 1574 ps`.

**Options:**

- Clock the synchronizer more slowly. With a two-flop synchronizer on its own clock, a bisection in Python gives Tc ≈ 1.65 ns, about 606 MHz (Tc also appears in the prefactor, so this is not just 1574 + 100).
- Add a third flop, giving roughly another cycle of resolution time and pushing the MTBF to the order of a thousand years or more.
- Choose flops with a smaller τ.

Each extra 50 ps (one τ) multiplies the MTBF by e ≈ 2.72.

## 3.6 Parallelism

Definitions:

- A **token** is one group of inputs processed to produce one group of outputs.
- **Latency** is the time for one token to pass from start to end.
- **Throughput** is the number of tokens completed per unit time.

Parallelism raises throughput and usually does not reduce latency.

- **Spatial parallelism** uses M copies of the hardware working on different tokens at the same time. Throughput is M/latency, latency is unchanged, and area is about M times larger.
- **Temporal parallelism (pipelining)** splits the task into N stages separated by registers. All stages work on different tokens at the same time:

```text
Tc         = (longest stage logic delay) + tpcq + tsetup
throughput = 1 / Tc
latency    = N · Tc
```

Ideally N stages give N times the throughput. In practice the gain is less, because (a) stages are rarely balanced, so the slowest stage sets Tc, and (b) each stage pays the sequencing overhead. Latency grows. Pipelining also only helps when tokens are independent. When one token needs a result from the previous one, you get hazards, the subject of the MIPS pipeline in Chapter 7.

### Worked example 3.G — where to put pipeline registers

A datapath is four combinational blocks in series: A = 250, B = 350, C = 200, D = 300 ps (total 1100 ps). Each register adds tpcq + tsetup = 100 ps. Registers are only allowed between blocks.

| Design | Stage delays (ps) | Tc (ps) | Latency (ps) | Throughput |
|---|---|---|---|---|
| Unpipelined | 1100 | 1100 + 100 = 1200 | 1200 | 0.833 G tokens/s |
| 2 stages, cut after B | 600 \| 500 | 700 | 2 × 700 = 1400 | 1.43 G/s |
| 2 stages, cut after A | 250 \| 850 | 950 | 1900 | 1.05 G/s |
| 3 stages, cuts after A and B | 250 \| 350 \| 500 | 600 | 1800 | 1.67 G/s |
| 4 stages | 250 \| 350 \| 200 \| 300 | 450 | 1800 | 2.22 G/s |
| 2 copies, unpipelined (spatial) | 1100 each | 1200 | 1200 | 2/1.2 ns = 1.67 G/s |

**Observations.**

- The best 2-stage cut is the most balanced one (after B).
- Four stages give a speed-up of only 1200/450 ≈ 2.67, not 4, because block B (350) dominates and every stage pays 100 ps of overhead.
- Latency rises from 1200 to 1800 ps.
- Two unpipelined copies match the 3-stage pipeline's throughput with no latency increase, at twice the area.

All rows were enumerated and checked in Python.

## 3.7 Review

**Self-check.** A register has synchronous reset and enable. Reset is asserted for the first rising edge, then deasserted with EN = 1 for the second edge. What does a testbench that samples Q exactly *at* the second edge see, and why is that unreliable?

**Answer.** After edge 1, Q = 0. At edge 2, Q is about to take the enabled data. In hardware, Q changes tccq to tpcq after the edge. In an HDL simulator, the new value is scheduled as a nonblocking update in the same time step (Chapter 4), so a check at the same instant can see either the old value or the new one. Sample a little after the edge (for example 1 time unit later, or on the falling edge) so you read the settled, updated value. Make the expected value "data" after edge 2, not "0".

## Common mistakes / exam traps

- **Latch vs flip-flop.** A latch is transparent for the whole time CLK is high. A flop captures only at the edge. In waveform questions, mid-phase D changes pass through a latch but not a flop.
- **SR latch S = R = 1.** It does not "set" or "toggle". Both outputs go to 0, and releasing both inputs together is unpredictable.
- **Gated clocks.** An enable belongs in the data path (a mux), not on the clock.
- **Synchronous vs asynchronous reset.** Async reset acts immediately. Sync reset waits for the next edge. Draw them differently.
- **"Every cyclic path contains a register"** is a rule about *registers*. A latch in the loop does not satisfy it.
- **Moore vs Mealy timing.** A Mealy output for the same specification asserts one cycle earlier than the Moore output. Don't shift the Moore trace by mistake.
- **Sequence detectors.** On a mismatch, fall back to the longest suffix that is still a prefix, not always to the start. Forgetting overlaps is the most common error.
- **Binary encoding of N states** needs ⌈log₂ N⌉ flops. Five states need 3, not 2.
- **Hold violations are frequency-independent.** "Slow the clock" fixes setup, never hold. Add delay on the short path instead.
- **Skew** worsens *both* constraints. Add it to tsetup for the setup check and to thold for the hold check.
- **tpd vs tcd.** The setup check uses the longest path with propagation delays. The hold check uses the shortest path with contamination delays. Mixing them up is a classic error.
- **MTBF.** Use t = Tc − tsetup in the exponent, and N in transitions per second. Units must match (all in seconds, or all in ps with N converted accordingly).
- **Pipelining** improves throughput, not latency. Latency = N·Tc, with Tc set by the slowest stage plus overhead.

## Summary / cheat sheet

```text
Element          Behaviour                               Notes
SR latch (NOR)   S=1: Q=1; R=1: Q=0; S=R=0: hold         S=R=1 invalid
D latch          CLK=1: Q=D (transparent); CLK=0: hold   level-sensitive
D flip-flop      Q ← D at rising edge                    two latches, master on ~CLK
Enabled flop     Q ← EN ? D : Q at edge                  mux in front, never gate CLK
Sync reset flop  Q ← RESET ? 0 : D at edge               AND gate in front
Async reset      RESET=1 forces Q=0 at once              extra transistors inside

Synchronous rules: registers + combinational only; ≥1 register; one shared clock;
                   every loop contains a register.

FSM:  S' = f(S, inputs);  Moore Y = g(S);  Mealy Y = g(S, inputs)
      binary: ⌈log2 N⌉ flops;  one-hot: N flops, Si' = OR of incoming arcs

Setup:  Tc ≥ tpcq + tpd + tsetup (+ tskew)
Hold:   tccq + tcd ≥ thold (+ tskew)            independent of Tc
Ring oscillator period: 2·N·tpd (N odd)

Metastability: P(tres > t) = (T0/Tc)·e^(−t/τ)
Synchronizer:  MTBF = Tc·e^((Tc − tsetup)/τ) / (N·T0)

Pipeline: Tc = max stage + tpcq + tsetup; throughput = 1/Tc; latency = stages·Tc
Spatial:  M copies → M × throughput, same latency
```

## Worked examples

Use the [paired experiments](../examples/README.md#sequence) and predict the result before running the assertions.

- [Python source](../examples/python/labs.py)
- [Rust source](../examples/rust/labs.rs)
- [SystemVerilog RTL](../examples/sv/design.sv) and [testbench](../examples/sv/tb.sv)

## Practice problems

**P1 (SR latch).** A NOR SR latch starts with Q = 0. Apply (S, R) = (1,0), (0,0), (0,1), (0,0), (1,0), (0,0), (1,1), letting it settle each time. Give Q and Qb after each step. What happens if the next input is (0,0)?

**Solution.**

```text
(S,R)  : (1,0) (0,0) (0,1) (0,0) (1,0) (0,0) (1,1)
Q, Qb  :  1,0   1,0   0,1   0,1   1,0   1,0   0,0
```

Set, then hold, then reset, then hold, then set, then hold. (1,1) forces both outputs to 0. If both inputs then fall together, the latch races and the result (0 or 1, possibly after a metastable delay) is unpredictable. (Checked by iterating the NOR equations in Python.)

**P2 (synchronous or not?).** Classify each circuit and give the rule it breaks, if any.

- (a) Two registers on CLK with combinational logic between them, and a feedback path from the second register's output back into the logic.
- (b) A NAND gate whose output feeds one of its own inputs through an inverter, with no register.
- (c) A flop whose clock input is `CLK·EN`.
- (d) Two D latches in series on CLK and ~CLK, with combinational logic between them.

**Solution.**

- (a) Synchronous: the loop contains a register and there is one clock.
- (b) Not synchronous: a cyclic path with no register (rules 2 and 4). It is either a latch or an oscillator, depending on the other input.
- (c) Not synchronous: the flop receives a different clock signal from the rest of the system (rule 3). It is a gated clock, with skew and glitch risks.
- (d) Not synchronous by these rules: latches are neither registers nor combinational logic (rule 1). It may work as a two-phase latch design, but needs separate analysis.

**P3 (Gray encoding).** Re-encode the crossing controller of example 3.B with GO = 00, SLOW = 01, WALK = 11, CLEAR = 10. Derive S1' and S0'.

**Solution.** The transitions in the new codes are: 00 → (B ? 01 : 00); 01 → 11; 11 → (B ? 11 : 10); 10 → 00.

- S1' is 1 for next states 11 and 10, which happen exactly when the current state is 01 or 11, so **S1' = S0**.
- S0' is 1 for: (00, B = 1), (01, either B) and (11, B = 1). So `S0' = ~S1·~S0·B + ~S1·S0 + S1·S0·B`. Grouping on a K-map gives `S0' = ~S1·S0 + ~S1·B + S0·B`. The last term is a consensus term that covers 111.

Check row 10: ~S1 = 0 and S0 = 0, so S0' = 0 ✓. Check row 11 with B = 1: S0·B = 1 ✓. The next-state logic is smaller than with binary encoding because the main sequence is Gray-ordered. (Verified exhaustively in Python.)

**P4 (design a Moore FSM).** Input A, one bit per cycle. Output Y = 1 when the number of 1s received since reset is a multiple of 3. Give the states, a binary encoding, and minimised equations, using the unused code as a don't care.

**Solution.** The states are the count mod 3: Z0 (output 1), Z1, Z2, with reset to Z0. A = 1 advances Z0 → Z1 → Z2 → Z0, and A = 0 stays put. Encode Z0 = 00, Z1 = 01, Z2 = 10, with 11 a don't care.

```text
S1 S0 | A=0 | A=1        S1' = S0·A + S1·~A
 00   |  00 |  01        S0' = ~S1·~S0·A + S0·~A
 01   |  01 |  10        Y   = ~S1·~S0
 10   |  10 |  00
```

For S0', the 1-cells are 001 and 010. Using the don't cares 110 and 111, 010 groups with 110 to give S0·~A. Cell 001 has no adjacent 1 or don't care, so it stays as a full minterm. Check from Z1 with A = 1: S1' = 1·1 = 1 and S0' = 0, giving 10 = Z2 ✓. (Verified in Python.) Unused state 11: with A = 0 it goes to 11 (stuck), and with A = 1 it goes to 10. To be safe, map 11 → 00 explicitly or reset the machine.

**P5 (timing with skew).** Flops: tpcq = 70, tccq = 40, tsetup = 50, thold = 45 ps. Logic between two registers: tpd = 380 ps, tcd = 30 ps. (a) Find fmax with no skew. (b) Is hold met? (c) What is the largest skew tolerated without changing the circuit? (d) Find fmax at that skew.

**Solution.**

- (a) Tc ≥ 70 + 380 + 50 = 500 ps, so fmax = **2.0 GHz**.
- (b) 40 + 30 = 70 ≥ 45, so hold is met with 25 ps slack.
- (c) Hold requires 70 ≥ 45 + tskew, so tskew ≤ **25 ps**.
- (d) Tc ≥ 500 + 25 = 525 ps, so fmax ≈ **1.90 GHz**.

**P6 (synchronizer).** A two-flop synchronizer runs at 500 MHz. The flops have tsetup = 100 ps, τ = 80 ps and T0 = 120 ps. The input toggles 5×10⁶ times per second. (a) Find the MTBF. (b) If the synchronizer is clocked at 250 MHz instead, what is the MTBF?

**Solution.**

- (a) Tc = 2000 ps. Exponent = (2000 − 100)/80 = 23.75. P = (120/2000)·e^(−23.75) = 0.06 × 4.85×10⁻¹¹ = 2.91×10⁻¹². MTBF = 1/(5×10⁶ × 2.91×10⁻¹²) ≈ 6.9×10⁴ s ≈ **19 hours**. Not acceptable.
- (b) Tc = 4000 ps. Exponent = 3900/80 = 48.75. P = 0.03 × e^(−48.75) ≈ 2.0×10⁻²³. MTBF ≈ 1/(5×10⁶ × 2.0×10⁻²³) ≈ 9.9×10¹⁵ s ≈ **3×10⁸ years**.

Doubling the resolution time multiplied the MTBF by about e^25. (Numbers computed in Python.)

**P7 (pipelining).** Five blocks in series take 120, 300, 180, 240 and 160 ps. Register overhead is 60 ps. Registers may only go between blocks. Find the best 2-stage and 3-stage designs, with latency and throughput for each, and compare with the unpipelined design.

**Solution.**

- Unpipelined: Tc = 1000 + 60 = 1060 ps, so latency = 1060 ps and throughput ≈ 0.94 G/s.
- 2 stages: try each cut. The most balanced is after block 2, giving 420 | 580, so Tc = 580 + 60 = 640 ps, latency 1280 ps and throughput ≈ 1.56 G/s.
- 3 stages: the best cuts are after blocks 2 and 3, giving 420 | 180 | 400, so Tc = 420 + 60 = 480 ps, latency 1440 ps and throughput ≈ 2.08 G/s.

(Even 5 stages only reach Tc = 360 ps, because the 300 ps block dominates. All splits were enumerated in Python.)

**P8 (enabled and resettable flop).** Write the D-input equation for a flop with synchronous active-high RESET (highest priority) and enable EN. Explain what goes wrong if you instead AND the clock with EN.

**Solution.** `Dflop = ~RESET·(EN·D + ~EN·Q)`. RESET forces 0 at the edge regardless of EN, EN = 1 loads D, and EN = 0 recirculates Q. If you gate the clock instead, the AND gate's delay skews this flop's clock against the others, which risks hold violations on paths into it. If EN changes while CLK is high, the gated clock can produce an extra edge or a runt pulse, and the flop captures at the wrong time. It also breaks rule 3 (one shared clock), so standard timing analysis no longer applies.

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
