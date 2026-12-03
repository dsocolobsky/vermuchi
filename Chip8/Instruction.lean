import Chip8.State

namespace Chip8

/-- Sprite heights from one to fifteen. The stored index is one less than the row count. -/
abbrev SpriteHeight := Fin 15

/-- Convert a decoded sprite height to its actual number of rows. -/
def SpriteHeight.rows (height : SpriteHeight) : Nat :=
  height.val + 1

/-- The decoded baseline instruction forms, with operands ready for execution. -/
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
  | skipEqualReg (x y : Reg)
  | skipNotEqualReg (x y : Reg)
  | copyReg (x y : Reg)
  | orReg (x y : Reg)
  | andReg (x y : Reg)
  | xorReg (x y : Reg)
  | addReg (x y : Reg)
  | subtractReg (x y : Reg)
  | shiftRight (destination source : Reg)
  | reverseSubtractReg (x y : Reg)
  | shiftLeft (destination source : Reg)
  | draw (x y : Reg) (height : SpriteHeight)
  | skipKeyDown (x : Reg)
  | skipKeyUp (x : Reg)
  | readDelayTimer (x : Reg)
  | waitForKey (x : Reg)
  | setDelayTimer (x : Reg)
  | setSoundTimer (x : Reg)
  | addToIndex (x : Reg)
  | selectGlyph (x : Reg)
  | storeBcd (x : Reg)
  | storeRegisters (x : Reg)
  | loadRegisters (x : Reg)
  deriving DecidableEq

/-- Decode failures carry the original 16-bit word for diagnostics. -/
inductive DecodeError where
  | unsupportedNativeCall (word : UInt16)
  | invalidOpcode (word : UInt16)
  | unsupportedZeroHeightDraw (word : UInt16)
  deriving DecidableEq

end Chip8
