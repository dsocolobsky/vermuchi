namespace Chip8

/-- Byte address where the ROM loader places the first byte of a program. -/
def programStart : Nat := 0x200

/-- First byte of the reset font in virtual RAM. -/
def fontStart : Nat := 0x050

end Chip8
