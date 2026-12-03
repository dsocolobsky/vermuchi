import Chip8

open Chip8

/-- Fail the test run with the given description when a check is false. -/
private def check (description : String) (condition : Bool) : IO Unit := do
  unless condition do
    throw (IO.userError description)


def main : IO Unit := do
  unless Chip8.programStart == 0x200 do
    throw (IO.userError "expected the ROM entry point to be 0x200")
  IO.println "CHIP-8 scaffold smoke test passed"

  let cases : List (UInt16 × Except DecodeError Instruction) := [
    (0x00E0, .ok .clearDisplay),
    (0x00EE, .ok .returnFromCall),
    (0x0000, .error (.unsupportedNativeCall 0x0000)),
    (0x00E1, .error (.unsupportedNativeCall 0x00E1)),
    (0x01E0, .error (.unsupportedNativeCall 0x01E0)),
    (0x0FFF, .error (.unsupportedNativeCall 0x0FFF)),
    (0x1000, .error (.outsideImplementedSlice 0x1000)),
    (0xFFFF, .error (.outsideImplementedSlice 0xFFFF))
  ]
  for (word, expected) in cases do
    let resultMatches := match decode word, expected with
      | .ok actual, .ok wanted => decide (actual = wanted)
      | .error actual, .error wanted => decide (actual = wanted)
      | _, _ => false
    check s!"Unexpected decode result for word {word.toNat} (decimal)" resultMatches
  IO.println "CHIP-8 0NNN decoder tests passed"
