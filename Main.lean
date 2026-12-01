/-
A small command line front end.

  molfu tokens <file>            print the token stream
  molfu ast <file>               print the parsed module
  molfu pretty <file>            print the module back as source
  molfu core <file>              print the elaborated core module
  molfu names <file>             print `molfu.names.json` for the module
  molfu diff <before> <after>    report how machine names move between two
                                 versions of a module
-/

import Molfu.Parser
import Molfu.Pretty
import Molfu.Names
import Molfu.Core
import Molfu.Elab

open Molfu

def usage : String :=
  "usage: molfu <tokens|ast|pretty|core|names> <file>\n       molfu diff <before> <after>"

/-- Read a file. -/
def readSource (path : String) : IO String := IO.FS.readFile path

def fail (path msg : String) : IO UInt32 := do
  IO.eprintln s!"{path}: {msg}"
  pure 1

/-- Display to machine name, sorted by display name. -/
def reportNames (path src : String) : IO UInt32 :=
  match Names.runSource src with
  | .error msg => fail path msg
  | .ok r => do
      for (d, n) in r.byDisplay do
        IO.println s!"{d}\t{n}"
      pure 0

/-- Compare two versions of a module by the names they give each display name. -/
def reportDiff (before after : String) (srcBefore srcAfter : String) : IO UInt32 :=
  match Names.runSource srcBefore, Names.runSource srcAfter with
  | .error msg, _ => fail before msg
  | _, .error msg => fail after msg
  | .ok b, .ok a => do
      let lookup (r : Names.Result) (d : String) : Option String :=
        (r.byDisplay.find? (fun p => p.1 == d)).map (·.2)
      let displays := (b.byDisplay.map (·.1) ++ a.byDisplay.map (·.1)).eraseDups
      let mut changed := 0
      for d in displays do
        match lookup b d, lookup a d with
        | some x, some y =>
            if x == y then
              IO.println s!"  {d}\t{x}"
            else do
              changed := changed + 1
              IO.println s!"* {d}\t{x} -> {y}"
        | some x, none => do
            changed := changed + 1
            IO.println s!"- {d}\t{x}"
        | none, some y => do
            changed := changed + 1
            IO.println s!"+ {d}\t{y}"
        | none, none => pure ()
      IO.println s!"{changed} changed of {displays.length}"
      pure (if changed == 0 then 0 else 1)

def main (args : List String) : IO UInt32 := do
  match args with
  | ["diff", before, after] => do
      let srcBefore ← readSource before
      let srcAfter ← readSource after
      reportDiff before after srcBefore srcAfter
  | [cmd, path] => do
      let src ← readSource path
      match cmd with
      | "tokens" =>
          match lex src with
          | .error e => fail path s!"{e.pos}: {e.msg}"
          | .ok toks => do
              for t in toks do
                IO.println s!"{t.pos}\t{describe t.kind}\tspaced={t.spaced}"
              pure 0
      | "ast" =>
          match parse src with
          | .error msg => fail path msg
          | .ok m => do
              IO.println (reprStr m)
              pure 0
      | "pretty" =>
          match parse src with
          | .error msg => fail path msg
          | .ok m => do
              IO.println (Module.render m)
              pure 0
      | "core" =>
          match Elab.runSource src with
          | .error msg => fail path msg
          | .ok p => do
              IO.println (Core.Program.render p)
              pure 0
      | "names" =>
          match Names.runSource src with
          | .error msg => fail path msg
          | .ok r => do
              IO.println r.manifest
              pure 0
      | _ => do
          IO.eprintln usage
          pure 2
  | _ => do
      IO.eprintln usage
      pure 2
