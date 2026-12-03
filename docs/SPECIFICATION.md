# CHIP-8 specification

## Baseline

The baseline is base CHIP-8 with COSMAC VIP instruction quirks. This document defines a bytecode virtual machine. The compatibility target is the behavior a CHIP-8 program can observe through the supported instructions. For example, `DXYN` waits for a virtual vblank event, which the host can provide on a 60 Hz schedule. The model abstracts away RCA 1802 execution cycles, memory-mapped interpreter internals, and physical keypad scanning. It defines its own memory map, reset values, input events, and checked error behavior. SCHIP and XO-CHIP extensions are out of scope. [RCA COSMAC VIP Instruction Manual, section III and appendix C](https://bitsavers.computerhistory.org/components/rca/cosmac/COSMAC_VIP_Instruction_Manual_1978.pdf) · [Annotated original interpreter disassembly](https://www.laurencescotford.net/wp-content/uploads/2020/07/CHIP-8-Interpreter-Disassembly.pdf)

## State, memory, and control flow

- RAM contains 4096 byte locations, `0x000` through `0xFFF`. Reset clears RAM, then installs 16 five-byte glyphs for `0` through `F` at `0x050`–`0x09F`. ROM bytes load consecutively from `0x200`, so the limit is 3584 bytes. Reject oversize ROMs before copying. Short, empty, and odd-length byte images are allowed. A ROM can contain arbitrary byte data and can modify RAM, including font and program bytes. Registers, stack and display live outside addressable RAM.
- `V0` through `VF` are 16 byte registers, all initially zero. `VF` is both a regular register and the destination of instruction-specific flags. `I` is a 16-bit index register initially zero. Its arithmetic wraps modulo 65536, while memory accesses check the actual address against the RAM range. [VIP index-register disassembly walkthrough](https://laurencescotford.net/2020/07/19/chip-8-on-the-cosmac-vip-indexing-the-memory/)
- `PC` starts at `0x200`. Fetch reads two consecutive bytes, high byte first. Odd addresses are allowed. A sequential instruction advances by two bytes. A taken skip advances by four, without fetching the skipped instruction. Jumps and returns supply the next `PC` directly. Reject any committed next `PC` outside RAM. `PC = 0xFFF` is in RAM but the next fetch fails because its second byte is missing.
- Calls push `PC + 2` and jump, and returns pop the most recent saved address. The stack starts empty and has room for 12 entries. Reject a call with a full stack or an out-of-range return address and reject a return from an empty stack. [VIP instruction analysis and compatibility notes](https://github.com/chip-8/extensions#chip-8)

Use the original VIP glyph shapes, expanded into one independent five-byte entry per digit in increasing order. For example, the VIP digit `1` uses rows `60 20 20 20 70` in hexadecimal. Each glyph is four pixels wide, with its rows stored top to bottom in the high nibble of each byte. The VIP compressed overlapping glyphs in ROM and used a lookup table. [VIP character set and original glyph data](https://laurencescotford.net/2020/07/19/chip-8-on-the-cosmac-vip-the-character-set/)

## Encoding and instruction behavior

Each row specifies the fixed hex digits and variable fields of a 16-bit opcode. `X` and `Y` are register indices, `N` is a nibble, `NN` is a byte, and `NNN` is a 12-bit literal. Read register operands from the pre-instruction state, including when either operand is `VF`. Unmentioned fields stay as they were, apart from normal control flow. For operations with both a result and a flag, write the result first and the flag last, so the flag wins when `X = F`. Byte results wrap modulo 256. Subtraction has no borrow when the minuend is greater than or equal to the subtrahend. [VIP instruction index](https://laurencescotford.net/2020/07/25/chip-8-on-the-cosmac-vip-instruction-index/) · [Timendus flags test](https://github.com/Timendus/chip8-test-suite#flags-test)

| Opcode | Operation |
| --- | --- |
| `00E0` | Clear all display pixels. |
| `00EE` | Return via the stack. |
| `1NNN` | Jump to `NNN`. |
| `2NNN` | Call `NNN`. |
| `3XNN` | Skip if `VX = NN`. |
| `4XNN` | Skip if `VX ≠ NN`. |
| `5XY0` | Skip if `VX = VY`. |
| `6XNN` | Set `VX` to `NN`. |
| `7XNN` | Add `NN` to `VX` without a separate flag write. |
| `8XY0` | Copy `VY` into `VX`. |
| `8XY1` | Set `VX` to `VX OR VY` and clear `VF`. |
| `8XY2` | Set `VX` to `VX AND VY` and clear `VF`. |
| `8XY3` | Set `VX` to `VX XOR VY` and clear `VF`. |
| `8XY4` | Add `VX + VY` into `VX` and set `VF` to 1 exactly when the sum is at least 256. |
| `8XY5` | Subtract `VX − VY` into `VX` and set `VF` to 1 exactly when there is no borrow. |
| `8XY6` | Shift `VY` right by one into `VX` and put the old low bit of `VY` in `VF`. |
| `8XY7` | Subtract `VY − VX` into `VX` and set `VF` to 1 exactly when there is no borrow. |
| `8XYE` | Shift `VY` left by one into `VX` and put the old high bit of `VY` in `VF`. |
| `9XY0` | Skip if `VX ≠ VY`. |
| `ANNN` | Set `I` to `NNN`. |
| `BNNN` | Jump to the natural-number sum `NNN + V0`, with the normal target check. |
| `CXNN` | Set `VX` to the supplied random byte AND `NN`. |
| `DXYN`, `N > 0` | Wait for vblank, then draw `N` sprite rows from `I` at `(VX, VY)` and update `VF`. |
| `EX9E` | Skip if the key named by `VX` is down. |
| `EXA1` | Skip if the key named by `VX` is up. |
| `FX07` | Copy the delay timer into `VX`. |
| `FX0A` | Wait for a key press followed by its release, then write that key to `VX`. |
| `FX15` | Set the delay timer to `VX`. |
| `FX18` | Set the sound timer to `VX`. |
| `FX1E` | Add `VX` to `I` modulo 65536 without a flag write. |
| `FX29` | Set `I` to `0x050 + 5 × (VX mod 16)`. |
| `FX33` | Store the decimal hundreds, tens, and ones of `VX` as separate bytes at `I`, `I+1`, and `I+2`. Leave `I` as it was. |
| `FX55` | Store `V0` through `VX` in consecutive bytes from `I`, then add `X+1` to `I`. |
| `FX65` | Load `V0` through `VX` from consecutive bytes from `I`, then add `X+1` to `I`. |

## Display, input, and time

The display is a 64×32 grid of bits with the origin at the top left, initially clear. A sprite byte is an eight-pixel row, most significant bit leftmost. Reduce the start coordinates modulo 64 and 32 once. Clip the portion of the sprite extending past the right or bottom edge. XOR each visible sprite bit into the corresponding pixel. `VF` is 1 exactly when a visible sprite bit clears a previously set pixel, and is 0 otherwise. Validate the whole `N`-byte source range, including clipped rows, before entering a draw wait. A draw commits on the first vblank event after it starts waiting. `PC` stays at the draw instruction until that event, and the CPU can resume within the same frame. `00E0` clears immediately. [VIP sprite routine disassembly walkthrough](https://laurencescotford.net/2020/07/19/chip-8-on-the-cosmac-vip-drawing-sprites/)

The virtual keypad has keys `0` through `F`, all initially up. `EX9E` and `EXA1` use the current level of the key indexed by the low nibble of `VX`. While `FX0A` is pending, the first new down edge selects a key, and its up edge commits the instruction. Keys held at entry must be released and pressed again to be selected. Other events still update the keypad. Duplicate down or up events leave the level as it was and cannot complete a wait. Host order decides the winner for simultaneous presses. This edge policy and omission of the VIP's debounce tone are explicit virtual-machine choices. [VIP keyboard routine disassembly walkthrough](https://laurencescotford.net/2020/07/19/chip-8-on-the-cosmac-vip-keyboard-input/)

The delay and sound timers are bytes, initially zero. Each 60 Hz tick decrements each positive timer by one, with zero saturating. Ticks continue during waits. The virtual sound output is active when the sound timer is positive, including at 1. Tick and vblank are explicit events. The runtime can derive both from the same 60 Hz schedule, with tick delivered first. The CPU rate is independent. `CXNN` consumes one explicit byte when it executes. A runtime supplies bytes from a host generator, and tests can supply a fixed script. Randomness quality and real-time scheduling are host assumptions. [VIP sound routine disassembly walkthrough](https://laurencescotford.net/2020/07/19/chip-8-on-the-cosmac-vip-sound/)

## Compatibility and errors

| Behavior | Baseline | Other interpretations |
| --- | --- | --- |
| Shift source | `VY` | `VX` in SCHIP-style interpreters |
| `FX55`/`FX65` index update | Add `X+1` | Add `X` in CHIP-48 and early SCHIP, leave `I` as it was in SCHIP 1.1 |
| Jump offset | `NNN + V0` | `XNN + VX` in CHIP-48/SCHIP |
| Sprite edges | Wrap the origin, clip the remainder | Wrap every pixel in XO-CHIP |
| Drawing synchronization | Wait for next vblank before drawing | Immediate drawing in many modern interpreters |
| Logic flags | Clear `VF` | Many later interpreters omit the extra flag write |

[CHIP-8 Extensions Reference](https://github.com/chip-8/extensions) · [Timendus quirks test](https://github.com/Timendus/chip8-test-suite#quirks-test)

### Cowgod’s technical reference

Cowgod’s v1.0 reference complements this specification as a guide to opcode syntax and the virtual machine layout. It agrees on 4 KiB of RAM, the usual entry point at `0x200`, sixteen byte registers, a 16-bit `I`, `BNNN` using `V0`, XOR collision detection, and 60 Hz timers. Its sound rule also matches our virtual sound output for every positive timer value. [Cowgod’s Chip-8 Technical Reference v1.0](http://devernay.free.fr/hacks/chip8/C8TECH10.HTM) · [Reference copy](https://tiopez.com/simulation/chip8/docs/cowgod_chip8_ref.pdf)

| Topic | Cowgod v1.0 | This specification |
| --- | --- | --- |
| `8XY6` / `8XYE` | Shift `VX` | Shift `VY` into `VX` |
| `8XY5` / `8XY7` with equal operands | Strict comparison in the prose gives `VF = 0` | No borrow, so `VF = 1` |
| `8XY1` / `8XY2` / `8XY3` | No separate `VF` write described | Clear `VF` after writing the result |
| `FX55` / `FX65` | Post-transfer `I` behavior unspecified | Add `X+1` to `I` |
| `DXYN` | Sprite pixels wrap across edges. Draw synchronization is unspecified. | Wrap the origin, clip overhanging pixels, and wait for vblank. |
| `FX0A` | Completes on a key press | Completes on release of the newly pressed key |
| Stack | 16 entries | 12 entries |
| Native `0NNN` | Describes the native call and notes that modern interpreters ignore it | Return an explicit unsupported-opcode error for native calls |

[Cowgod, sections 2 and 3](https://tiopez.com/simulation/chip8/docs/cowgod_chip8_ref.pdf) · [VIP opcode behavior](https://github.com/chip-8/extensions#chip-8) · [Timendus flags test](https://github.com/Timendus/chip8-test-suite#flags-test)

### Invalid operations

`00E0` and `00EE` take precedence over the historical `0NNN` native-call family. Reject other `0NNN` words as unsupported native calls. Reject `DXY0` as unsupported, including the extended 16×16 drawing interpretation. Reject unmatched encodings, such as `5XY1` and `9XY1`, as invalid opcodes. Other extension words outside the table are rejected by the decoder, and no permissive aliases are recognized.

An invalid fetch, invalid next `PC`, stack overflow or underflow, or out-of-range memory range returns a typed error. Check ranges using ordinary integer bounds before reading or writing any part of a span. A failed transition commits no state changes and emits no effects. Pending key/draw waits are normal transitions. Validate their next `PC` before starting the wait. A CPU attempt while pending stays blocked without fetching another opcode. Missing environmental input for `CXNN` is reported separately from ROM errors. There is no halt instruction in the baseline, so a headless run uses a budget or an explicit harness stopping predicate.
