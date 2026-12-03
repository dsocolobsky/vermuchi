# Implementation plan

This is the project progress record. Review the relevant specification and architecture before starting a milestone. Each milestone ends with a review of behavior, test evidence, proof coverage, and open assumptions. Smaller coherent changes within a milestone can be reviewed as they land. `docs/SPECIFICATION.md` defines the target behavior.

## 0. Repository and Lean setup

- [x] Complete for review.
- **Objective.** Establish a buildable, dependency-free Lake project and agree on the initial technical direction.
- **Dependencies.** Git, Elan, and the pinned Lean and Lake toolchain.
- **Definitions and modules.** `Chip8.Constants.programStart`, public `Chip8` module, test driver, and project documentation.
- **Tests.** Compile the library and run a smoke test through its public import.
- **Verification.** Confirm that Lake checks the library and runs the test executable. Machine theorems belong to later milestones.
- **Lean concepts.** Modules, namespaces, definitions, executable entry points, and Lake targets.
- **Completion.** `lake build` and `lake test` pass, and the draft specifications, architecture, and open decisions are ready for review.

## 1. Machine representation and basic invariants

- [x] Implemented. Continued to milestone 2 at the user's direction.
- **Objective.** Define reset state, bounded operands, and the first pure access functions. Add the font as part of reset.
- **Dependencies.** 0.
- **Definitions and modules.** `Chip8.State` with `State`, `Reg`, `Address`, `reset`, register reads and writes, and checked byte reads and writes. Reset initializes the index register, PC, stack, timers, framebuffer, and keypad as well.
- **Tests.** Passing executable checks cover reset fields, representative VIP glyph rows and adjacent zero bytes, reads and writes at both RAM endpoints, rejection of the first invalid address, and preservation of a neighboring register.
- **Verification.** Types enforce register and address bounds and fixed vector dimensions. Lean checks same-index read-after-write and distinct-index preservation for registers and successful RAM writes.
- **Lean concepts.** Structures, `Fin`, `Vector`, `Except`, structure update syntax, and equality rewriting.
- **Completion.** `lake build` and `lake test` pass. Keep `Fin` and `Vector` for review based on the direct vector lemma proofs. Stack capacity, memory spans, and opcode behavior are later milestones.
- **Optional exercise.** Prove that writing one register preserves the value read at a distinct index. Start by unfolding the register accessors and looking for a library lemma about reading a vector after an update.

## 2. Instruction representation and decoding

- [ ] In progress. The `0NNN`, address-literal, and register-and-byte slices are implemented.
- **Completed slice.** The pure `UInt16` decoder recognizes `00E0` and `00EE` as operand-free instructions and reports every other `0NNN` word as an unsupported native call. Higher words return the temporary `outsideImplementedSlice` error. Both errors carry the original word.
- **Slice evidence.** Tests cover both instructions, nearby nonaliases, native-call boundaries, and words outside the slice. Lean checks the two exact decodes and the unsupported result for every word below `0x1000` other than the two exact opcodes. `lake build` and `lake test` pass.
- **Address-literal slice.** Decode `1NNN`, `2NNN`, `ANNN`, and `BNNN` with an `Address` operand. Tests cover each family and both literal endpoints. Lean checks that every `1NNN` word produces a jump with exactly the low 12 bits as its target.
- **Register-and-byte slice.** Decode `3XNN`, `4XNN`, `6XNN`, `7XNN`, and `CXNN` with a `Reg` and a `UInt8`. Tests cover each family and both operand endpoints. Lean checks that every `6XNN` word decodes with the specified register nibble and low byte. `lake build` and `lake test` pass.
- **Objective.** Decode the specified 16-bit instruction set independently of machine state.
- **Dependencies.** 1 for bounded operand types.
- **Definitions and modules.** `Chip8.Instruction.Instruction`, immediate fields, `Chip8.Decode.decode`, and `DecodeError`. Split format families into reviewable slices if needed.
- **Tests.** Table examples per family, boundary operands, malformed suffixes, native calls, and `DXY0`. Add an exhaustive check over all 65,536 words against an independent encoding grammar when complete.
- **Verification.** Prove representative encoding and rejection lemmas, then establish soundness and completeness against a stated instruction grammar. Add round trips only if an encoder earns its place.
- **Lean concepts.** Inductive types, constructor patterns, bit extraction, finite case splits, and decision procedures.
- **Completion.** All rows of the instruction table decode, unsupported forms have explicit errors, and tests and grammar theorems cover the stated scope.

