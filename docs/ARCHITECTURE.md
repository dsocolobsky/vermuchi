# Proposed architecture

## The pure core and its caller

The machine is a transition system over immutable state. A possible public interface is sketched below. The types and names are proposals for the relevant milestones.

```lean
decode  : UInt16 → Except DecodeError Instruction
execute : State → Instruction → Option UInt8 → Except StepError Transition
advance : State → Input → Except StepError Transition
loadRom : ByteArray → Except RomError State
```

`advance` handles one input at a time. A CPU attempt fetches and decodes before calling `execute`, or reports that an existing wait is blocked. Other inputs are key edges, a timer tick, and vblank. These are processed even while the CPU waits. A waiting instruction can complete on the matching event without another fetch. Store its validated continuation in the wait state so retries leave the instruction and its operands stable. Use a small inductive type to distinguish ready, waiting for key-down, waiting for key-up, and waiting for vblank. Physical key levels remain part of state for conditional skips.

`Transition` contains the new state and a small status describing whether an instruction committed or the CPU is waiting. Start with the framebuffer and sound level observable from state. The runtime can compare snapshots or present on vblank, so the design can avoid an effect queue. If a host action eventually needs delivery even when successive observable states match, add an explicit effect to the transition at that point. `Except` makes the error case explicit and leaves the caller with its original state on failure.

A single step could also take a batch of key, timer, vblank, and random inputs. That compact call would need an ordering convention for each batch and becomes awkward when the CPU is blocked. Individual events make replay order explicit. A seed in machine state would make the machine self-contained but bind the semantics to a PRNG implementation. An optional byte on CPU attempts keeps `CXNN` easy to test and allows a future driver to request a byte only for that instruction. Settle how the driver obtains that request at the input milestone without duplicating decode logic.

## Machine representations

| Domain | Starting representation | Rationale |
| --- | --- | --- |
| Registers and timers | `UInt8` values, `Vector UInt8 16` register file, `Fin 16` for register operands | Width and storage size follow from types. `Fin` gives a zero-based index with a bound proof. Use wider arithmetic or `.toNat` where a wrapped byte would lose the carry bit. |
| Raw instruction and `I` | `UInt16` | Closely matches the two-byte opcode and the index register's wrap width. Convert to `Nat` before checking address arithmetic for memory spans. |
| Literal address and PC | `Fin 4096` | The bound fits decoded address literals and committed PCs. Calculate fallthrough and branch offsets as `Nat` and check them before constructing the bounded PC. A valid PC can still point to the last byte, so fetch checks both bytes. |
| RAM | `Vector UInt8 4096` | A fixed-size buffer eliminates separate size-preservation lemmas at every update. Validate dynamic spans before reading or writing through bounded indices. |
| Call stack | `List (Fin 4096)` | Head is the top. A list is easy to inspect and reason about. Check the 12-entry bound in `push` and prove it separately as an invariant. |
| Framebuffer and keypad | `Vector Bool 2048` and `Vector Bool 16` | The widths are fixed, and pixel and key values are directly readable. Keep the row-major `y * 64 + x` calculation behind pixel access. Use bounded coordinates only at the indexing boundary. |

`UInt8` and `UInt16` express familiar machine operations and use native-width arithmetic. Proofs about mathematical sums and flags usually need conversions or lemmas because native results wrap. `BitVec n` makes widths, slices, and bit equations more uniform and offers proof automation for fixed-width expressions. It is worth comparing in decoder proofs if conversions dominate, while considering executable cost and how readable the resulting lemmas are. `Fin n` suits indexing and checked construction. For addresses, compute offsets in `Nat` because modular `Fin` arithmetic could hide an out-of-range target. Natural-number subtraction saturates, so underflow proofs should use widened byte arithmetic or an explicit modulo formula.

Plain `Array` gives flexible storage and familiar checked lookup. It would move the size invariant into the constructors and preservation theorems. A `Vector` uses an underlying array with a size witness, so fixed-size access and updates carry more local proof obligations but give clients the size guarantee. Both can benefit from Lean's array updates when storage is uniquely owned. `ByteArray` is a natural compact container at the ROM boundary and remains a candidate for RAM if profiling warrants it. Keep display pixels unpacked until a working frontend gives a reason to pack rows into words. Measure before changing any representation for speed.

