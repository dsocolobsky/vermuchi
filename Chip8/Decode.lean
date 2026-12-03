import Chip8.Instruction

namespace Chip8

/-- Decode failures carry the original 16-bit word for diagnostics. -/
inductive DecodeError where
  | unsupportedNativeCall (word : UInt16)
  | outsideImplementedSlice (word : UInt16)
  deriving DecidableEq

/-- Take the low 12 bits as an address. The remainder bound supplies the proof required by `Address`. -/
private def addressLiteral (word : UInt16) : Address :=
  ⟨word.toNat % 0x1000, Nat.mod_lt _ (by decide)⟩

/-- Read the X nibble from bits 8–11 by dropping the low byte and retaining the next four bits. -/
private def registerX (word : UInt16) : Reg :=
  ⟨word.toNat / 0x100 % 0x10, Nat.mod_lt _ (by decide)⟩

/-- Read the low byte as the immediate operand or random mask. -/
private def byteLiteral (word : UInt16) : UInt8 :=
  UInt8.ofNat (word.toNat % 0x100)

/-- Decode a raw word by its high nibble, without consulting machine state.
Families still pending in milestone 2 return `outsideImplementedSlice`. -/
def decode (word : UInt16) : Except DecodeError Instruction :=
  match word.toNat / 0x1000 with
  | 0x0 =>
    if word = 0x00E0 then .ok .clearDisplay
    else if word = 0x00EE then .ok .returnFromCall
    else .error (.unsupportedNativeCall word)
  | 0x1 => .ok (.jump (addressLiteral word))
  | 0x2 => .ok (.call (addressLiteral word))
  | 0x3 => .ok (.skipEqualByte (registerX word) (byteLiteral word))
  | 0x4 => .ok (.skipNotEqualByte (registerX word) (byteLiteral word))
  | 0x6 => .ok (.setByte (registerX word) (byteLiteral word))
  | 0x7 => .ok (.addByte (registerX word) (byteLiteral word))
  | 0xA => .ok (.setIndex (addressLiteral word))
  | 0xB => .ok (.jumpWithV0 (addressLiteral word))
  | 0xC => .ok (.randomMasked (registerX word) (byteLiteral word))
  | _ => .error (.outsideImplementedSlice word)

/-- The exact clear-screen word takes precedence over the native-call family. -/
theorem decode_clearDisplay : decode 0x00E0 = .ok .clearDisplay := by
  simp [decode]

/-- The exact return word takes precedence over the native-call family. -/
theorem decode_returnFromCall : decode 0x00EE = .ok .returnFromCall := by
  simp [decode]

/-- Every other word with a zero high nibble is an unsupported native call.
The error preserves the entire word. -/
theorem decode_unsupportedNativeCall (word : UInt16)
    (hFamily : word.toNat < 0x1000)
    (hClear : word ≠ 0x00E0) (hReturn : word ≠ 0x00EE) :
    decode word = .error (.unsupportedNativeCall word) := by
  -- Turn the numeric bound into the branch condition used by the decoder.
  have hOpcode : word.toNat / 0x1000 = 0 := by omega
  simp [decode, hOpcode, hClear, hReturn]

/-- Every `1NNN` word decodes to a jump whose target is the low 12 bits. -/
theorem decode_jump (word : UInt16) (hOpcode : word.toNat / 0x1000 = 1) :
    decode word = .ok (.jump ⟨word.toNat % 0x1000, Nat.mod_lt _ (by decide)⟩) := by
  simp [decode, hOpcode, addressLiteral]

/-- Every `6XNN` word decodes to a register assignment with the original X nibble and low byte. -/
theorem decode_setByte (word : UInt16) (hOpcode : word.toNat / 0x1000 = 6) :
    ∃ x : Reg, ∃ immediate : UInt8,
      decode word = .ok (.setByte x immediate) ∧
      x.val = word.toNat / 0x100 % 0x10 ∧
      immediate.toNat = word.toNat % 0x100 := by
  -- Supply the extracted operands. The register value follows directly from its definition.
  refine ⟨registerX word, byteLiteral word, ?_, rfl, ?_⟩
  · simp [decode, hOpcode]
  -- The low byte already fits in UInt8, so the conversion preserves its value.
  · simp [byteLiteral]

end Chip8
