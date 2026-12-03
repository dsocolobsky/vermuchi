import Chip8.Encoding

namespace Chip8

/-- Take the low 12 bits as an address. The remainder bound supplies the proof required by `Address`. -/
private def addressLiteral (word : UInt16) : Address :=
  ⟨word.toNat % 0x1000, Nat.mod_lt _ (by decide)⟩

/-- Read the X nibble from bits 8–11 by dropping the low byte and retaining the next four bits. -/
private def registerX (word : UInt16) : Reg :=
  ⟨word.toNat / 0x100 % 0x10, Nat.mod_lt _ (by decide)⟩

/-- Read the low byte as the immediate operand or random mask. -/
private def byteLiteral (word : UInt16) : UInt8 :=
  UInt8.ofNat (word.toNat % 0x100)

/-- Read the Y nibble from bits 4–7. -/
private def registerY (word : UInt16) : Reg :=
  ⟨word.toNat / 0x10 % 0x10, Nat.mod_lt _ (by decide)⟩

/-- Decode the low-nibble selector of an `8XY?` word. VIP shifts use Y as the source. -/
private def decodeRegisterOperation (word : UInt16) : Except DecodeError Instruction :=
  let x := registerX word
  let y := registerY word
  match word.toNat % 0x10 with
  | 0x0 => .ok (.copyReg x y)
  | 0x1 => .ok (.orReg x y)
  | 0x2 => .ok (.andReg x y)
  | 0x3 => .ok (.xorReg x y)
  | 0x4 => .ok (.addReg x y)
  | 0x5 => .ok (.subtractReg x y)
  | 0x6 => .ok (.shiftRight x y)
  | 0x7 => .ok (.reverseSubtractReg x y)
  | 0xE => .ok (.shiftLeft x y)
  | _ => .error (.invalidOpcode word)

/-- Decode the byte selector of an `F` instruction. -/
private def decodeMiscOperation (word : UInt16) : Except DecodeError Instruction :=
  let x := registerX word
  match word.toNat % 0x100 with
  | 0x07 => .ok (.readDelayTimer x)
  | 0x0A => .ok (.waitForKey x)
  | 0x15 => .ok (.setDelayTimer x)
  | 0x18 => .ok (.setSoundTimer x)
  | 0x1E => .ok (.addToIndex x)
  | 0x29 => .ok (.selectGlyph x)
  | 0x33 => .ok (.storeBcd x)
  | 0x55 => .ok (.storeRegisters x)
  | 0x65 => .ok (.loadRegisters x)
  | _ => .error (.invalidOpcode word)

/-- Decode a raw word by its high nibble, without consulting machine state. -/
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
  | 0x5 =>
    if word.toNat % 0x10 = 0 then .ok (.skipEqualReg (registerX word) (registerY word))
    else .error (.invalidOpcode word)
  | 0x6 => .ok (.setByte (registerX word) (byteLiteral word))
  | 0x7 => .ok (.addByte (registerX word) (byteLiteral word))
  | 0x8 => decodeRegisterOperation word
  | 0x9 =>
    if word.toNat % 0x10 = 0 then .ok (.skipNotEqualReg (registerX word) (registerY word))
    else .error (.invalidOpcode word)
  | 0xA => .ok (.setIndex (addressLiteral word))
  | 0xB => .ok (.jumpWithV0 (addressLiteral word))
  | 0xC => .ok (.randomMasked (registerX word) (byteLiteral word))
  | 0xD =>
    if zero : word.toNat % 0x10 = 0 then
      .error (.unsupportedZeroHeightDraw word)
    else
      .ok (.draw (registerX word) (registerY word) ⟨word.toNat % 0x10 - 1, by omega⟩)
  | 0xE =>
    match word.toNat % 0x100 with
    | 0x9E => .ok (.skipKeyDown (registerX word))
    | 0xA1 => .ok (.skipKeyUp (registerX word))
    | _ => .error (.invalidOpcode word)
  | 0xF => decodeMiscOperation word
  | _ => .error (.invalidOpcode word)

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

/-- Every `8XY6` word retains X as the destination and Y as the source. -/
theorem decode_shiftRight (word : UInt16)
    (hOpcode : word.toNat / 0x1000 = 8) (hSuffix : word.toNat % 0x10 = 6) :
    ∃ destination source : Reg,
      decode word = .ok (.shiftRight destination source) ∧
      destination.val = word.toNat / 0x100 % 0x10 ∧
      source.val = word.toNat / 0x10 % 0x10 := by
  refine ⟨registerX word, registerY word, ?_, rfl, rfl⟩
  simp [decode, hOpcode, decodeRegisterOperation, hSuffix]

