import Chip8.Instruction

namespace Chip8

inductive DecodeError where
  | unsupportedNativeCall (word : UInt16)
  | outsideImplementedSlice (word : UInt16)
  deriving DecidableEq

def decode (word : UInt16) : Except DecodeError Instruction :=
  if word = 0x00E0 then
    .ok .clearDisplay
  else if word = 0x00EE then
    .ok .returnFromCall
  else if word.toNat < 0x1000 then
    .error (.unsupportedNativeCall word)
  else
    .error (.outsideImplementedSlice word)

theorem decode_clearDisplay : decode 0x00E0 = .ok .clearDisplay := by
  simp [decode]

theorem decode_returnFromCall : decode 0x00EE = .ok .returnFromCall := by
  simp [decode]

theorem decode_unsupportedNativeCall (word : UInt16)
    (hFamily : word.toNat < 0x1000)
    (hClear : word ≠ 0x00E0) (hReturn : word ≠ 0x00EE) :
    decode word = .error (.unsupportedNativeCall word) := by
  simp [decode, hClear, hReturn, hFamily]

end Chip8
