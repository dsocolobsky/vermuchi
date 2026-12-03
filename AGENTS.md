# Project conventions

- Read `PLAN.md` and the relevant sections of `docs/SPECIFICATION.md` and `docs/ARCHITECTURE.md` before making changes. Use `PLAN.md` as the source of truth for progress.
- Work on one milestone or coherent subtask at a time. Explain the approach before substantial implementation, and stop at milestone boundaries for human review unless explicitly instructed to continue. Avoid unrelated refactoring.
- Keep the core pure and immutable, with explicit inputs, total functions, and typed failures. Keep platform IO in the runtime. Separate decoding from execution and pattern-match on decoded instructions.
- Prefer small, descriptive definitions, Lean's standard library, and readable proofs. Introduce dependent types when they make an invariant easier to express and use. Avoid unnecessary monads, typeclasses, macros, and metaprogramming. Justify any new dependency before introducing it.
- For each coherent group, define the intended behavior and invariants, implement, add executable tests, prove meaningful properties, and review. Keep the project compiling and run `lake build` and relevant tests, including `lake test`, after changes.
- Avoid `unsafe`, `partial`, `sorry`, `admit`, and custom axioms in completed code and proofs. Never silently weaken a theorem or change machine semantics to make a proof succeed. Keep the specification, architecture, and plan synchronized.
- Explain unfamiliar Lean constructs when they first appear and connect representation choices to proof obligations. Use comments for semantic choices and proof strategies. Explain the purpose of automation, offer optional exercises, and provide hints when the user takes on a definition or theorem. Preserve the user's correct and maintainable implementations.
- Report incomplete proofs, known limitations, and assumptions about the host. Distinguish guarantees from types, checked theorems, executable tests, and evidence of dialect conformance.
