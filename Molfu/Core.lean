/-
The core calculus.

This is the language of `docs/02-core.md` §2.2, written out:

    e ::= x | k | ⟨e, …, e⟩ | λx. e | ∃x. e | e1 ; e2 | e1 | e2 | e1 = e2
        | one{e} | all{e} | fail | a f | f⟨e, …⟩ | codata

Two nodes are not in the surface syntax and exist for elaboration:

* `obs` is a single field projection. The surface's bridi is a projection plus
  an application, and elaboration splits it, so "application happens only after
  projection" (`docs/99-open-questions.md` Q11) is a property of the core, not a
  convention.
* `app` is the paper's `f⟨v⟩`. It is reachable only as the tail of an
  observation, so the core can be evaluated without a general application rule.

`codata` is a literal whose clause bodies are closed over the node itself: `#`
in a clause body refers to the nearest enclosing `codata`. Elaboration produces
`self` only inside a `codata`; `docs/03-codata.md` §3.3.

Names are kept as strings. The core is an intermediate form for elaboration and
evaluation, not an ABI; the name ABI is `docs/04-names.md` and is computed from
the surface AST.
-/

import Molfu.Pretty

namespace Molfu
namespace Core

/-- The core calculus of `docs/02-core.md` §2.2. -/
inductive Expr where
  | var (name : String)
  | int (n : Int)
  /-- `#`: the innermost enclosing `codata`. -/
  | self
  | tuple (es : List Expr)
  | seq (a b : Expr)
  | eq (a b : Expr)
  | choice (a b : Expr)
  | lam (params : List String) (body : Expr)
  | exists (x : String) (body : Expr)
  | one (e : Expr)
  | all (e : Expr)
  | fail
  /-- `a f`: the field `f` of `a`. -/
  | obs (obj : Expr) (accessor : String)
  /-- `f⟨e, …⟩`: application, produced by a bridi's arguments only. -/
  | app (f : Expr) (args : List Expr)
  /-- A codata object; `self` in a clause body is this node. -/
  | codata (clauses : List (String × Expr))
  deriving Repr

/-- An interface declaration. Types are annotations, unchecked in v0. -/
structure Interface where
  name : String
  fields : List (String × String)
  deriving Repr

/-- A top-level binding. The annotation is kept for diagnostics; it is not
checked (`docs/00-overview.md` N4). -/
structure Binding where
  name : String
  ty : Option String
  /-- A definition with parameters is a lambda over them. -/
  value : Expr
  deriving Repr

/-- An elaborated module: what elaboration hands to the evaluator. -/
structure Program where
  interfaces : List Interface
  bindings : List Binding
  /-- The program's entry, if the module has one. -/
  entry : Option Expr
  deriving Repr

/-- Rendering, for diagnostics. Atomic forms stand alone; everything else is
parenthesised, so the output needs no precedence table. -/
partial def Expr.render : Expr → String
  | .var n => n
  | .int n => toString n
  | .self => "#"
  | .tuple es => "(" ++ joinWith ", " (es.map Expr.render) ++ ")"
  | .seq a b => "(" ++ Expr.render a ++ " ; " ++ Expr.render b ++ ")"
  | .eq a b => "(" ++ Expr.render a ++ " = " ++ Expr.render b ++ ")"
  | .choice a b => "(" ++ Expr.render a ++ " | " ++ Expr.render b ++ ")"
  | .lam ps b => "(\\" ++ joinWith ", " ps ++ " -> " ++ Expr.render b ++ ")"
  | .exists x b => "(?" ++ x ++ " -> " ++ Expr.render b ++ ")"
  | .one e => "!{" ++ Expr.render e ++ "}"
  | .all e => "*{" ++ Expr.render e ++ "}"
  | .fail => "~"
  | .obs o acc => "(" ++ Expr.render o ++ " " ++ acc ++ ")"
  | .app f args =>
      -- A bridi renders back as itself: projection, then arguments.
      match f with
      | .obs o acc =>
          "(" ++ Expr.render o ++ " " ++ acc
            ++ (if args.isEmpty then "" else " " ++ joinWith " " (args.map Expr.render))
            ++ ")"
      | _ => "(" ++ Expr.render f ++ "⟨" ++ joinWith ", " (args.map Expr.render) ++ "⟩)"
  | .codata cs =>
      "{ " ++ joinWith " ; " (cs.map fun (f, e) => s!"# {f} = {Expr.render e}") ++ " }"

def Interface.render (i : Interface) : String :=
  i.name ++ " { " ++ joinWith ", " (i.fields.map fun (f, t) => s!"{f}: {t}") ++ " }"

/-- Render an elaborated module in surface syntax plus the core's `⟨…⟩` form. -/
def Program.render (p : Program) : String :=
  let items :=
    p.interfaces.map Interface.render
      ++ p.bindings.map (fun b =>
          b.name
            ++ (match b.ty with | some t => " : " ++ t | none => "")
            ++ " = " ++ Expr.render b.value)
      ++ (match p.entry with
          | some e => ["!{" ++ Expr.render e ++ "}"]
          | none => [])
  joinWith " .\n" items

end Core
end Molfu