/-- A nonzero suffix in either two-register skip family rejects the original word. -/
theorem decode_invalidRegisterSkip (word : UInt16)
    (hOpcode : word.toNat / 0x1000 = 5 ∨ word.toNat / 0x1000 = 9)
    (hSuffix : word.toNat % 0x10 ≠ 0) :
    decode word = .error (.invalidOpcode word) := by
  rcases hOpcode with hEqual | hNotEqual
  · simp [decode, hEqual, hSuffix]
  · simp [decode, hNotEqual, hSuffix]

/-- Every `DXY0` word reports the unsupported draw form and keeps the raw word. -/
theorem decode_zeroHeightDraw (word : UInt16)
    (hOpcode : word.toNat / 0x1000 = 0xD) (hSuffix : word.toNat % 0x10 = 0) :
    decode word = .error (.unsupportedZeroHeightDraw word) := by
  simp [decode, hOpcode, hSuffix]

/-- Every nonzero draw nibble is recovered by adding one to the stored sprite height index. -/
theorem decode_draw (word : UInt16)
    (hOpcode : word.toNat / 0x1000 = 0xD) (hSuffix : word.toNat % 0x10 ≠ 0) :
    ∃ x y : Reg, ∃ height : SpriteHeight,
      decode word = .ok (.draw x y height) ∧ height.rows = word.toNat % 0x10 := by
  refine ⟨registerX word, registerY word, ⟨word.toNat % 0x10 - 1, by omega⟩, ?_, ?_⟩
  · simp [decode, hOpcode, hSuffix]
  · -- The nonzero nibble makes subtraction by one reversible.
    change word.toNat % 0x10 - 1 + 1 = word.toNat % 0x10
    omega

/-- A mask that keeps the high nibble and up to eight low bits preserves exactly those fields. -/
private theorem maskFields (word : UInt16) (bits : Nat) (hBits : bits ≤ 8) :
    word.toNat &&& (0xF000 + (2^bits - 1)) =
      word.toNat / 0x1000 * 0x1000 + word.toNat % 2^bits := by
  have hWord := word.toNat_lt
  have hWidth : 2^bits ≤ 256 := Nat.pow_le_pow_right (by decide) hBits
  have hMaskDiv : (0xF000 + (2^bits - 1)) / 0x1000 = 15 := by omega
  have hMaskMod : (0xF000 + (2^bits - 1)) % 0x1000 = 2^bits - 1 := by omega
  -- Compute the high and low parts separately. Together they determine the masked word.
  have hDiv := Nat.and_div_two_pow (a := word.toNat) (b := 0xF000 + (2^bits - 1)) (n := 12)
  have hMod := Nat.and_mod_two_pow (a := word.toNat) (b := 0xF000 + (2^bits - 1)) (n := 12)
  change _ / 0x1000 = _ &&& ((0xF000 + (2^bits - 1)) / 0x1000) at hDiv
  change _ % 0x1000 = _ &&& ((0xF000 + (2^bits - 1)) % 0x1000) at hMod
  rw [hMaskDiv, show (15 : Nat) = 2^4 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod,
    Nat.mod_eq_of_lt (show word.toNat / 4096 < 2^4 by omega)] at hDiv
  rw [hMaskMod, Nat.and_two_pow_sub_one_eq_mod,
    Nat.mod_mod_of_dvd _ (Nat.pow_dvd_pow 2 (by omega : bits ≤ 12))] at hMod
  omega

/-- A masked comparison tests the high nibble and the retained low field separately. -/
private theorem matchFields (high low expected : Nat) (hLow : low < 4096) :
    high * 4096 + low = expected ↔ high = expected / 4096 ∧ low = expected % 4096 := by
  omega

/-- Put exclusions produced by pattern matching in the form used by the simplifier. -/
private theorem excludedPattern (p : Prop) : (p → False) ↔ ¬p := Iff.rfl

