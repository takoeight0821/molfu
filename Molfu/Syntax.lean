/-
The abstract syntax.

There is no generic application. The only elimination form is an
*observation*: one accessor (a field-shaped word) applied to the rest of a
juxtaposed sequence. `docs/02-core.md` §2.7 and `docs/05-grammar.md`.
-/

import Molfu.Token

namespace Molfu

/-- Types are optional annotations. Only `name` matters in v0. -/
inductive Ty where
  | name (w : Word)
  | record (fields : List (Word × Ty))
  | tuple (tys : List Ty)
  | bottom
  deriving Repr

/-! `deriving DecidableEq` cannot handle nested occurrences such as
`List (Word × Ty)` in Lean 4.36, so the tests compare `reprStr` instead. -/

/--
Expressions.

`obs` is the only elimination form: a codata value observed through a field.
Because a bridi is a juxtaposition with exactly one field-shaped word, the
accessor's position carries no meaning; `args` is the sequence in source order.
-/
inductive Expr where
  | var (w : Word)
  | int (n : Int)
  /-- `#`, the object being defined. Valid only inside a literal. -/
  | self
  | tuple (es : List Expr)
  /-- `e1 ; e2`, right-associative. -/
  | seq (a b : Expr)
  /-- `e1 = e2`, right-associative. -/
  | eq (a b : Expr)
  /-- `e1 | e2`, right-associative. -/
  | choice (a b : Expr)
  /-- `args accessor`: an observation. At least one argument. -/
  | obs (accessor : Word) (args : List Expr)
  | lam (params : List Word) (body : Expr)
  | exists (w : Word) (body : Expr)
  | one (e : Expr)
  | all (e : Expr)
  | fail
  /-- A codata literal. Each clause is `observation = value`. -/
  | literal (clauses : List (Expr × Expr))
  deriving Repr

/-- A module item. -/
inductive Item where
  | defn (head : Word) (params : List Word) (ty : Option Ty) (tag : Option String)
      (body : Expr)
  | iface (name : Word) (fields : List (Word × Ty))
  | program (body : Expr)
  deriving Repr

structure Module where
  items : List Item
  deriving Repr

/-- Precedence, tightest last: `;` < `=` < `|` < observation < atom. -/
def Expr.precedence : Expr → Nat
  | .seq _ _ => 0
  | .eq _ _ => 1
  | .choice _ _ => 2
  | .obs _ _ => 3
  | _ => 4

end Molfu