## 3. Register and arithmetic instructions

- [ ] Pending.
- **Objective.** Implement copies, immediates, logic, shifts, and arithmetic.
- **Dependencies.** 1–2.
- **Definitions and modules.** First slice of `Chip8.Execute`, with a common checked fallthrough convention and local helpers for flagged results where useful.
- **Tests.** Wrap at 255, subtraction equality and borrow, both shift sources, old `VF` as either operand, and `VF` as destination.
- **Verification.** Relate results to modular formulas and flags to the old operands. Prove preservation of unrelated registers and fields for representative instructions.
- **Lean concepts.** Coercions, widened arithmetic, modular reasoning, `simp`, and explicit intermediate facts.
- **Completion.** Arithmetic and register behavior is reviewable independently and all flag edge cases are covered.

## 4. Control flow and stack

- [ ] Pending.
- **Objective.** Implement jumps, skips, calls, and returns with one PC convention.
- **Dependencies.** 1–3 for shared state, decoded instructions, and fallthrough.
- **Definitions and modules.** Checked PC assignment plus `push` and `pop` in the state interface. Add control-flow cases to `Chip8.Execute`.
- **Tests.** Taken and untaken skips, odd targets, `BNNN` overflow, nested calls, an empty return, a full stack, and a call whose return address is outside RAM.
- **Verification.** Prove exact PC updates, bounded stack preservation on successful operations, and the call/return identity on the stack and saved PC in the absence of intervening stack changes.
- **Lean concepts.** List cases, natural-number inequalities, and reasoning about `Except` branches.
- **Completion.** Stack and PC edge cases pass and the exact PC convention is used throughout this slice.

## 5. Index register and memory transfers

- [ ] Pending.
- **Objective.** Implement indexing, glyph addresses, BCD, and register dumps and loads.
- **Dependencies.** 1–4 for memory access, instruction cases, and checked PC updates.
- **Definitions and modules.** Checked span access in the state interface and `ANNN`, `FX1E`, `FX29`, `FX33`, `FX55`, and `FX65` cases in `Chip8.Execute`.
- **Tests.** Last legal spans, overflow by one byte, `I` crossing the RAM end after a valid transfer, `I` wrapping at 65536, `X = F`, and BCD inputs 0, 99, 100, and 255.
- **Verification.** Prove span bounds, untouched bytes outside successful store ranges, BCD reconstruction, and correct `I` updates. Check error atomicity through the public operation.
- **Lean concepts.** Structural recursion or folds over a bounded range, induction, and division/remainder facts.
- **Completion.** Both transfer directions and BCD meet the documented boundary and atomicity rules.

## 6. Display and sprite rendering

- [ ] Pending.
- **Objective.** Implement the pure drawing operation and screen clear.
- **Dependencies.** 1, 2, and 5 for state, decoding, and checked sprite reads.
- **Definitions and modules.** `Chip8.Display` with pixel access, sprite rendering, and collision. Connect the pure draw operation to vblank in milestone 7.
- **Tests.** MSB order, wrapped origin, right and bottom clipping, zero-bit transparency, checked sprite bounds, and drawing the same sprite twice.
- **Verification.** Prove XOR at covered pixels, identity at other pixels, the collision condition, and double-draw restoration of the framebuffer under stable inputs.
- **Lean concepts.** Row-major index arithmetic, Boolean algebra, and extensional equality.
- **Completion.** Rendering passes headlessly and its pixel and collision contracts are reviewed before synchronization is wired in.

## 7. Keypad, timers, randomness, and waits

- [ ] Pending.
- **Objective.** Model ordered environment events and interruptible waits explicitly.
- **Dependencies.** 2–4 and 6.
- **Definitions and modules.** `Chip8.Input`, input and wait types, timer update, keypad edge handling, and the input-dependent execution cases, including vblank completion and random-byte consumption.
- **Tests.** Saturating ticks during waits, an already-held key, duplicate edges, press and release ordering, unrelated keys, draw delay, post-vblank CPU progress, and fixed and missing random bytes.
- **Verification.** Prove tick saturation and preservation of unrelated state, the matching-key completion rule, and masking of the supplied random byte. Verify a pending draw commits only on vblank.
- **Lean concepts.** Sum types, exhaustive pattern matching, and induction over event traces.
- **Completion.** Every external input is explicit, the chosen random-byte interface is documented, and waits work without wall-clock dependencies.

