# CHIP-8 in Lean 4

An educational CHIP-8 emulator project that pairs executable semantics with progressively checked correctness properties. The target is base CHIP-8 with COSMAC VIP instruction quirks and an explicit virtual-machine model.

## Build and test

Use Elan to select the [Lean 4.36.0 release](https://github.com/leanprover/lean4/releases/tag/v4.36.0) pinned in `lean-toolchain`. Lake ships with Lean. The project uses Lean's bundled libraries and has no external Lake dependencies.

From the repository root, with Elan's launchers on `PATH`, run the following. Elan downloads the pinned toolchain on first use if needed.

```sh
lake build
lake test
```

If Elan is installed in its default location and `lake` is missing from `PATH`, add it for your current shell with `export PATH="$HOME/.elan/bin:$PATH"`.

The test executable starts at `Tests/Main.lean`. Add deterministic checks there or import focused `Tests/` modules and call their checks from `main`. Give failures useful messages and let failures propagate as a nonzero exit. Instruction and ROM tests will run headlessly through pure core functions. Keep proofs next to the relevant semantics or in a focused library module imported by `Chip8.lean`, so `lake build` checks them.

## Status

The scaffold exposes the ROM start address and has one executable smoke test. Emulator behavior and machine-correctness theorems are planned work. See the [milestone checklist](PLAN.md), [proposed architecture](docs/ARCHITECTURE.md), and [dialect and instruction specification](docs/SPECIFICATION.md).
