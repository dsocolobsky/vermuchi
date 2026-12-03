import Chip8
import Chip8.Encoding

open Chip8

/-- Fail the test run with the given description when a check is false. -/
private def check (description : String) (condition : Bool) : IO Unit := do
  unless condition do
    throw (IO.userError description)

/-- Compare full decode results, including operands and the word carried by any error. -/
private def decodeResultEquals (actual expected : Except DecodeError Instruction) : Bool :=
  match actual, expected with
  | .ok a, .ok b => decide (a = b)
  | .error a, .error b => decide (a = b)
  | _, _ => false

/-- Check for the expected RAM byte. A bounds error counts as a failed check. -/
private def byteIs (state : State) (address : Nat) (expected : UInt8) : Bool :=
  match state.readByte address with
  | .ok value => value == expected
  | .error _ => false

/-- Run the core checks through the public CHIP-8 API. -/
def main : IO Unit := do
  check "PC starts at 0x200" (reset.pc.val == programStart && programStart == 0x200)
  check "I starts at zero" (reset.i == 0)
  check "All registers start at zero" (reset.registers.toArray.all (· == 0))
  check "The stack starts empty" reset.stack.isEmpty
  check "Both timers start at zero" (reset.delayTimer == 0 && reset.soundTimer == 0)
  check "The display starts clear" (reset.framebuffer.toArray.all (· == false))
  check "All keys start up" (reset.keypad.toArray.all (· == false))

  check "RAM is zero immediately before the font" (byteIs reset 0x04F 0)
  check "Glyph 0 starts at 0x050" (byteIs reset 0x050 0xF0)
  check "VIP glyph 1 starts with 0x60" (byteIs reset 0x055 0x60)
  check "VIP glyph B has 0x70 in its middle row" (byteIs reset 0x089 0x70)
  check "Glyph F ends at 0x09F" (byteIs reset 0x09F 0x80)
  check "RAM is zero immediately after the font" (byteIs reset 0x0A0 0)
  check "RAM is zero at the ROM entry point" (byteIs reset programStart 0)

  let withNeighbor := reset.writeReg 14 0x42
  let withFlag := withNeighbor.writeReg 15 0xAB
  check "VF can be written as a regular register" (withFlag.readReg 15 == 0xAB)
  check "Writing VF preserves VE" (withFlag.readReg 14 == 0x42)

  check "The first RAM byte starts at zero" (byteIs reset 0x000 0)
  check "The last RAM byte starts at zero" (byteIs reset 0xFFF 0)
  let .ok withFirst := reset.writeByte 0x000 0x12
    | throw (IO.userError "Writing the first RAM byte failed")
  let .ok withLast := withFirst.writeByte 0xFFF 0x34
    | throw (IO.userError "Writing the last RAM byte failed")
  check "The first RAM byte retains its value" (byteIs withLast 0x000 0x12)
  check "The last RAM byte holds its new value" (byteIs withLast 0xFFF 0x34)

  match withLast.readByte 0x1000 with
  | .error error =>
    check "Reading one past RAM reports the original address" (error == .addressOutOfRange 0x1000)
  | .ok _ => throw (IO.userError "Reading one past RAM succeeded")
  match withLast.writeByte 0x1000 0xFF with
  | .error error =>
    check "Writing one past RAM reports the original address"
      (error == .addressOutOfRange 0x1000)
  | .ok _ => throw (IO.userError "Writing one past RAM succeeded")

  IO.println "CHIP-8 reset and access tests passed"

  let cases : List (UInt16 × Except DecodeError Instruction) := [
    (0x00E0, .ok .clearDisplay),
    (0x00EE, .ok .returnFromCall),
    (0x0000, .error (.unsupportedNativeCall 0x0000)),
    (0x00E1, .error (.unsupportedNativeCall 0x00E1)),
    (0x01E0, .error (.unsupportedNativeCall 0x01E0)),
    (0x0FFF, .error (.unsupportedNativeCall 0x0FFF)),
    (0x1000, .ok (.jump 0x000)),
    (0x1FFF, .ok (.jump 0xFFF)),
    (0x2123, .ok (.call 0x123)),
    (0xAABC, .ok (.setIndex 0xABC)),
    (0xBFFF, .ok (.jumpWithV0 0xFFF)),
    (0x3000, .ok (.skipEqualByte 0 0)),
    (0x4F12, .ok (.skipNotEqualByte 15 0x12)),
    (0x6FFF, .ok (.setByte 15 0xFF)),
    (0x735A, .ok (.addByte 3 0x5A)),
    (0xC40F, .ok (.randomMasked 4 0x0F)),
    (0x50F0, .ok (.skipEqualReg 0 15)),
    (0x50F1, .error (.invalidOpcode 0x50F1)),
    (0x8F00, .ok (.copyReg 15 0)),
    (0x8121, .ok (.orReg 1 2)),
    (0x8122, .ok (.andReg 1 2)),
    (0x8123, .ok (.xorReg 1 2)),
    (0x8124, .ok (.addReg 1 2)),
    (0x8125, .ok (.subtractReg 1 2)),
    (0x8F06, .ok (.shiftRight 15 0)),
    (0x8127, .ok (.reverseSubtractReg 1 2)),
    (0x80FE, .ok (.shiftLeft 0 15)),
    (0x8128, .error (.invalidOpcode 0x8128)),
    (0x812F, .error (.invalidOpcode 0x812F)),
    (0x9F00, .ok (.skipNotEqualReg 15 0)),
    (0x9F01, .error (.invalidOpcode 0x9F01)),
    (0xD0F0, .error (.unsupportedZeroHeightDraw 0xD0F0)),
    (0xD0F1, .ok (.draw 0 15 0)),
    (0xDF0F, .ok (.draw 15 0 14)),
    (0xEF9E, .ok (.skipKeyDown 15)),
    (0xE0A1, .ok (.skipKeyUp 0)),
    (0xEF9F, .error (.invalidOpcode 0xEF9F)),
    (0xF007, .ok (.readDelayTimer 0)),
    (0xF10A, .ok (.waitForKey 1)),
    (0xF215, .ok (.setDelayTimer 2)),
    (0xF318, .ok (.setSoundTimer 3)),
    (0xF41E, .ok (.addToIndex 4)),
    (0xF529, .ok (.selectGlyph 5)),
    (0xF633, .ok (.storeBcd 6)),
    (0xF755, .ok (.storeRegisters 7)),
    (0xFF65, .ok (.loadRegisters 15)),
    (0xFFFF, .error (.invalidOpcode 0xFFFF))
  ]
  for (word, expected) in cases do
    check s!"Unexpected decode result for word {word.toNat} (decimal)"
      (decodeResultEquals (decode word) expected)
  for value in [0:65536] do
    let word := UInt16.ofNat value
    check s!"Decoder disagrees with encoding grammar at word {value} (decimal)"
      (decodeResultEquals (decode word) (encodingGrammar word))
  IO.println "CHIP-8 decoder tests passed for all 65,536 words"
