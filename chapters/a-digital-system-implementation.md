# Appendix A: Digital System Implementation

*2007 first edition · MIPS track · Independent notes*

## Learning goals

After this appendix you should be able to:

- Choose between discrete 74xx logic, programmable logic (PAL, CPLD, FPGA) and an ASIC for a given volume, speed and budget, and compute the break-even volume between two options.
- Pack a gate-level design into 74xx parts and map a small function onto FPGA lookup tables.
- Read a logic data sheet: tell absolute maximum ratings from recommended operating conditions, and use the DC and AC tables to compute noise margins, fanout, delay and power.
- Check whether two logic families can be connected by computing both noise margins and the input voltage limit.
- Decide when a wire must be treated as a transmission line, compute reflection coefficients and a bounce sequence, and choose a termination.
- Explain packaging, board assembly, decoupling and heat in enough detail to avoid the classic lab failures.

Notation: VDD (or VCC) is the supply, VIH/VIL are the input thresholds a receiver guarantees to recognise, VOH/VOL are the output levels a driver guarantees. Noise margins: NMH = VOH − VIH, NML = VIL − VOL (chapter 1).

## A.1 Implementation choices

A design described in an HDL (chapter 4) can be built in several ways. The main choices, from least to most committed:

| Technology | What is fixed at manufacture | Typical use | Strengths | Weaknesses |
|---|---|---|---|---|
| 74xx discrete logic | each chip's function (a few gates or one block) | teaching labs, glue logic, repairs | cheap per chip, easy to probe, no tools needed | many chips and wires per function, slow, large |
| PAL / CPLD | a programmable AND-OR array with flip-flops | small state machines, address decoders | fast, predictable timing, nonvolatile | limited size |
| FPGA | a large array of programmable logic, routing and memory | prototypes, low-to-medium volume products | reconfigurable, large, no mask cost | higher unit cost, slower and more power-hungry than an ASIC |
| ASIC | the exact transistors and wires of your design | high volume, low power, high speed | lowest unit cost and power, best speed | very high NRE, long turnaround, mistakes cost a new mask set |

The decision is mainly about **volume, speed/power requirements and risk**. Section A.9 turns it into arithmetic.

## A.2 74xx logic

The 74xx family (originally bipolar TTL, now mostly CMOS) packages standard functions in small chips. The part number has three pieces: `74` (commercial temperature range; 54 is military), a **family letter code** that sets the electrical behaviour (LS, HC, HCT, AC, ALS, F, LVC, ...), and a **function number** that sets the logic (00 = quad 2-input NAND). So a 74HC00 and a 74LS00 have the same logic and pinout but different voltage thresholds, drive strength, speed and power. Never select a part by Boolean function alone.

Common parts (function numbers are the same in every family):

| Part | Function | Part | Function |
|---|---|---|---|
| 7400 | four 2-input NAND | 7474 | two D flip-flops with preset and clear |
| 7402 | four 2-input NOR | 74138 | 3:8 decoder (active-low outputs) |
| 7404 | six inverters | 74151 | 8:1 multiplexer |
| 7408 | four 2-input AND | 74157 | four 2:1 multiplexers |
| 7410 | three 3-input NAND | 74161 / 74163 | 4-bit counter (asynchronous / synchronous clear) |
| 7432 | four 2-input OR | 74181 | 4-bit ALU |
| 7486 | four 2-input XOR | 74244 | eight tristate buffers |
| 74377 | eight D flip-flops with enable | 74374 | eight D flip-flops with tristate outputs |

Practical conventions: in a 14-pin dual in-line package (DIP) the notch or dot marks pin 1, pins are numbered counterclockwise seen from the top, and for most 14-pin gate chips pin 14 is VCC and pin 7 is GND. Unused CMOS inputs must be tied to VCC or GND, never left floating (a floating CMOS input can sit near the threshold, draw large current and oscillate).

### Worked example 1: packing a function into chips

Implement F = A̅B + AC.

- **Direct mapping**: one inverter (7404), two AND gates (7408), one OR gate (7432): three chips, mostly unused.
- **NAND–NAND**: an AND-OR (sum of products) equals a NAND-NAND by bubble pushing: F = ((A̅B)' · (AC)')'. The inverter A̅ is also a NAND with both inputs tied to A. Gates needed: NAND(A, A), NAND(A̅, B), NAND(A, C), NAND of those two results = **4 two-input NANDs = exactly one 7400**.
- **Recognise the block**: F is a 2:1 multiplexer with select A (A = 0 gives B, A = 1 gives C), so one quarter of a 74157 also works.