/-- The decoder and the independent mask grammar agree on every word and its full result. -/
theorem decode_eq_encodingGrammar (word : UInt16) : decode word = encodingGrammar word := by
  -- Relate the mask-based operands and selectors to the decoder's arithmetic fields.
  have hBound := word.toNat_lt
  have hHigh : (word &&& 0xF000).toNat = word.toNat / 0x1000 * 0x1000 := by
    change word.toNat &&& 61440 = _
    simpa only [Nat.pow_zero, Nat.mod_one, Nat.sub_self, Nat.add_zero] using maskFields word 0 (by decide)
  have hNibble : (word &&& 0xF00F).toNat =
      word.toNat / 0x1000 * 0x1000 + word.toNat % 0x10 := by
    simpa using maskFields word 4 (by decide)
  have hByte : (word &&& 0xF0FF).toNat =
      word.toNat / 0x1000 * 0x1000 + word.toNat % 0x100 := by
    simpa using maskFields word 8 (by decide)
  have hLow : (word &&& 0xF).toNat = word.toNat % 0x10 :=
    UInt16.toNat_and .. |>.trans (Nat.and_two_pow_sub_one_eq_mod _ 4)
  have hAddress : Fin.ofNat 4096 (word &&& 0xFFF).toNat = addressLiteral word := by
    apply Fin.ext
    rw [UInt16.toNat_and]
    change (word.toNat &&& (2^12 - 1)) % 4096 = word.toNat % 4096
    rw [Nat.and_two_pow_sub_one_eq_mod]
    exact Nat.mod_mod ..
  have hX : Fin.ofNat 16 ((word >>> 8) &&& 0xF).toNat = registerX word := by
    apply Fin.ext
    simp only [Fin.ofNat, registerX, UInt16.toNat_and, UInt16.toNat_shiftRight]
    change ((word.toNat >>> 8) &&& (2^4 - 1)) % 16 = _
    rw [Nat.and_two_pow_sub_one_eq_mod, Nat.shiftRight_eq_div_pow, Nat.mod_mod]
  have hY : Fin.ofNat 16 ((word >>> 4) &&& 0xF).toNat = registerY word := by
    apply Fin.ext
    simp only [Fin.ofNat, registerY, UInt16.toNat_and, UInt16.toNat_shiftRight]
    change ((word.toNat >>> 4) &&& (2^4 - 1)) % 16 = _
    rw [Nat.and_two_pow_sub_one_eq_mod, Nat.shiftRight_eq_div_pow, Nat.mod_mod]
  have hImmediate : (word &&& 0xFF).toUInt8 = byteLiteral word := by
    apply UInt8.toNat_inj.mp
    simp only [UInt16.toNat_toUInt8, byteLiteral, UInt16.toNat_and]
    change (word.toNat &&& (2^8 - 1)) % 256 = _
    rw [Nat.and_two_pow_sub_one_eq_mod]
    rfl
  by_cases hClear : word = 0x00E0
  · subst word
    rfl
  by_cases hReturn : word = 0x00EE
  · subst word
    rfl
  have hLowNibble := Nat.mod_lt word.toNat (show 0 < 16 by decide)
  have hLowByte := Nat.mod_lt word.toNat (show 0 < 256 by decide)
  have nibbleMatch (expected : Nat) :=
    matchFields (word.toNat / 4096) (word.toNat % 16) expected (by omega)
  have byteMatch (expected : Nat) :=
    matchFields (word.toNat / 4096) (word.toNat % 256) expected (by omega)
  have highMatch (expected : Nat) :
      word.toNat / 4096 * 4096 = expected ↔
        word.toNat / 4096 = expected / 4096 ∧ 0 = expected % 4096 := by
    simpa only [Nat.add_zero] using matchFields (word.toNat / 4096) 0 expected (by decide)
  -- Once the comparisons use the same fields, only the branch structure differs.
  simp only [decode, encodingGrammar, hAddress, hX, hY, hImmediate, beq_iff_eq,
    hClear, hReturn, ite_false, ← UInt16.toNat_inj, hHigh, hNibble, hByte,
    nibbleMatch, byteMatch, highMatch, hLow, UInt16.toNat_ofNat, Nat.reducePow, Nat.reduceMod, Nat.reduceDiv]
  split <;> rename_i hOpcode
  all_goals try simp only [hOpcode, Nat.reduceEqDiff, true_and, false_and, ite_true, ite_false,
    decodeRegisterOperation, decodeMiscOperation]
  case h_17 =>
    -- The fallback excludes every high-nibble pattern in the grammar.
    simp only [excludedPattern] at *
    simp only [*, false_and, ite_false]
  case h_14 =>
    split
    · rfl
    · rename_i hNonzero
      have hHeight : word.toNat % 16 - 1 < 15 := by omega
      simp only [Fin.ofNat, Nat.mod_eq_of_lt hHeight]
  all_goals
    -- The remaining cases compare a suffix match with the corresponding chain of tests.
    clear hBound hHigh hNibble hByte hLow hAddress hX hY hImmediate
      hClear hReturn hLowNibble hLowByte nibbleMatch byteMatch highMatch hOpcode
    split <;> first
    | solve | simp only [*, Nat.reduceEqDiff, ite_true, ite_false]
    | simp only [excludedPattern] at *
      simp only [*, ite_false]
end Chip8
