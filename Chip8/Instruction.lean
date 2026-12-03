namespace Chip8

inductive Instruction where
  | clearDisplay
  | returnFromCall
  deriving DecidableEq

end Chip8
