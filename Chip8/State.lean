import Chip8.Constants

namespace Chip8

abbrev Reg := Fin 16
abbrev Address := Fin 4096

structure State where
  registers : Vector UInt8 16
  ram : Vector UInt8 4096
  i : UInt16
  pc : Address
  stack : List Address
  delayTimer : UInt8
  soundTimer : UInt8
  framebuffer : Vector Bool (64 * 32)
  keypad : Vector Bool 16

/-- Original VIP ROM glyphs in digit order, with one byte per row. -/
private def font : Vector UInt8 80 := #v[
  0xF0, 0x90, 0x90, 0x90, 0xF0, -- 0
  0x60, 0x20, 0x20, 0x20, 0x70, -- 1
  0xF0, 0x10, 0xF0, 0x80, 0xF0, -- 2
  0xF0, 0x10, 0xF0, 0x10, 0xF0, -- 3
  0xA0, 0xA0, 0xF0, 0x20, 0x20, -- 4
  0xF0, 0x80, 0xF0, 0x10, 0xF0, -- 5
  0xF0, 0x80, 0xF0, 0x90, 0xF0, -- 6
  0xF0, 0x10, 0x10, 0x10, 0x10, -- 7
  0xF0, 0x90, 0xF0, 0x90, 0xF0, -- 8
  0xF0, 0x90, 0xF0, 0x10, 0xF0, -- 9
  0xF0, 0x90, 0xF0, 0x90, 0x90, -- A
  0xF0, 0x50, 0x70, 0x50, 0xF0, -- B
  0xF0, 0x80, 0x80, 0x80, 0xF0, -- C
  0xF0, 0x50, 0x50, 0x50, 0xF0, -- D
  0xF0, 0x80, 0xF0, 0x80, 0xF0, -- E
  0xF0, 0x80, 0xF0, 0x80, 0x80  -- F
]

/-- Initial state before loading a ROM. The PC starts at `0x200`, and RAM is zero except for the VIP font. -/
def reset : State where
  registers := Vector.replicate 16 0
  ram := (Vector.replicate fontStart (0 : UInt8) ++ font) ++ Vector.replicate (4096 - (fontStart + 80)) (0 : UInt8)
  i := 0
  pc := ⟨programStart, by decide⟩
  stack := []
  delayTimer := 0
  soundTimer := 0
  framebuffer := Vector.replicate (64 * 32) false
  keypad := Vector.replicate 16 false

inductive MemoryError where
  | addressOutOfRange (address : Nat)
  deriving BEq, Repr

namespace State

/-- Read the byte in V0 through VF. The register index already carries its bounds proof. -/
def readReg (state : State) (reg : Reg) : UInt8 :=
  state.registers[reg.val]'reg.isLt

/-- Return a new state with just the selected register replaced. VF is writable like any other register. -/
def writeReg (state : State) (reg : Reg) (value : UInt8) : State :=
  { state with registers := state.registers.set reg.val value reg.isLt }

/-- Reading the register just written returns the supplied byte, regardless of its previous value. -/
theorem readReg_writeReg_same (state : State) (reg : Reg) (value : UInt8) :
    (state.writeReg reg value).readReg reg = value :=
  Vector.getElem_set_self reg.isLt

/-- Reading any other register returns the same byte as before the write. -/
theorem readReg_writeReg_other (state : State) (written read : Reg) (value : UInt8)
    (distinct : written ≠ read) :
    (state.writeReg written value).readReg read = state.readReg read := by
  -- The vector lemma compares numeric positions. Equal positions would give equal Fin indices.
  apply Vector.getElem_set_ne written.isLt read.isLt
  intro samePosition
  exact distinct (Fin.ext samePosition)

/-- Read one RAM byte at an address from `0x000` through `0xFFF`. An error carries the original address. -/
def readByte (state : State) (address : Nat) : Except MemoryError UInt8 :=
  if bound : address < 4096 then
    .ok (state.ram[address]'bound)
  else
    .error (.addressOutOfRange address)

/-- Return a new state with one RAM byte replaced, or report the original address if it is out of range. -/
def writeByte (state : State) (address : Nat) (value : UInt8) : Except MemoryError State :=
  if bound : address < 4096 then
    .ok { state with ram := state.ram.set address value bound }
  else
    .error (.addressOutOfRange address)

/-- After a successful RAM write, reading the same address succeeds and returns the supplied byte. -/
theorem readByte_writeByte_same (state next : State) (address : Nat) (value : UInt8)
    (written : state.writeByte address value = .ok next) :
    next.readByte address = .ok value := by
  by_cases bound : address < 4096
  · simp [writeByte, bound] at written
    subst next
    simp [readByte, bound]
  · simp [writeByte, bound] at written

/-- After a successful RAM write, a read at a different address returns the same byte or bounds error as before. -/
theorem readByte_writeByte_other (state next : State) (writtenAddress readAddress : Nat)
    (value : UInt8) (written : state.writeByte writtenAddress value = .ok next)
    (distinct : writtenAddress ≠ readAddress) :
    next.readByte readAddress = state.readByte readAddress := by
  -- A successful write fixes the new state. The separate read check can still fail.
  by_cases writeBound : writtenAddress < 4096
  · simp [writeByte, writeBound] at written
    subst next
    by_cases readBound : readAddress < 4096
    · simp [readByte, readBound, distinct]
    · simp [readByte, readBound]
  · simp [writeByte, writeBound] at written

end State
end Chip8
