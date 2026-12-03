import Lake
open Lake DSL

package chip8

@[default_target]
lean_lib Chip8

-- `lake test` runs this executable and propagates its exit status.
@[test_driver]
lean_exe chip8_tests where
  root := `Tests.Main
