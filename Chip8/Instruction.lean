import Chip8.State

namespace Chip8

/-- The instruction forms recognized so far, with operands ready for execution. -/
inductive Instruction where
  | clearDisplay
  | returnFromCall
  | jump (target : Address)
  | call (target : Address)
  | setIndex (value : Address)
  | jumpWithV0 (base : Address)
  | skipEqualByte (x : Reg) (immediate : UInt8)
  | skipNotEqualByte (x : Reg) (immediate : UInt8)
  | setByte (x : Reg) (immediate : UInt8)
  | addByte (x : Reg) (immediate : UInt8)
  | randomMasked (x : Reg) (mask : UInt8)
  deriving DecidableEq

end Chip8
