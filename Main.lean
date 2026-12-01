/-
A small command line front end for the M1 pipeline.

  molfu tokens <file>   print the token stream
  molfu ast <file>      print the parsed module
  molfu pretty <file>   print the module back as source
-/

import Molfu.Parser
import Molfu.Pretty

open Molfu

def usage : String := "usage: molfu <tokens|ast|pretty> <file>"

def main (args : List String) : IO UInt32 := do
  match args with
  | [cmd, path] =>
      let src ← IO.FS.readFile path
      match cmd with
      | "tokens" =>
          match lex src with
          | .error e => do
              IO.eprintln s!"{path}: {e.pos}: {e.msg}"
              pure 1
          | .ok toks => do
              for t in toks do
                IO.println s!"{t.pos}\t{describe t.kind}\tspaced={t.spaced}"
              pure 0
      | "ast" =>
          match parse src with
          | .error msg => do
              IO.eprintln s!"{path}: {msg}"
              pure 1
          | .ok m => do
              IO.println (reprStr m)
              pure 0
      | "pretty" =>
          match parse src with
          | .error msg => do
              IO.eprintln s!"{path}: {msg}"
              pure 1
          | .ok m => do
              IO.println (Module.render m)
              pure 0
      | _ => do
          IO.eprintln usage
          pure 2
  | _ => do
      IO.eprintln usage
      pure 2
