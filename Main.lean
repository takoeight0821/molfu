/-
A small command line front end.

  molfu tokens <file>            print the token stream
  molfu ast <file>               print the parsed module
  molfu pretty <file>            print the module back as source
  molfu core <file>              print the elaborated core module
  molfu names <file>             print `molfu.names.json` for the module
  molfu check <file>             print the name every word of the draft derives
                                 to, and fail when the module is not canonical
  molfu resolve <file>           print the canonical module
  molfu diff <before> <after>    report how machine names move between two
                                 versions of a module
-/

import Molfu.Parser
import Molfu.Pretty
import Molfu.Names
import Molfu.Core
import Molfu.Elab
import Molfu.Resolve

open Molfu

def usage : String :=
  "usage: molfu <tokens|ast|pretty|core|names|check|resolve> <file>\n       molfu diff <before> <after>"

/-- Read a file. -/
def readSource (path : String) : IO String := IO.FS.readFile path

def fail (path msg : String) : IO UInt32 := do
  IO.eprintln s!"{path}: {msg}"
  pure 1

/-- Draft word to name, sorted by word. -/
def reportNames (path src : String) : IO UInt32 :=
  match Names.runSource src with
  | .error msg => fail path msg
  | .ok r => do
      for (d, n) in r.byWord do
        IO.println s!"{d}\t{n}"
      pure 0

/-- Compare two versions of a module by name. A draft's words are not names, so
they are printed as an annotation, never matched (`docs/04-names.md` §4.13). -/
def reportDiff (before after : String) (srcBefore srcAfter : String) : IO UInt32 :=
  match Names.runSource srcBefore, Names.runSource srcAfter with
  | .error msg, _ => fail before msg
  | _, .error msg => fail after msg
  | .ok b, .ok a => do
      let wordsOf (r : Names.Result) (n : String) : String :=
        let hs := (r.groups.filter (fun g => g.name == n)).flatMap (·.words)
        if hs.isEmpty then "" else "  (" ++ String.intercalate ", " hs ++ ")"
      let namesOf (r : Names.Result) : List String :=
        Names.sortStrs ((r.groups.map (·.name)).eraseDups)
      let nb := namesOf b
      let na := namesOf a
      let all := Names.sortStrs ((nb ++ na).eraseDups)
      let mut changed := 0
      for n in all do
        match nb.contains n, na.contains n with
        | true, true => IO.println s!"  {n}{wordsOf b n}"
        | true, false => do
            changed := changed + 1
            IO.println s!"- {n}{wordsOf b n}"
        | false, true => do
            changed := changed + 1
            IO.println s!"+ {n}{wordsOf a n}"
        | false, false => pure ()
      IO.println s!"{changed} changed of {all.length}"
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
      | "check" =>
          -- The full check: elaboration (names resolve, `#` is scoped, clauses
          -- are well formed) and then the name layer (fields are declared,
          -- labels derive, every word is already its name).
          match Elab.runSource src with
          | .error msg => fail path msg
          | .ok _ =>
              match Resolve.run src with
              | .error msg => fail path msg
              | .ok o => do
                  IO.println o.report
                  pure (if o.canonical then 0 else 1)
      | "resolve" =>
          match Resolve.run src with
          | .error msg => fail path msg
          | .ok o => do
              IO.println (Module.render o.module)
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
