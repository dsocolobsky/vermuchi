import Chip8

def main : IO Unit := do
  unless Chip8.programStart == 0x200 do
    throw (IO.userError "expected the ROM entry point to be 0x200")
  IO.println "CHIP-8 scaffold smoke test passed"