## 8. Machine stepping and ROM loading

- [ ] Pending.
- **Objective.** Compose the core functions into normal machine entry points.
- **Dependencies.** 1–7.
- **Definitions and modules.** `Chip8.Step.fetch`, `advance`, and `Chip8.Rom.loadRom`.
- **Tests.** Big-endian fetch, fetch at `0xFFE` and `0xFFF`, self-modifying code, invalid words, maximum-size and oversize ROMs, odd-length ROMs, and CPU attempts while blocked.
- **Verification.** Prove fetch correctness, ROM placement on success, preservation of selected state invariants, and determinism of observable transitions for a fixed event sequence. Show where failures propagate without partial updates.
- **Lean concepts.** Function composition with `Except`, invariants across composition, and trace induction.
- **Completion.** A ROM image can run through the public API, with explicit results for committed, blocked, and failed transitions.

## 9. Headless integration tests

- [ ] Pending.
- **Objective.** Test multi-instruction behavior independently of any frontend.
- **Dependencies.** 8.
- **Definitions and modules.** Fuel-bounded runner in `Chip8.Run`, event scripts, synthetic fixtures, and a headless test harness.
- **Tests.** Synthetic ROMs for calls, loops, self-modification, draw/collision, and key and timer interaction. Compare final state and representative trace entries.
- **Verification.** Show that a run processes at most its budget and agrees with iteration of `advance` under the same input script.
- **Lean concepts.** Recursion on fuel and induction over lists or natural numbers.
- **Completion.** `lake test` runs deterministic program-level tests with helpful failure diagnostics.

## 10. Interactive runtime and frontend

- [ ] Pending.
- **Objective.** Load and run a ROM interactively without moving host responsibilities into the core.
- **Dependencies.** 8–9.
- **Definitions and modules.** Lean runtime entry point, filesystem loading, scheduler, host keypad map, random-byte provider, framebuffer presentation, and sound output as supported by the chosen backend.
- **Tests.** Feed synthetic host timestamps and key events into the scheduler, then manually check ROM loading, rendering, input, and sound on the selected frontend.
- **Verification.** Check or prove pure scheduler ordering properties. Document host assumptions about clock accuracy, input delivery, and audio presentation.
- **Lean concepts.** `IO` boundaries, effect isolation, and testing pure scheduling policies.
- **Completion.** An interactive ROM can be played with documented controls and diagnostics, and the core still builds and tests without the frontend.

## 11. Compatibility tests

- [ ] Pending.
- **Objective.** Compare the baseline against established ROMs and investigate mismatches.
- **Dependencies.** 9 for headless tests and 10 for interactive checks where required.
- **Definitions and modules.** Test harness adapters and reproducible fixture instructions with upstream versions and licensing information.
- **Tests.** Use the [Timendus test suite](https://github.com/Timendus/chip8-test-suite) for supported splash, opcode, flags, quirks, keypad, and beep checks as applicable. Record ROM version, schedule, baseline expectations, and actual results.
- **Verification.** Treat ROM outcomes as executable conformance evidence. Revisit local theorems if a reviewed semantic correction changes their assumptions.
- **Lean concepts.** Reproducible fixtures and connecting test observations to theorem statements.
- **Completion.** Each applicable suite has a reproducible result and each discrepancy has a documented disposition. Review whether a second dialect is warranted.

## 12. Higher-level verification and refinement

- [ ] Pending.
- **Objective.** Strengthen system properties and evaluate an independent declarative semantics.
- **Dependencies.** 8–11 and reviewed local proofs from their preceding milestones.
- **Definitions and modules.** `Chip8.Semantics` and `Chip8.Refinement` if a pilot merits them. Start with one instruction family and an explicit abstraction relation.
- **Tests.** Exercise representative traces against both interpretations when the reference is executable. Retain boundary and ROM regression coverage.
- **Verification.** Relate successful executable transitions to independent semantic rules. Prove selected error and trace properties with explicit assumptions. Document supported rules and remaining gaps.
- **Lean concepts.** Inductive relations, rule inversion, simulation, and compositional proofs.
- **Completion.** Review the pilot theorem, the reference relation's independence, and the costs of extending it before extending verification to more families.
