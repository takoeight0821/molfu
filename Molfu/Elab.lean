/-
Elaboration: surface syntax to the core calculus.

The surface has two forms the core does not: the codata literal and the bridi.
Elaboration turns the literal into a `codata` node (whose clause bodies are
closed over it, so `#` needs no substitution) and splits the bridi into a
projection plus an application:

    a f b c   ⇒   (a f)⟨b, c⟩

That split is the whole content of Q11: application exists in the core, but it
is only ever the tail of an observation.

Elaboration is also where the checks that need no types live:

* a codata clause observes a field of `#` and takes no arguments,
* one clause per accessor in a literal,
* `#` only inside a literal,
* every name resolves to a binder or a top-level definition.

Types are not checked: v0 keeps them as annotations (`docs/00-overview.md` N4).
`docs/03-codata.md` §3.3–§3.7.
-/

import Molfu.Core
import Molfu.Parser
import Molfu.Syntax

namespace Molfu
namespace Elab

open Molfu (Expr Ty Item Module Word)

/-- What a variable may refer to. -/
structure Ctx where
  /-- Top-level definitions and interfaces. A body may mention any of them, in
  any order, because a module is not a sequence of bindings but a set. -/
  globals : List String

/-- `some s` when `s` is a local binder. Locals are nearest-first. -/
def isLocal (locals : List String) (s : String) : Bool := locals.contains s

/-- Elaborate an expression.

`inLiteral` is true inside a codata literal; it exists only to reject `#`
outside one. The parser already enforces that, but elaboration should be total
over the AST rather than over the parser's behaviour. -/
partial def expr (ctx : Ctx) (locals : List String) (inLiteral : Bool) (e : Expr) :
    Except String Core.Expr :=
  match e with
  | .var w =>
      if isLocal locals w.text || ctx.globals.contains w.text then
        pure (.var w.text)
      else
        throw s!"unresolved name: {w.text}"
  | .int n => pure (.int n)
  | .self =>
      if inLiteral then pure .self
      else throw "'#' is only valid inside a codata literal"
  | .tuple es => do
      let es' ← es.mapM (expr ctx locals inLiteral)
      pure (.tuple es')
  | .seq a b => return .seq (← expr ctx locals inLiteral a) (← expr ctx locals inLiteral b)
  | .eq a b => return .eq (← expr ctx locals inLiteral a) (← expr ctx locals inLiteral b)
  | .choice a b =>
      return .choice (← expr ctx locals inLiteral a) (← expr ctx locals inLiteral b)
  | .lam ps b => do
      let names := ps.map (·.text)
      let body ← expr ctx (names.reverse ++ locals) inLiteral b
      pure (.lam names body)
  | .exists w b => do
      let body ← expr ctx (w.text :: locals) inLiteral b
      pure (.exists w.text body)
  | .one e => return .one (← expr ctx locals inLiteral e)
  | .all e => return .all (← expr ctx locals inLiteral e)
  | .fail => pure .fail
  -- An ascription is surface syntax only; the core has no types
  -- (`docs/03-codata.md` §3.7). It still takes part in the name hash.
  | .annot e _ => expr ctx locals inLiteral e
  | .obs acc args =>
      -- The first atom is the object; the rest are applied to the projection.
      -- An accessor with no object is a clause head, not an expression.
      match args with
      | [] => throw "an observation needs a subject"
      | o :: rest => do
          let obj ← expr ctx locals inLiteral o
          let args' ← rest.mapM (expr ctx locals inLiteral)
          if args'.isEmpty then pure (.obs obj acc.text)
          else pure (.app (.obs obj acc.text) args')
  | .literal cs => do
      let mut clauses : List (String × Core.Expr) := []
      let mut seen : List String := []
      for (head, body) in cs do
        match head with
        | .obs acc args =>
            -- The only clause head is `# f`: the object is `#` and the accessor
            -- takes no arguments, so `args` is exactly `[#]`.
            match args with
            | [.self] => pure ()
            | _ =>
                throw s!"a codata clause must be `# {acc.text} = …`; \
                  the field of # takes no arguments"
            if seen.contains acc.text then
              throw s!"duplicate codata clause for {acc.text}"
            let body' ← expr ctx locals true body
            clauses := clauses ++ [(acc.text, body')]
            seen := acc.text :: seen
        | _ => throw "a codata clause must observe a field"
      return .codata clauses

/-- Elaborate a module. -/
def module (m : Module) : Except String Core.Program := do
  let globals := m.items.flatMap fun item =>
    match item with
    | .defn head _ _ _ _ => [head.text]
    | .iface name _ => [name.text]
    | .program _ => []
  let ctx : Ctx := { globals }
  let mut interfaces : List Core.Interface := []
  let mut bindings : List Core.Binding := []
  let mut entry : Option Core.Expr := none
  for item in m.items do
    match item with
    | .defn head params ty _ body => do
        let names := params.map (·.text)
        let body' ← expr ctx names.reverse false body
        let value := if names.isEmpty then body' else .lam names body'
        bindings := bindings ++ [{ name := head.text, ty := ty.map Ty.render, value }]
    | .iface name fields =>
        interfaces := interfaces ++
          [{ name := name.text, fields := fields.map fun (f, t) => (f.text, t.render) }]
    | .program body => do
        match entry with
        | some _ => throw "a module has at most one program"
        | none => entry := some (← expr ctx [] false body)
  pure { interfaces, bindings, entry }

/-- Elaborate source text. -/
def runSource (src : String) : Except String Core.Program := do
  module (← Molfu.parse src)

end Elab
end Molfu