Check by truth table: A=0 → F = B; A=1 → F = C, in all three versions. Chip count drives board area, wiring and cost, so designers convert logic to the gate type that packs best.

## A.3 Programmable hardware

### PROMs and PLAs

A **programmable ROM** used as logic stores the whole truth table: N inputs address 2ᴺ words, so any function of N inputs fits, but the size doubles with every input. A **PLA** (chapter 5) has a programmable AND plane and a programmable OR plane and implements sums of products directly.

### PALs

A **PAL** (programmable array logic) has a programmable AND array feeding **fixed** OR gates, which is faster and cheaper than a PLA. Each output **macrocell** usually adds a flip-flop and a mux to choose a registered or combinational output, plus feedback into the AND array, so small FSMs fit. The widely used 22V10-style part has 10 output macrocells, each with an OR of 8 to 16 product terms. Design rule: count product terms per output after minimisation (chapter 2); if an output needs more terms than its OR gate has, the function does not fit as is.

### CPLDs

A **CPLD** (complex PLD) places several PAL-like blocks on one chip and connects them through a programmable interconnect matrix. CPLDs are typically nonvolatile (EEPROM or flash configuration), work immediately at power-up and have predictable pin-to-pin delays because every path goes through the same structure.

### FPGAs

An **FPGA** (field-programmable gate array) is an array of **configurable logic blocks** (CLBs, also called logic elements) inside a sea of **programmable routing**, surrounded by **I/O blocks**. A logic element contains:

- a **lookup table (LUT)**: a small memory with k address inputs and 2ᵏ configuration bits, which implements *any* function of k inputs (k = 4 in parts of the 2000s, 6 in many later ones);
- a **flip-flop** that can register the LUT output;
- multiplexers and a fast **carry chain** for adders and counters.

Modern FPGAs also contain block RAM, hardware multipliers or DSP blocks, and clock managers (PLL/DLL). Configuration is usually held in SRAM cells and loaded from an external flash memory at power-up (volatile); antifuse (one-time programmable) and flash-based FPGAs also exist.

The tool flow is: HDL → **synthesis** (map to LUTs and flip-flops) → **place and route** (assign logic to physical blocks, choose routing) → **timing analysis** → bitstream. Routing delay is often larger than LUT delay, so timing must be met after place and route, not just in RTL simulation.

### Worked example 2: a 5-input function on 4-input LUTs

A function F(a, b, c, d, e) of five inputs does not fit in one 4-LUT. Use Shannon expansion on e:

```text
F = e̅ · F(a,b,c,d,0) + e · F(a,b,c,d,1)
  = e̅ · F0(a,b,c,d) + e · F1(a,b,c,d)
```

F0 and F1 each fit in a 4-LUT. The final 2:1 mux has three inputs (F0, F1, e) and fits in a third LUT, or in the dedicated mux that most logic blocks provide for exactly this purpose. Cost: **3 LUTs** (or 2 LUTs plus the built-in mux). Each extra input doubles the number of cofactor LUTs, which is why wide functions (e.g. 32-bit comparisons) are built as trees.

## A.4 ASIC design

An **application-specific integrated circuit** is manufactured for one design. Styles, from most to least custom:

- **Full custom**: every transistor drawn by hand (used for memory arrays and the fastest datapaths of microprocessors). Highest performance, largest design effort.
- **Standard cell**: the designer's HDL is synthesised into a netlist of cells from a library (gates, flip-flops, adders) characterised by the foundry; tools place the cells in rows and route the wires. This is the usual ASIC style.
- **Gate array / structured ASIC**: the transistors (or larger logic tiles) are prefabricated on wafers; only the top metal layers are customised for each design. Fewer custom masks mean lower NRE and faster turnaround than standard cell, at some cost in density and speed.

A standard-cell flow: specification → RTL in an HDL → functional verification by simulation → logic synthesis to the cell library → floorplanning, placement, clock-tree synthesis and routing → static timing analysis and power analysis with extracted wire parasitics → physical verification (design-rule check, layout-versus-schematic) → **tape-out** (the mask data goes to the foundry) → fabrication, packaging and test. Manufacturing test needs extra hardware such as scan chains (flip-flops that can be linked into a shift register) so each chip can be tested quickly.

The costs that matter: a **mask set** for an advanced process costs on the order of hundreds of thousands to millions of dollars, engineering and verification cost more, and a bug found after fabrication requires another mask set and months of delay. In exchange the unit cost can be a few dollars and power and speed are far better than an FPGA's.

## A.5 Reading data sheets

A data sheet is the manufacturer's contract. Its usual sections, and how to use each:

