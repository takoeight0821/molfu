/-
`check` and `resolve`: from a draft to a program (`docs/04-names.md` §4.13).

A name is derived, so it cannot be known while the module is being written; the
text that gets written is therefore a *draft*, whose words are not names. A
draft is not a program. `resolve` rewrites every word to the name it derives to
and prints the program — a module is canonical exactly when `resolve` leaves it
alone — and `check` reports what each word would become and fails when the
module is not canonical yet.

Bound variables keep the spelling they were written with. They are alpha-renamed
before hashing, so they are not part of the ABI, and leaving them alone keeps
`resolve` idempotent.
-/

import Molfu.Names
import Molfu.Elab

namespace Molfu.Resolve

open Molfu (Expr Ty Item Module Word)

/-- What the two commands need: the program, and the draft's words. -/
structure Output where
  /-- The program: the module with names in place of the draft's words. -/
  module : Module
  /-- Draft word to name, for definitions and interfaces. -/
  names : List (String × String)
  /-- Draft field word to label. -/
  fields : List (String × String)
  /-- Every word already is its name. -/
  canonical : Bool
  deriving Repr

/-- A word rewritten to its derived spelling. The shapes are disjoint, so a definition and a
field never share a name and rewriting needs no lookup order. -/
def rename (w : Word) (text : String) (shape : Molfu.Shape) : Word :=
  { w with text := text, shape := shape }

/-- The label a field is written as. -/
def relabel (label : String → Option String) (w : Word) : Word :=
  match label w.text with
  | some n => rename w n .field
  | none => w

/-- Rewrite a type. Unknown names stay as written: in v0 an undeclared type name
is fixed external text, like a prelude type (`docs/99-open-questions.md` Q13). -/
partial def ty (top label : String → Option String) : Ty → Ty
  | .name w =>
      match top w.text with
      | some n => .name (rename w n .term)
      | none => .name w
  | .record fs => .record (fs.map fun f => (relabel label f.1, ty top label f.2))
  | .tuple ts => .tuple (ts.map (ty top label))
  | .arrow d c => .arrow (ty top label d) (ty top label c)
  | .bottom => .bottom

/-- Rewrite an expression. `locals` are the bound variables in scope, nearest
first; a bound occurrence is never a top-level word. -/
partial def expr (top label : String → Option String) (locals : List String) :
    Expr → Expr
  | .var w =>
      if locals.contains w.text then .var w
      else
        match top w.text with
        | some n => .var (rename w n .term)
        | none => .var w
  | .int n => .int n
  | .self => .self
  | .tuple es => .tuple (es.map (expr top label locals))
  | .seq a b => .seq (expr top label locals a) (expr top label locals b)
  | .eq a b => .eq (expr top label locals a) (expr top label locals b)
  | .choice a b => .choice (expr top label locals a) (expr top label locals b)
  | .obs acc args => .obs (relabel label acc) (args.map (expr top label locals))
  | .lam ps b =>
      .lam ps (expr top label ((ps.map (·.text)).reverse ++ locals) b)
  | .exists w b => .exists w (expr top label (w.text :: locals) b)
  | .one e => .one (expr top label locals e)
  | .all e => .all (expr top label locals e)
  | .fail => .fail
  | .annot e t => .annot (expr top label locals e) (ty top label t)
  | .literal cs =>
      .literal (cs.map fun c =>
        (expr top label locals c.1, expr top label locals c.2))

/-- Rewrite one item. -/
def item (top label : String → Option String) : Item → Item
  | .defn head params t tag body =>
      let head := match top head.text with
        | some n => rename head n .term
        | none => head
      .defn head params (t.map (ty top label)) tag (expr top label [] body)
  | .iface name fs =>
      let name := match top name.text with
        | some n => rename name n .term
        | none => name
      .iface name (fs.map fun f => (relabel label f.1, ty top label f.2))
  | .program body => .program (expr top label [] body)

/-- Rewrite a module. -/
def module (top label : String → Option String) (m : Module) : Module :=
  { items := m.items.map (item top label) }

/-- The name of a word, or `none` when it is not a top-level name. -/
def lookup (pairs : List (String × String)) (s : String) : Option String :=
  (pairs.find? (fun p => p.1 == s)).map (·.2)

/-- `check` and `resolve` on a source text. -/
def run (src : String) : Except String Output := do
  let m ← Molfu.parse src
  let r ← Names.run m
  let top := lookup r.byWord
  let label := lookup r.byField
  let canonical := r.byWord.all (fun p => p.1 == p.2)
    && r.byField.all (fun p => p.1 == p.2)
  return { module := module top label m, names := r.byWord,
           fields := r.byField, canonical }

/-- The report `molfu check` prints. -/
def Output.report (o : Output) : String :=
  let block (title : String) (pairs : List (String × String)) : List String :=
    let width := pairs.foldl (fun acc p => max acc p.1.length) 0
    let pad (s : String) : String := s ++ String.ofList (List.replicate (width - s.length) ' ')
    let rows := pairs.map fun p =>
      let mark := if p.1 == p.2 then " " else "*"
      s!"  {mark} {pad p.1}  {p.2}"
    title :: rows
  let total := o.names.length + o.fields.length
  let same := (o.names.filter fun p => p.1 == p.2).length
    + (o.fields.filter fun p => p.1 == p.2).length
  String.intercalate "\n"
    (block "names" o.names ++ block "fields" o.fields
      ++ [s!"{same} of {total} draft words are already names"
          ++ (if o.canonical then " (canonical)" else "")])

end Molfu.Resolve