Milestone 1 uses bounded register operands directly in the register accessors. Checked byte access takes a `Nat` address and uses the successful bounds test as the vector indexing proof. An invalid address returns `MemoryError.addressOutOfRange` with the original number. Reset builds RAM by concatenating zero padding, the 80-byte VIP font, and trailing zero padding.

## Module boundaries

- `Chip8.Constants` holds shared sizes and addresses as they become necessary. `Chip8.State` owns reset and basic access to registers and memory. A small stack interface can live there until it warrants a module of its own.
- `Chip8.Instruction` defines an inductive type with named constructors and bounded operands. `Chip8.Decode` recognizes raw words and preserves the original word in errors. `Chip8.Execute` uses pattern matching on constructors. Fetch and execution share a single checked convention for PC updates.
- `Chip8.Display` draws sprites into an immutable framebuffer and reports collision. `Chip8.Input` handles key levels, timer ticks, and pending events as needed. `Chip8.Step` connects memory fetch, decode, execution, and events. `Chip8.Rom` loads bytes into reset state in pure code.
- `Chip8.Run` becomes a fuel-bounded, headless driver for synthetic ROMs and scripted inputs. Runtime code reads files, maps host keys, schedules ticks, supplies random bytes, and presents state. Start with a Lean CLI and consider terminal graphics before choosing a GUI backend. Put platform-specific dependencies at that boundary only if justified.

## Verification workflow

The decoder uses the quotient and remainder of the raw word divided by 4096 to get the high nibble and the low 12 bits. Address-literal instructions carry an `Address`. Register operands use `Reg`, and immediate bytes use `UInt8`. Shifts carry X as the destination and Y as the VIP source. A draw carries a `SpriteHeight` in `Fin 15`, where the index is one less than the row count. Decode errors preserve the raw word and distinguish native calls, zero-height draws, and invalid encodings.

`Chip8.Encoding` expresses the baseline instruction table as bit-mask patterns. Lean proves that `decode` and the grammar agree for every word, including all operands and error payloads. The test driver also compares their executable results for all 65,536 words.

Define behavior and invariants, implement a coherent group, test it, prove its observable properties, and review that group before adding the next. Bounded indices and vector dimensions are guarantees from types. Read-after-write, stack capacity preservation, and flag behavior are examples of theorem obligations. Executable tests cover boundary cases, traces, and external ROMs. Host timing, key mapping, and generator behavior require assumptions or separate integration checks. Dialect conformance requires comparing both the documented rules and external test results. Every claim should identify the evidence it relies on.

For execution proofs, use observable inputs and outputs. A carry theorem should relate the final flag to the mathematical sum of the original operands. A draw theorem should relate every pixel to an independent geometric coverage predicate. Combine local facts into step preservation and replay theorems. Later, consider an independent inductive transition relation for a small instruction subset, with an explicit abstraction relation between states. Proving that an implementation refines that relation would establish more than unfolding its definitions. Programs can loop indefinitely, so headless runs use finite fuel and termination of arbitrary ROMs is outside the verification scope.

## Open decisions for review

1. Review the milestone 1 choice of `Fin` and `Vector`. The same-index proof applies `Vector.getElem_set_self` directly. The distinct-index proof uses `Fin.ext` to connect equality of numeric positions with equality of register operands before applying the vector update law. Compare a decoder lemma using `UInt16` with `BitVec 16` in milestone 2 if conversions dominate.
2. Review the checked PC and memory boundary rules, the low-nibble key lookup, and the edge policy for held keys against the intended ROM corpus. The current rules are explicit so tests and proofs can be written against them once agreed.
3. Choose how a CPU attempt requests a random byte and how traces expose pending transitions. Preserve deterministic replay and source bytes only for committed `CXNN` executions.
4. Defer a quirk configuration until compatibility tests identify a second supported dialect. Prefer named, coherent profiles if that happens. Independent switches would increase the number of combinations to test and prove.
5. Choose the interactive backend and CPU budget per frame after the headless harness works. Decide how the runtime measures scheduling accuracy and which integration tests can run without a display or sound device.
6. After local proofs, choose the first refinement slice and its observable state. Arithmetic with register aliasing or sprite drawing with clipping would exercise an independent semantics on a tractable subset.
