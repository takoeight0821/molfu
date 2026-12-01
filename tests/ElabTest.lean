/-
M3 checks: elaboration from surface syntax to the core calculus, and the
checks that live there (`docs/03-codata.md` §3.3–§3.7).

The core AST has no `DecidableEq` (nested lists, Lean 4.36), so trees are
compared through `reprStr`, as in the namegen checks.
-/

import Molfu

namespace Molfu.Tests

open Molfu

/-- The elaborated module, or the first error. -/
def elabOf (src : String) : Except String Core.Program := Elab.runSource src

def elabsOk (src : String) : Bool :=
  match elabOf src with
  | .ok _ => true
  | .error _ => false

/-- Elaboration fails, and the message mentions `frag`. -/
def rejects (src frag : String) : Bool :=
  match elabOf src with
  | .ok _ => false
  | .error msg => (msg.splitOn frag).length > 1

/-- The value bound to `name`. -/
def valueOf (src name : String) : Option Core.Expr :=
  match elabOf src with
  | .error _ => none
  | .ok p => (p.bindings.find? (fun b => b.name == name)).map (·.value)

/-- The binding is exactly `e`. -/
def elabIs (src name : String) (e : Core.Expr) : Bool :=
  match valueOf src name with
  | some v => reprStr v == reprStr e
  | none => false

/-- The whole elaborated program is `p`. -/
def elabProgramIs (src : String) (p : Core.Program) : Bool :=
  match elabOf src with
  | .ok e => reprStr e == reprStr p
  | .error _ => false

/-- Elaboration of a whole program, for writing expectations compactly. -/
def p (interfaces : List Core.Interface) (bindings : List (String × Core.Expr))
    (entry : Option Core.Expr) : Core.Program :=
  { interfaces,
    bindings := bindings.map fun (n, v) => { name := n, ty := none, value := v },
    entry }

def lit : List (String × Core.Expr) → Core.Expr := Core.Expr.codata

/-- Every core form in one module: elaborating its own rendering gives the same
core module, so the printer and the elaborator agree. -/
def corpus : String :=
  "surema { kansa: nili, resta: surema } . "
    ++ "kad : surema = { # kansa = -1 ; # resta = # } . "
    ++ "paron = { # panva = \\ban -> (kad kansa, !{ban}) } . "
    ++ "sorkon be = ?ba -> (ba | be) ; 1 = *{~} ; !{1} . "
    ++ "!{ ((paron panva 0) vorta 1) kansa }"

def coreRoundTrip (src : String) : Bool :=
  match elabOf src with
  | .error _ => false
  | .ok p =>
    match elabOf (Core.Program.render p) with
    | .error _ => false
    | .ok q => reprStr p == reprStr q

/-- `a f b`, the surface bridi, as the core sees it. -/
def obsApp (obj : Core.Expr) (acc : String) (args : List Core.Expr) : Core.Expr :=
  if args.isEmpty then .obs obj acc else .app (.obs obj acc) args

