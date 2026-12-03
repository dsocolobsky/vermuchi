import Chip8.Instruction

namespace Chip8

/-- The baseline encoding table as masked word patterns. The operands come from bit
operations, independently of the decoder's division and remainder implementation. -/
def encodingGrammar (word : UInt16) : Except DecodeError Instruction :=
  let x : Reg := Fin.ofNat 16 ((word >>> 8) &&& 0xF).toNat
  let y : Reg := Fin.ofNat 16 ((word >>> 4) &&& 0xF).toNat
  let address : Address := Fin.ofNat 4096 (word &&& 0xFFF).toNat
  let immediate := (word &&& 0xFF).toUInt8
  let suffix := word &&& 0xF
  let high := word &&& 0xF000
  if word == 0x00E0 then .ok .clearDisplay
  else if word == 0x00EE then .ok .returnFromCall
  else if high == 0 then .error (.unsupportedNativeCall word)
  else if high == 0x1000 then .ok (.jump address)
  else if high == 0x2000 then .ok (.call address)
  else if high == 0x3000 then .ok (.skipEqualByte x immediate)
  else if high == 0x4000 then .ok (.skipNotEqualByte x immediate)
  else if word &&& 0xF00F == 0x5000 then .ok (.skipEqualReg x y)
  else if high == 0x6000 then .ok (.setByte x immediate)
  else if high == 0x7000 then .ok (.addByte x immediate)
  else if word &&& 0xF00F == 0x8000 then .ok (.copyReg x y)
  else if word &&& 0xF00F == 0x8001 then .ok (.orReg x y)
  else if word &&& 0xF00F == 0x8002 then .ok (.andReg x y)
  else if word &&& 0xF00F == 0x8003 then .ok (.xorReg x y)
  else if word &&& 0xF00F == 0x8004 then .ok (.addReg x y)
  else if word &&& 0xF00F == 0x8005 then .ok (.subtractReg x y)
  else if word &&& 0xF00F == 0x8006 then .ok (.shiftRight x y)
  else if word &&& 0xF00F == 0x8007 then .ok (.reverseSubtractReg x y)
  else if word &&& 0xF00F == 0x800E then .ok (.shiftLeft x y)
  else if word &&& 0xF00F == 0x9000 then .ok (.skipNotEqualReg x y)
  else if high == 0xA000 then .ok (.setIndex address)
  else if high == 0xB000 then .ok (.jumpWithV0 address)
  else if high == 0xC000 then .ok (.randomMasked x immediate)
  else if word &&& 0xF00F == 0xD000 then .error (.unsupportedZeroHeightDraw word)
  else if high == 0xD000 then .ok (.draw x y (Fin.ofNat 15 (suffix.toNat - 1)))
  else if word &&& 0xF0FF == 0xE09E then .ok (.skipKeyDown x)
  else if word &&& 0xF0FF == 0xE0A1 then .ok (.skipKeyUp x)
  else if word &&& 0xF0FF == 0xF007 then .ok (.readDelayTimer x)
  else if word &&& 0xF0FF == 0xF00A then .ok (.waitForKey x)
  else if word &&& 0xF0FF == 0xF015 then .ok (.setDelayTimer x)
  else if word &&& 0xF0FF == 0xF018 then .ok (.setSoundTimer x)
  else if word &&& 0xF0FF == 0xF01E then .ok (.addToIndex x)
  else if word &&& 0xF0FF == 0xF029 then .ok (.selectGlyph x)
  else if word &&& 0xF0FF == 0xF033 then .ok (.storeBcd x)
  else if word &&& 0xF0FF == 0xF055 then .ok (.storeRegisters x)
  else if word &&& 0xF0FF == 0xF065 then .ok (.loadRegisters x)
  else .error (.invalidOpcode word)

end Chip8
