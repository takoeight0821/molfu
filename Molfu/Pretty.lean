/-
Printing an AST back to source.

Used by the round-trip tests: `parse` then `render` then `parse` must give the
same tree. The printer is deliberately plain; it is not the language's
formatter.
-/

import Molfu.Syntax

namespace Molfu

/-- Join with a separator, avoiding a dependency on a library helper. -/
def joinWith (sep : String) : List String → String
  | [] => ""
  | [x] => x
  | x :: rest => x ++ sep ++ joinWith sep rest

partial def Ty.render : Ty → String
  | .name w => w.text
  | .record fs => "{" ++ joinWith ", " (fs.map fun (w, t) => s!"{w.text}: {t.render}") ++ "}"
  | .tuple ts => "(" ++ joinWith ", " (ts.map Ty.render) ++ ")"
  -- `->` is right-associative, so only the domain can need brackets.
  | .arrow d c => (match d with | .arrow _ _ => "(" ++ Ty.render d ++ ")" | _ => Ty.render d)
      ++ " -> " ++ Ty.render c
  | .bottom => "⊥"

/-- `p` is the minimum precedence that does not need parentheses. -/
partial def Expr.render (p : Nat) (e : Expr) : String :=
  let s :=
    match e with
    | .var w => w.text
    | .int n => toString n
    | .self => "#"
    | .tuple es => "(" ++ joinWith ", " (es.map (Expr.render 0)) ++ ")"
    | .seq a b => Expr.render 2 a ++ " ; " ++ Expr.render 1 b
    | .eq a b => Expr.render 3 a ++ " = " ++ Expr.render 2 b
    | .choice a b => Expr.render 4 a ++ " | " ++ Expr.render 3 b
    -- Ascription binds looser than juxtaposition, tighter than `|`, so the
    -- ascribed expression is rendered one level in and a nested ascription
    -- gets brackets.
    | .annot e ty => Expr.render 5 e ++ " : " ++ Ty.render ty
    -- The accessor's own position is not kept in the AST, so print it second:
    -- the first atom is the object, as in `kad kansa` and `# kansa`.
    | .obs acc args =>
        match args with
        | [] => acc.text
        | a :: rest => joinWith " " (Expr.render 6 a :: acc.text :: rest.map (Expr.render 6))
    | .lam ps b => "\\" ++ joinWith ", " (ps.map (·.text)) ++ " -> " ++ Expr.render 0 b
    | .exists w b => "?" ++ w.text ++ " -> " ++ Expr.render 0 b
    | .one e => "!{" ++ Expr.render 0 e ++ "}"
    | .all e => "*{" ++ Expr.render 0 e ++ "}"
    | .fail => "~"
    | .literal cs =>
        "{ " ++ joinWith " ; " (cs.map fun (l, r) => Expr.render 5 l ++ " = " ++ Expr.render 2 r) ++ " }"
  if Expr.precedence e < p then "(" ++ s ++ ")" else s

/-- Render an item, including its terminating `.`. -/
partial def Item.render : Item → String
  | .defn head params ty tag body =>
      let tyPart := match ty with | some t => " : " ++ t.render | none => ""
      let tagPart := match tag with | some s => s!" \"{s}\"" | none => ""
      joinWith " " (head.text :: params.map (·.text)) ++ tyPart ++ tagPart
        ++ " = " ++ Expr.render 0 body ++ " ."
  | .iface name fields =>
      name.text ++ " { "
        ++ joinWith ", " (fields.map fun (w, t) => s!"{w.text}: {t.render}") ++ " } ."
  | .program body => "!{" ++ Expr.render 0 body ++ "} ."

def Module.render (m : Module) : String :=
  joinWith "\n" (m.items.map Item.render)

end Molfu
