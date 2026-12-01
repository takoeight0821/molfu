import Lake
open Lake DSL

package molfu where
  version := v!"0.1.0"

lean_lib Molfu

lean_lib Tests where
  globs := #[.submodules `tests]

@[default_target]
lean_exe molfu where
  root := `Main

@[test_driver]
lean_exe «test-runner» where
  root := `tests.TestRunner