1. **Features and description**: one paragraph and a list; confirms the function and family.
2. **Pinout / package drawing**: which pin is which, for each package option.
3. **Function table**: inputs versus outputs, including X (don't care) and Z (high impedance).
4. **Absolute maximum ratings**: limits beyond which the part may be **damaged**. They are not operating conditions; the part is not guaranteed to work anywhere near them.
5. **Recommended operating conditions**: the supply range, input voltage range, temperature range and input rise time within which all the other specifications are guaranteed.
6. **DC electrical characteristics**: VIH, VIL, VOH, VOL (each at a stated load current), input leakage current, supply current.
7. **AC (switching) characteristics**: propagation delays tPLH and tPHL (output low-to-high and high-to-low), transition times, setup and hold times and maximum clock frequency for sequential parts, each at a stated supply voltage, temperature and **load capacitance**.
8. **Typical performance curves**: helpful for intuition, but they show typical parts, not guarantees.

Reading rules: design with the **min** or **max** column, whichever is worse for you; use **typ** only for estimates. Check the test conditions (VCC, temperature range, load current, CL) match your circuit. A number read off a typical curve at one corner cannot replace a guaranteed setup, hold or voltage limit across your operating range.

### Worked example 3: using a data sheet

An illustrative data sheet extract for a 74HC-style quad 2-input NAND (values are representative of the family, for practice only; always use the real part's data sheet):

```text
Absolute maximum:   VCC −0.5 V to +7 V;  output current ±25 mA;  storage −65 to 150 °C
Recommended:        VCC 2.0 to 6.0 V;  VIN 0 to VCC;  TA −40 to +85 °C
DC, VCC = 4.5 V, TA −40..85 °C:
   VIH min 3.15 V          VIL max 1.35 V
   VOH min 4.4 V (IOH = −20 µA)     3.84 V (IOH = −4 mA)
   VOL max 0.1 V (IOL = 20 µA)      0.33 V (IOL = 4 mA)
   input leakage max ±1 µA          input capacitance CI max 10 pF
   static supply current ICC max 20 µA   power-dissipation capacitance CPD 20 pF per gate (typ)
AC, VCC = 4.5 V, CL = 50 pF:
   tPD (A or B to Y): typ 9 ns; max 18 ns (25 °C); max 23 ns (−40..85 °C)
```

Questions and answers:

- **Can the chip run at 7 V?** No. 7 V is an absolute maximum (damage limit); guaranteed operation stops at 6.0 V.
- **Noise margins, gate to gate at 4.5 V, outputs loaded with 4 mA**: NMH = 3.84 − 3.15 = **0.69 V**, NML = 1.35 − 0.33 = **1.02 V**. With light CMOS loads (20 µA) the output levels are 4.4 V and 0.1 V and the margins grow to 1.25 V each.
- **DC fanout**: an input draws at most 1 µA, the output guarantees its levels at 4 mA, so DC fanout is thousands. The real limit is capacitance: five inputs at 10 pF already equal the 50 pF test load; more load makes the edges and delay slower than the table promises.
- **Worst-case delay of three gates in series over the full temperature range**: 3 × 23 = **69 ns** (not 3 × 9 = 27 ns, which is the typical value at room temperature).
- **Dynamic power of one gate switching at 10 MHz into 50 pF**: P = (CPD + CL) · VCC² · f = 70 pF × 4.5² × 10⁷ = **14.2 mW**, against a static 20 µA × 4.5 V = 90 µW for the whole chip. CMOS power is dominated by switching (chapter 1).

## A.6 Logic family boundaries

### The families

- **TTL** (transistor-transistor logic, e.g. 74LS): bipolar transistors, 5 V supply. Inputs are thresholds at about 0.8 V and 2.0 V; a low input *sources* current (about 0.4 mA for LS), so fanout is counted in currents: 8 mA guaranteed IOL / 0.4 mA per input = 20 loads. The output high level is weak (as low as 2.4 V guaranteed).
- **5 V CMOS** (e.g. 74HC): thresholds scale with the supply (roughly 30 % and 70 % of VCC), outputs swing nearly rail to rail, input current is essentially zero, static power is tiny.
- **HCT**: CMOS with TTL-compatible input thresholds (0.8 V / 2.0 V) at 5 V, for mixing with TTL.
- **LVTTL / LVCMOS 3.3 V**: TTL-style thresholds (0.8 V / 2.0 V) on a 3.3 V supply. LVCMOS outputs swing to within about 0.2 V of the rails at light load. Supplies have continued to fall (2.5 V, 1.8 V, 1.2 V and below), with thresholds scaling accordingly.
- Faster specialised signalling (ECL, LVDS and similar differential standards) exists for high-speed links.

Representative worst-case levels used for compatibility checks (check the actual data sheet):

| Family | VDD | VIL | VIH | VOL | VOH |
|---|---|---|---|---|---|
| TTL | 5.0 | 0.8 | 2.0 | 0.4 | 2.4 |
| CMOS (HC) | 5.0 | 1.35 | 3.15 | 0.33 | 3.84 |
| HCT | 5.0 | 0.8 | 2.0 | 0.33 | 3.84 |
| LVTTL | 3.3 | 0.8 | 2.0 | 0.4 | 2.4 |
| LVCMOS (light load) | 3.3 | 0.8 | 2.0 | 0.2 | 3.1 |

### Compatibility check

A driver can feed a receiver only if:

1. NMH = VOH(driver) − VIH(receiver) > 0,
2. NML = VIL(receiver) − VOL(driver) > 0, and
3. the driver's high output does not exceed the receiver's maximum input voltage (typically VDD + 0.5 V for a CMOS input unless it is specified as tolerant of higher voltages).

### Worked example 4: compatibility matrix

Computed in Python from the table above (NMH / NML in volts):

| Driver ↓ / Receiver → | TTL | HC | HCT | LVTTL | LVCMOS |
|---|---|---|---|---|---|
| TTL | +0.40 / +0.40 ok | **−0.75** / +0.95 fail | +0.40 / +0.40 ok | over-voltage | over-voltage |
| HC | +1.84 / +0.47 ok | +0.69 / +1.02 ok | +1.84 / +0.47 ok | over-voltage | over-voltage |
| LVTTL | +0.40 / +0.40 ok | **−0.75** / +0.95 fail | +0.40 / +0.40 ok | +0.40 / +0.40 ok | +0.40 / +0.40 ok |
| LVCMOS | +1.10 / +0.60 ok | **−0.05** / +1.15 fail | +1.10 / +0.60 ok | +1.10 / +0.60 ok | +1.10 / +0.60 ok |

(HCT outputs match HC outputs, so the HCT row equals the HC row.)

Reading the matrix:

- **TTL → 5 V CMOS fails**: a TTL high may be only 2.4 V, but an HC input needs 3.15 V. Fixes: use an HCT receiver, or add a pull-up resistor to 5 V.
- **3.3 V logic → 5 V HC fails** (LVCMOS by only 0.05 V, which is no margin at all). Use an HCT receiver or a level translator.
- **3.3 V logic → TTL or HCT works**: 5 V parts with TTL thresholds accept 3.3 V signals. This is the usual reason HCT parts are chosen.
- **5 V outputs → 3.3 V inputs**: the levels are fine but a 5 V high exceeds the 3.3 V part's maximum input voltage (3.3 + 0.5 = 3.8 V) and may damage it or forward-bias its protection diodes. Use a receiver with **5 V-tolerant inputs** (some 3.3 V families offer them), a dual-supply level translator, or an open-drain output with a pull-up to 3.3 V.

A buffer can therefore need to be a level shifter. Static compatibility is the first check; timing and drive strength come next.

## A.7 Packaging and assembly

### Packages

A die is mounted in a package that connects its pads to pins or balls, protects it and carries heat away:

| Package | Mounting | Lead pitch | Notes |
|---|---|---|---|
| DIP (dual in-line) | through-hole | 2.54 mm (0.1 in) | fits breadboards; large |
| PLCC (plastic leaded chip carrier) | socket or surface | 1.27 mm | J-shaped leads on four sides |
| SOIC / TSSOP | surface mount | 1.27 mm / 0.65 mm | small versions of DIP-style pinouts |
| QFP (quad flat pack) | surface mount | about 0.4–0.8 mm | gull-wing leads on four sides, hundreds of pins |
| BGA (ball grid array) | surface mount | about 0.5–1.27 mm | solder balls under the whole package; most pins, lowest inductance, cannot be probed or hand-soldered easily |

Through-hole leads go through holes in the board; **surface-mount** parts sit on pads on the surface, which allows smaller packages and parts on both sides of the board. Several dies can share one package (a **multichip module**).

### Boards and assembly

- **Breadboards** accept DIP parts and wires for quick experiments, but long wires add capacitance and inductance and contacts can be intermittent; fine for kHz to a few MHz.
- **Wire-wrap** (historical) gave permanent prototypes with point-to-point wiring.
- **Printed circuit boards** (PCBs) are laminated layers of fibreglass (commonly FR4) and copper. Signal **traces** run on some layers; whole layers are usually dedicated to **power and ground planes**, which give low-inductance supply connections and well-defined return paths for signals. **Vias** connect layers. Surface-mount boards are assembled by printing solder paste, placing parts by machine and melting the paste in a **reflow** oven; through-hole parts are often wave-soldered.

### Power distribution, decoupling and ground bounce

When many outputs switch together, the supply current changes quickly and the inductance of the package pins and board connections produces a voltage V = L · di/dt. Example: 4 outputs, each charging 30 pF by 3.3 V in 1 ns, draw about 99 mA each (i = C·ΔV/Δt), 0.4 A in total. If this current ramps in 1 ns through 2 nH of ground pin and board inductance, the chip's internal ground jumps by 2 nH × 0.4 A / 1 ns = **0.8 V** (ground bounce), enough to corrupt quiet inputs referenced to that ground. Remedies: multiple power and ground pins, low-inductance packages (BGA), power planes, and **decoupling capacitors** (for example 0.1 µF next to every chip's supply pins) that supply the fast current locally. The schematic's ground symbol does not eliminate return-path inductance.

### Heat

Power dissipated in the die raises its junction temperature:

```text
TJ = TA + P × θJA
```

where θJA is the junction-to-ambient thermal resistance in °C/W (given in the data sheet for each package; a heat sink or airflow lowers it). Example: 2 W in a package with θJA = 40 °C/W at TA = 50 °C gives TJ = 50 + 80 = **130 °C**, above a typical 125 °C limit; at most (125 − 50)/40 = 1.875 W is allowed without better cooling.

## A.8 Transmission lines

### When does a wire behave as a transmission line?

A signal travels along a wire at a finite speed v = c / √εr, where εr is the relative permittivity of the insulator. For FR4 boards εr ≈ 4, so v ≈ 15 cm/ns and a trace has a delay of about 67 ps per cm. If the wire's flight time td is short compared with the signal's **rise or fall time** tr, the whole wire is at practically the same voltage at every instant and can be treated as a lumped capacitance. If td is a significant fraction of tr, different points of the wire are at different voltages at the same time and the signal arrives as a travelling wave that can **reflect**. A common rule of thumb is to use transmission-line analysis when td exceeds about **tr/4** (more conservative designers use tr/6).

What matters is the **edge rate, not the clock frequency**: a 1 MHz clock with 1 ns edges has the same reflection problems as a 500 MHz clock with 1 ns edges.

Example: a 20 cm trace has td = 20/15 = 1.33 ns. With tr = 1 ns, td > tr/4 = 0.25 ns: transmission line. With tr = 10 ns, the threshold is 2.5 ns, so the same trace behaves as a lumped wire.

### Characteristic impedance

Model a lossless line as a ladder of tiny series inductances L·dx and shunt capacitances C·dx (L and C per unit length). Look into an infinitely long line and call its input impedance Z0. Adding one more section in front of an infinite line does not change it:

```text
Z0 = jωL·dx + (Z0 ∥ 1/(jωC·dx)) = jωL·dx + Z0 / (1 + jωC·dx·Z0)
   ≈ jωL·dx + Z0 (1 − jωC·dx·Z0)        (first order in dx)
⇒ 0 = jωL·dx − jωC·dx·Z0²   ⇒   Z0 = √(L/C)
```

Z0 is a real resistance-like number, independent of frequency for a lossless line, and also v = 1/√(LC). Example: L = 350 nH/m, C = 140 pF/m give Z0 = √2500 = **50 Ω** and v = 1.43 × 10⁸ m/s ≈ 14.3 cm/ns. Board traces are commonly designed for 50–75 Ω by choosing trace width and its distance to the ground plane.

A wave launched into the line sees Z0, not the load: a source with Thevenin voltage VS and output resistance ZS launches an incident step of

```text
V_incident = VS × Z0 / (ZS + Z0)
```

### Reflections

Where the wave meets a load ZL, the total voltage and current must satisfy V = I·ZL. With incident wave Vi and reflected wave Vr: V = Vi + Vr and I = (Vi − Vr)/Z0. Solving gives the **reflection coefficient**

```text
Γ = Vr / Vi = (ZL − Z0) / (ZL + Z0)
```

- **Matched** load, ZL = Z0: Γ = 0, no reflection; the line looks like a resistor Z0.
- **Open** end (ZL → ∞, e.g. a CMOS input): Γ = +1; the voltage at the end doubles momentarily.
- **Short** (ZL = 0): Γ = −1; the end stays at 0 V.
- **Mismatch**: 75 Ω on a 50 Ω line gives Γ = 25/125 = **+0.2**; 25 Ω gives Γ = −25/75 = **−1/3**.

The reflected wave travels back and reflects again at the source with Γ_S = (ZS − Z0)/(ZS + Z0). The voltage at any point is the sum of all waves that have reached it so far; after many round trips it settles to the DC value VS × ZL/(ZS + ZL).

### Worked example 5: bounce sequence at an open load

A 3.3 V CMOS driver with output resistance ZS = 10 Ω drives a 50 Ω trace with td = 1 ns into a CMOS input (treat as open). Computed step by step (and checked in Python):

```text
Γ_S = (10 − 50)/(10 + 50) = −2/3        Γ_L = +1
incident wave = 3.3 × 50/60 = 2.75 V

t = 1 ns: wave 2.75 arrives, reflects +2.75     V_load = 2.75 + 2.75        = 5.50 V
t = 2 ns: 2.75 reaches source, reflects × −2/3 = −1.833 V
t = 3 ns: −1.833 arrives, reflects −1.833       V_load = 5.50 − 3.667       = 1.833 V
t = 5 ns: next wave +1.222, doubled             V_load = 1.833 + 2.444      = 4.278 V
t = 7 ns: next wave −0.815, doubled             V_load                      = 2.648 V
t = 9 ns:                                       V_load                      = 3.735 V
t = 11 ns:                                      V_load                      = 3.010 V  → settles to 3.3 V
```

The receiver sees 5.5 V (above its 3.8 V maximum input, so its protection diodes conduct), then a dip to 1.83 V, which is inside the forbidden zone between VIL = 0.8 V and VIH = 2.0 V: false switching is possible. The ringing lasts several round trips. (Real input diodes clamp the overshoot, but the dip and ringing remain.)

If instead the load were 100 Ω: Γ_L = 50/150 = 1/3; the load sees 3.667 V at 1 ns, 2.852 V at 3 ns, 3.033 V at 5 ns, settling to 3.3 × 100/110 = 3.0 V.

### Termination

Choose resistors so that no reflection occurs (or only one harmless one):

- **Series (source) termination**: add a resistor at the driver so that ZS + R = Z0. The launched wave is VS/2; the open far end doubles it to VS, and the reflection returning to the source is absorbed (Γ_S = 0). The load sees a clean step to the full voltage after td. No DC power is wasted, but points along the line sit at VS/2 for a while, so it suits point-to-point links with the receiver at the far end, not multidrop buses. Example: driver ZS = 18 Ω on a 65 Ω trace needs R = 47 Ω.
- **Parallel termination**: a resistor RT = Z0 at the load (to ground, to a termination voltage, or as a Thevenin pair to VDD and GND). No reflection, works for multidrop, but draws DC current: 3.3 V across 50 Ω is 66 mA and 0.218 W per line whenever the line is high.
- **AC termination**: RT in series with a capacitor at the load; matched for edges, no DC current, at the cost of slower settling.

Long lines also lose energy in the conductor and dielectric (lossy lines), which rounds the edges; this is the next level of detail beyond this appendix.

## A.9 Economics

The total cost of building N units with a given technology is

```text
total cost(N) = NRE + N × unit cost        cost per unit = NRE/N + unit cost
```

- **NRE** (non-recurring engineering): design and verification labour, CAD tools, masks, prototype runs, test development; paid once.
- **Recurring (unit) cost**: chip, package, test, board, assembly; paid per unit.

Two options A (low NRE, high unit cost, e.g. FPGA) and B (high NRE, low unit cost, e.g. ASIC) cost the same at the **break-even volume**

```text
NRE_A + N·u_A = NRE_B + N·u_B   ⇒   N* = (NRE_B − NRE_A) / (u_A − u_B)
```

Below N* option A is cheaper; above it option B wins.

### Worked example 6: FPGA or ASIC?

FPGA: NRE $30,000 (engineering and tools), unit cost $18. ASIC: NRE $1,200,000 (masks, engineering, verification), unit cost $3.

```text
N* = (1,200,000 − 30,000) / (18 − 3) = 1,170,000 / 15 = 78,000 units

N = 10,000:   FPGA 30,000/10,000 + 18 = $21.00 per unit     ASIC 120 + 3 = $123.00 per unit
N = 78,000:   both $18.38 per unit (total $1,434,000)
N = 500,000:  FPGA $18.06 per unit                         ASIC 2.40 + 3 = $5.40 per unit
```

Other factors shift the answer: time to market (an FPGA ships months earlier; late products lose sales), the risk and cost of a mask re-spin, the ability to fix bugs in the field by reprogramming, and power or speed requirements that only an ASIC can meet. A higher FPGA unit price can still win at low volume when the custom manufacturing fixed cost would not be amortised.

## Common mistakes / exam traps

- Selecting a 74xx part by function number alone: 74HC00 and 74LS00 are logically identical but electrically different.
- Leaving unused CMOS inputs floating.
- Treating absolute maximum ratings as operating limits, or designing with "typ" values instead of the worst-case min/max column.
- Ignoring test conditions: a delay specified at CL = 50 pF and 4.5 V does not hold at 150 pF or 2 V.
- Checking only one noise margin: both NMH and NML must be positive, and the receiver's maximum input voltage must not be exceeded.
- Thinking a low clock frequency means no transmission-line effects: the edge rate decides.
- Sign of Γ: (ZL − Z0)/(ZL + Z0); open end +1, short −1. The incident wave is set by the divider ZS and Z0, not ZS and ZL.
- Forgetting that series termination leaves the middle of the line at half voltage for a round trip, so it does not suit multidrop buses.
- Forgetting the DC power of parallel termination.
- Break-even: dividing by the wrong difference. N* = ΔNRE / Δunit cost, with the differences taken in the same direction.
- Assuming an FPGA's RTL simulation proves timing; only post-place-and-route timing analysis does.

## Summary / cheat sheet

```text
74xx part name: 74 + family letters (LS, HC, HCT, LVC...) + function number (00 = quad NAND)
Programmable logic: PROM (full truth table) < PLA (AND+OR programmable) < PAL (AND programmable, OR fixed)
                    CPLD = many PALs + interconnect (nonvolatile) ; FPGA = LUTs + FFs + routing (+RAM, DSP)
k-input LUT = 2^k configuration bits, any function of k inputs; wider functions by Shannon expansion
ASIC styles: full custom > standard cell > gate array / structured ASIC (fewer custom masks)

Data sheet: absolute max = damage limit; recommended = guaranteed operation; use min/max, check conditions
NMH = VOH − VIH   NML = VIL − VOL   (both > 0, and VOH ≤ receiver's max input voltage)
CMOS dynamic power P = (CPD + CL)·VDD²·f   ; static P = ICC·VDD

Thermal: TJ = TA + P·θJA      Ground bounce: V = L·di/dt ; decouple every chip

Transmission line if td ≳ tr/4 ; FR4 v ≈ 15 cm/ns (≈ 67 ps/cm)
Z0 = √(L/C), v = 1/√(LC) ; V_incident = VS·Z0/(ZS+Z0)
Γ = (ZL − Z0)/(ZL + Z0) : matched 0, open +1, short −1 ; final value VS·ZL/(ZS+ZL)
Series termination ZS + R = Z0 (point-to-point) ; parallel RT = Z0 at load (DC power)

Cost(N) = NRE + N·u ; break-even N* = (NRE_B − NRE_A)/(u_A − u_B)
```

## Worked examples

Use the [paired experiments](../examples/README.md#sequence) and predict the result before running the assertions.

## Practice problems

**1. Chip count.** Implement Y = AB + CD + E using as few 74xx chips as possible, choosing among 7400 (four 2-input NAND), 7404 (six inverters), 7408, 7410 (three 3-input NAND) and 7432.

**Solution.** Bubble-push the AND-OR into NAND-NAND: Y = ((AB)' · (CD)' · E')'. A 7400 supplies (AB)', (CD)' and E' (a NAND with both inputs tied to E), using three of its four gates. One 3-input NAND from a 7410 combines the three terms. **Two chips.** A direct AND-OR version needs a 7408, plus two 2-input ORs from a 7432 (or a 3-input OR, which is not in this list): also two chips here, but the NAND form leaves a spare 2-input NAND and two spare 3-input NANDs for other logic, and the NAND gates are faster in most families.

**2. Mixing 3.3 V and 5 V.** A 3.3 V microcontroller (LVCMOS outputs, VOH = 3.1 V, VOL = 0.2 V) must drive a 5 V 74HC input and must receive a signal from a 5 V 74HC output. Is each direction safe? Propose fixes.

**Solution.** 3.3 V → HC: NMH = 3.1 − 3.15 = −0.05 V: **fails** (no guaranteed high). NML = 1.35 − 0.2 = 1.15 V is fine. Fix: replace the receiver with a 74HCT part (VIH = 2.0 V gives NMH = 1.1 V) or use a level translator. HC → 3.3 V: levels pass (NMH = 3.84 − 2.0 = 1.84 V, NML = 0.8 − 0.33 = 0.47 V), but the HC output can reach nearly 5 V, above the 3.3 V part's maximum input of about 3.8 V: **unsafe** unless the microcontroller pin is specified as 5 V-tolerant. Fix: a 3.3 V buffer with 5 V-tolerant inputs, a dual-supply translator, or an open-drain driver with a pull-up to 3.3 V.

**3. Data sheet arithmetic.** Using the illustrative extract in A.5 at VCC = 4.5 V: (a) what is the worst-case delay through a chain of 4 NAND gates over −40 to 85 °C; (b) the dynamic power of a chip in which all 4 gates switch at 5 MHz, each driving 30 pF; (c) can the part be powered from 6.5 V?

**Solution.** (a) 4 × 23 ns = **92 ns** (the delay was specified at CL = 50 pF; with lighter loads it is shorter, but the guaranteed number is the one to use). (b) Per gate P = (20 + 30) pF × 4.5² × 5 × 10⁶ = 50 × 10⁻¹² × 20.25 × 5 × 10⁶ = 5.06 mW; four gates: **20.3 mW**. (c) **No**: 6.5 V is within the absolute maximum (7 V), so the part may not be damaged, but it is outside the recommended 2.0–6.0 V, so no specification is guaranteed.

**4. Transmission line or not?** A clock trace on FR4 (εr ≈ 4) is 30 cm long; the driver's edges are 2 ns. Should it be treated as a transmission line? What is the longest trace that could be treated as lumped with the tr/4 rule?

**Solution.** v ≈ 15 cm/ns, so td = 30/15 = **2 ns**, equal to tr and far above tr/4 = 0.5 ns: yes, a transmission line. Longest lumped trace: td ≤ 0.5 ns, so length ≤ 0.5 × 15 = **7.5 cm**.

**5. Reflections with mismatched ends.** A 2.5 V source with ZS = 20 Ω drives a 60 Ω line (td = 1 ns) terminated in 100 Ω. Find Γ_S, Γ_L, the incident step, the load voltage at 1 ns and 3 ns, and the final value.

**Solution.** Γ_S = (20 − 60)/80 = **−0.5**; Γ_L = (100 − 60)/160 = **+0.25**. Incident step = 2.5 × 60/80 = **1.875 V**. At 1 ns the load sees 1.875 × (1 + 0.25) = **2.344 V**; the reflected 0.469 V returns, reflects at the source as −0.234 V, and arrives at 3 ns adding −0.234 × 1.25 = −0.293 V: **2.051 V**. Final value = 2.5 × 100/120 = **2.083 V** (the Python bounce model gives 2.344, 2.051, 2.087, 2.083, …).

**6. Choosing a termination.** (a) A driver with 18 Ω output resistance drives a single receiver at the end of a 65 Ω trace. What series resistor matches it, and what voltage does the receiver see? (b) A 32-bit bus on a 3.3 V board uses parallel termination of 50 Ω to ground at each line. Estimate the DC power when half the lines are high.

**Solution.** (a) R = 65 − 18 = **47 Ω**. The launched wave is VDD/2; it doubles at the open receiver to the full VDD after one flight time, and the reflection is absorbed at the matched source. (b) Each high line dissipates 3.3²/50 = 0.218 W (66 mA); 16 high lines: **≈ 3.5 W**, a strong reason to prefer series, Thevenin-to-mid-supply or AC termination when possible.

**7. Three-way economics.** A product can be built with an FPGA (NRE $30k, unit $18), a structured ASIC (NRE $250k, unit $8) or a standard-cell ASIC (NRE $1.2M, unit $3). For which volumes is each the cheapest?

**Solution.** FPGA vs structured: N = (250k − 30k)/(18 − 8) = **22,000**. Structured vs standard cell: N = (1.2M − 250k)/(8 − 3) = **190,000**. The FPGA/standard-cell break-even (78,000) lies between them, so it never decides anything: the structured ASIC is cheaper than both there. Result: FPGA below 22,000 units, structured ASIC from 22,000 to 190,000, standard-cell ASIC above 190,000. Check at 100,000 units: FPGA $18.30, structured $10.50, standard cell $15.00 per unit.

**8. Cooling.** A chip may run with TJ up to 125 °C in a box whose air reaches 70 °C. Its package has θJA = 45 °C/W bare and 20 °C/W with a heat sink. What power is allowed in each case?

**Solution.** P_max = (TJ,max − TA)/θJA: bare (125 − 70)/45 = **1.22 W**; with heat sink (125 − 70)/20 = **2.75 W**.

[Publisher’s first-edition contents](https://www.educate.elsevier.com/book/details/9780123704979)