def elabTests : List (String × Bool) :=
  [ -- atoms
    ("elab: integer", elabIs "kad = 0 ." "kad" (.int 0)),
    ("elab: negative integer", elabIs "kad = -3 ." "kad" (.int (-3))),
    ("elab: variable", elabIs "be = 0 . kad = be ." "kad" (.var "be")),
    ("elab: forward reference", elabIs "kad = be . be = 0 ." "kad" (.var "be")),
    -- a definition with parameters binds a lambda (Q11)
    ("elab: parameters become a lambda",
      elabIs "kad ba = ba ." "kad" (.lam ["ba"] (.var "ba"))),
    ("elab: two parameters",
      elabIs "kad ba be = be ." "kad" (.lam ["ba", "be"] (.var "be"))),
    ("elab: lambda parameter scope",
      elabIs "kad = \\ba -> \\be -> ba ." "kad"
        (.lam ["ba"] (.lam ["be"] (.var "ba")))),
    -- the codata literal, and `#` as the literal's own node
    ("elab: literal", elabIs "kad = { # kansa = 0 ; # resta = # } ." "kad"
        (lit [("kansa", .int 0), ("resta", .self)])),
    ("elab: literal is not reordered", elabIs "kad = { # resta = 1 ; # kansa = 2 } ." "kad"
        (lit [("resta", .int 1), ("kansa", .int 2)])),
    -- `#` inside a lambda inside a literal still names the literal
    ("elab: self under a lambda", elabIs "kad = { # panva = \\ban -> # } ." "kad"
        (lit [("panva", .lam ["ban"] .self)])),
    -- a nested literal introduces a nearer `#`
    ("elab: nested literal", elabIs "kad = { # panva = { # kansa = # } } ." "kad"
        (lit [("panva", lit [("kansa", .self)])])),
    ("elab: both kinds of self",
      elabIs "kad = { # kansa = # ; # resta = { # kansa = # } } ." "kad"
        (lit [("kansa", .self), ("resta", lit [("kansa", .self)])])),
    -- the bridi: projection, then application (Q11)
    ("elab: single observation", elabIs "be = 0 . kad = be kansa ." "kad"
        (obsApp (.var "be") "kansa" [])),
    ("elab: observation with one argument", elabIs "kad = 1 sumta 2 ." "kad"
        (obsApp (.int 1) "sumta" [.int 2])),
    ("elab: observation with two arguments", elabIs "be = 0 . kad = 1 sumta be 3 ." "kad"
        (obsApp (.int 1) "sumta" [.var "be", .int 3])),
    ("elab: accessor before the object", elabIs "be = 0 . kad = kansa be 3 ." "kad"
        (obsApp (.var "be") "kansa" [.int 3])),
    ("elab: nested bridi", elabIs "be = 0 . kad = (be kansa) sumta 1 ." "kad"
        (obsApp (obsApp (.var "be") "kansa" []) "sumta" [.int 1])),
    ("elab: observation in a clause body",
      elabIs "kad = { # kansa = 1 sumta 2 } ." "kad"
        (lit [("kansa", obsApp (.int 1) "sumta" [.int 2])])),
    -- the other core forms
    ("elab: choice", elabIs "kad = 1 | 2 ." "kad" (.choice (.int 1) (.int 2))),
    ("elab: sequence", elabIs "kad = 1 ; 2 ." "kad" (.seq (.int 1) (.int 2))),
    ("elab: equation", elabIs "kad = 1 = 1 ." "kad" (.eq (.int 1) (.int 1))),
    ("elab: tuple", elabIs "kad = (1, 2) ." "kad" (.tuple [.int 1, .int 2])),
    ("elab: empty tuple", elabIs "kad = () ." "kad" (.tuple [])),
    ("elab: one", elabIs "kad = !{1} ." "kad" (.one (.int 1))),
    ("elab: all", elabIs "kad = *{1} ." "kad" (.all (.int 1))),
    ("elab: fail", elabIs "kad = ~ ." "kad" .fail),
    ("elab: existential", elabIs "kad = ?ba -> ba ." "kad" (.exists "ba" (.var "ba"))),
    -- interfaces and the program entry
    ("elab: interface",
      elabProgramIs "surema { kansa: nili, resta: surema } ."
        (p [{ name := "surema", fields := [("kansa", "nili"), ("resta", "surema")] }] [] none)),
    ("elab: annotation is kept, not checked",
      elabProgramIs "kad : banu = 0 ."
        ({ interfaces := [],
           bindings := [{ name := "kad", ty := some "banu", value := .int 0 }],
           entry := none })),
    ("elab: program entry",
      elabProgramIs "be = 1 . !{ be sumta 2 }"
        (p [] [("be", .int 1)] (some (obsApp (.var "be") "sumta" [.int 2])))),
    ("elab: no program", elabsOk "be = 1 ."),
    -- the checks of §3.4
    ("elab: clause must observe a field",
      rejects "kad = { kad kansa = 0 } ." "must be `#"),
    ("elab: clause field takes no arguments",
      rejects "kad = { # panva ba = ba } ." "takes no arguments"),
    ("elab: duplicate clause",
      rejects "kad = { # kansa = 0 ; # kansa = 1 } ." "duplicate codata clause"),
    ("elab: unresolved name", rejects "kad = ba kansa ." "unresolved name: ba"),
    ("elab: an accessor is not a variable", rejects "kad = kansa ." "unresolved name"),
    ("elab: unresolved name in a literal",
      rejects "kad = { # kansa = ba } ." "unresolved name: ba"),
    ("elab: unresolved name in the entry", rejects "!{ ba kansa }" "unresolved name"),
    ("elab: at most one program", rejects "!{ 1 } . !{ 2 }" "at most one program"),
    ("elab: core round-trip", coreRoundTrip corpus),
    ("elab: core round-trip of atoms", coreRoundTrip "kad = () . be = \\ba -> ba ."),
    ("elab: self outside a literal",
      match Elab.expr { globals := [] } [] false .self with
      | .ok _ => false
      | .error msg => (msg.splitOn "only valid inside").length > 1) ]

end Molfu.Tests
