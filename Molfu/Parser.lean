/-
A hand-written recursive-descent parser.

The grammar has no reserved words, so the parser only separates words from
operators. Whitespace matters in exactly one place: `f(x)` is one token
sequence, `f (x)` is two atoms. Since application is gone, that distinction no
longer changes the meaning of a postfix form; it is kept in the token so that
the parser can reject a spaced `(` in head position if it ever needs to.

A *bridi* is a juxtaposition with exactly one field-shaped word, the accessor.
See `docs/05-grammar.md`.
-/

import Molfu.Syntax
import Molfu.Lexer

namespace Molfu

structure ParseError where
  pos : Nat
  msg : String
  deriving Repr

structure P where
  toks : Array Token
  pos : Nat
  inLiteral : Bool

abbrev M := StateT P (Except ParseError)

/- `partial` definitions need a value to fall back on. -/
instance : Inhabited Ty := ⟨.bottom⟩
instance : Inhabited Expr := ⟨.fail⟩
instance : Inhabited Word := ⟨{ text := "ba", shape := .term }⟩

def runParser {α : Type} (toks : Array Token) (p : M α) : Except ParseError α :=
  match p.run ⟨toks, 0, false⟩ with
  | .ok (a, _) => .ok a
  | .error e => .error e

/-- The next token, without consuming it. -/
def peek? : M (Option Token) := do
  let st ← get
  pure st.toks[st.pos]?

def bump : M Unit := modify fun st => { st with pos := st.pos + 1 }

def consume? : M (Option Token) := do
  let t ← peek?
  bump
  pure t

def failHere {α : Type} (msg : String) : M α := do
  let st ← get
  throw (⟨st.pos, msg⟩ : ParseError)

def expectOp (o : Op) : M Unit := do
  match ← consume? with
  | some t =>
      match t.kind with
      | .op o' => if o' = o then pure () else failHere s!"expected {o.text}, found {describe t.kind}"
      | k => failHere s!"expected {o.text}, found {describe k}"
  | none => failHere s!"expected {o.text}, found end of input"

def nextIsOp (o : Op) : M Bool := do
  match ← peek? with
  | some t => pure (match t.kind with | .op o' => o' = o | _ => false)
  | none => pure false

def peekWord? : M (Option Word) := do
  match ← peek? with
  | some t => pure (match t.kind with | .word w => some w | _ => none)
  | none => pure none

/-- True for a bare field-shaped word. -/
def isFieldWord : Expr → Bool
  | .var w => w.shape == .field
  | _ => false

/-- Can this token start an atom? -/
def startsAtom : TokenKind → Bool
  | .word _ => true
  | .int _ => true
  | .op .hash => true
  | .op .lparen => true
  | .op .lbrace => true
  | .op .question => true
  | .op .bang => true
  | .op .star => true
  | .op .tilde => true
  | .op .backslash => true
  | _ => false

/-- A term-shaped word, used by `?x -> e` and `\x -> e`. -/
def parseParam (what : String) : M Word := do
  match ← consume? with
  | some t =>
      match t.kind with
      | .word w =>
          if w.shape == .term then pure w
          else failHere s!"{what} must be term-shaped, but {w.text} is field-shaped"
      | k => failHere s!"expected {what}, found {describe k}"
  | none => failHere s!"expected {what}, found end of input"

partial def parseParamsComma (what : String) : M (List Word) := do
  let p ← parseParam what
  if ← nextIsOp .comma then do
    bump
    let rest ← parseParamsComma what
    pure (p :: rest)
  else pure [p]

mutual

  /-- `expr ::= eq { ";" expr }` -/
  partial def parseExpr : M Expr := parseSeq

  partial def parseSeq : M Expr := do
    let a ← parseEq
    if ← nextIsOp .semi then do
      bump
      let b ← parseSeq
      pure (.seq a b)
    else pure a

  partial def parseEq : M Expr := do
    let a ← parseChoice
    if ← nextIsOp .eq then do
      bump
      let b ← parseEq
      pure (.eq a b)
    else pure a

  /-- `choice ::= bridi { "|" bridi }` -/
  partial def parseChoice : M Expr := do
    let a ← parseBridi
    if ← nextIsOp .bar then do
      bump
      let b ← parseChoice
      pure (.choice a b)
    else pure a

  /-- `bridi ::= atom { atom } [ ":" type ]`, with exactly one field-shaped
  word. The ascription binds looser than juxtaposition and tighter than `|`. -/
  partial def parseBridi : M Expr := do
    let e ← parseJuxtaposition
    if ← nextIsOp .colon then do
      bump
      let ty ← parseType
      pure (.annot e ty)
    else pure e

  partial def parseJuxtaposition : M Expr := do
    let es ← parseAtoms
    match es with
    | [] => failHere "expected an expression"
    | [e] => pure e
    | _ =>
        match es.filter isFieldWord with
        | [.var w] => pure (.obs w (es.filter fun e => isFieldWord e == false))
        | [] => failHere "a juxtaposition needs exactly one field-shaped word (the accessor)"
        | _ => failHere "more than one field-shaped word; parenthesise the inner observation"

  partial def parseAtoms : M (List Expr) := do
    match ← peek? with
    | some t =>
        if startsAtom t.kind then do
          let e ← parsePrimary
          let rest ← parseAtoms
          pure (e :: rest)
        else pure []
    | none => pure []

  partial def parsePrimary : M Expr := do
    let st ← get
    match ← consume? with
    | none => failHere "expected an expression, found end of input"
    | some t =>
        match t.kind with
        | .word w => pure (.var w)
        | .int n => pure (.int n)
        | .op .hash =>
            if st.inLiteral then pure .self
            else failHere "'#' is only valid inside a codata literal"
        | .op .lparen => parseParenBody
        | .op .lbrace => parseLiteralBody
        | .op .question => do
            let w ← parseParam "an existential variable"
            expectOp .arrow
            let b ← parseExpr
            pure (.exists w b)
        | .op .bang => do
            expectOp .lbrace
            let e ← parseExpr
            expectOp .rbrace
            pure (.one e)
        | .op .star => do
            expectOp .lbrace
            let e ← parseExpr
            expectOp .rbrace
            pure (.all e)
        | .op .tilde => pure .fail
        | .op .backslash => do
            let ps ← parseParamsComma "a lambda parameter"
            expectOp .arrow
            let b ← parseExpr
            pure (.lam ps b)
        | k => failHere s!"expected an expression, found {describe k}"

  /-- After `(`: either `()` or `(e)` or `(e, e, …)`. -/
  partial def parseParenBody : M Expr := do
    if ← nextIsOp .rparen then do
      bump
      pure (.tuple [])
    else do
      let e ← parseExpr
      if ← nextIsOp .comma then do
        bump
        let rest ← parseTupleRest
        expectOp .rparen
        pure (.tuple (e :: rest))
      else do
        expectOp .rparen
        pure e

  partial def parseTupleRest : M (List Expr) := do
    let e ← parseExpr
    if ← nextIsOp .comma then do
      bump
      let rest ← parseTupleRest
      pure (e :: rest)
    else pure [e]

  /-- After `{`: `clause { ";" clause } "}"`. -/
  partial def parseLiteralBody : M Expr := do
    let old ← (fun st => st.inLiteral) <$> get
    modify fun st => { st with inLiteral := true }
    let cs ← parseClauses
    expectOp .rbrace
    modify fun st => { st with inLiteral := old }
    pure (.literal cs)

  partial def parseClauses : M (List (Expr × Expr)) := do
    let c ← parseClause
    if ← nextIsOp .semi then do
      bump
      let rest ← parseClauses
      pure (c :: rest)
    else pure [c]

  partial def parseClause : M (Expr × Expr) := do
    let lhs ← parseBridi
    match lhs with
    | .obs _ _ => pure ()
    | _ => failHere "a codata clause must observe a field"
    expectOp .eq
    let rhs ← parseEq
    pure (lhs, rhs)

/-- Zero or more term-shaped words, for a definition head. -/
partial def parseParamsSpace : M (List Word) := do
  match ← peekWord? with
  | some w =>
      if w.shape == .term then do
        bump
        let rest ← parseParamsSpace
        pure (w :: rest)
      else failHere s!"{w.text} is field-shaped; a parameter must be term-shaped"
  | none => pure []

/-- `type ::= typeatom { "->" type }`: the arrow is right-associative. -/
partial def parseType : M Ty := do
  let a ← parseTypeAtom
  if ← nextIsOp .arrow then do
    bump
    let b ← parseType
    pure (.arrow a b)
  else pure a

partial def parseTypeAtom : M Ty := do
  match ← consume? with
  | none => failHere "expected a type, found end of input"
  | some t =>
      match t.kind with
      | .word w => pure (.name w)
      | .op .lbrace => do
          let fs ← parseFieldDecls
          expectOp .rbrace
          pure (.record fs)
      | .op .lparen => do
          -- `(T)` is grouping, `(T, …)` a tuple type.
          let t1 ← parseType
          if ← nextIsOp .comma then do
            -- `parseTypeRest` consumes the comma itself.
            let rest ← parseTypeRest
            expectOp .rparen
            pure (.tuple (t1 :: rest))
          else do
            expectOp .rparen
            pure t1
      | .op .bottom => pure .bottom
      | k => failHere s!"expected a type, found {describe k}"

partial def parseTypeRest : M (List Ty) := do
  if ← nextIsOp .comma then do
    bump
    let t ← parseType
    let rest ← parseTypeRest
    pure (t :: rest)
  else pure []

partial def parseFieldDecl : M (Word × Ty) := do
  match ← consume? with
  | none => failHere "expected a field name, found end of input"
  | some t =>
      match t.kind with
      | .word w =>
          if w.shape == .field then do
            expectOp .colon
            let ty ← parseType
            pure (w, ty)
          else failHere s!"{w.text} is term-shaped; a field name must be field-shaped"
      | k => failHere s!"expected a field name, found {describe k}"

partial def parseFieldDecls : M (List (Word × Ty)) := do
  let f ← parseFieldDecl
  if ← nextIsOp .comma then do
    bump
    let rest ← parseFieldDecls
    pure (f :: rest)
  else pure [f]

end

partial def parseItem : M Item := do
  match ← consume? with
  | none => failHere "expected an item, found end of input"
  | some t =>
      match t.kind with
      | .op .bang => do
          expectOp .lbrace
          let e ← parseExpr
          expectOp .rbrace
          pure (.program e)
      | .word w =>
          if w.shape != .term then
            failHere s!"{w.text} is field-shaped; a definition head must be term-shaped"
          else if ← nextIsOp .lbrace then do
            bump
            let fs ← parseFieldDecls
            expectOp .rbrace
            pure (.iface w fs)
          else do
            let params ← parseParamsSpace
            let ty ← if ← nextIsOp .colon then do
                        bump
                        some <$> parseType
                      else pure none
            let tag ← match ← peek? with
              | some t' =>
                  match t'.kind with
                  | .str s => do
                      bump
                      pure (some s)
                  | _ => pure none
              | none => pure none
            expectOp .eq
            let body ← parseExpr
            pure (.defn w params ty tag body)
      | k => failHere s!"expected an item, found {describe k}"

partial def parseItems : M (List Item) := do
  match ← peek? with
  | none => pure []
  | some t =>
      match t.kind with
      | .eof => pure []
      | _ => do
          let item ← parseItem
          match ← peek? with
          | none => pure [item]
          | some t' =>
              match t'.kind with
              | .op .dot => do
                  bump
                  let rest ← parseItems
                  pure (item :: rest)
              | .eof => pure [item]
              | _ => failHere s!"expected '.' between items, found {describe t'.kind}"

partial def parseModule : M Module := do
  let items ← parseItems
  pure ⟨items⟩

/-- Parse a whole source text. -/
def parse (src : String) : Except String Module :=
  match lex src with
  | .error e => .error s!"{e.pos}: {e.msg}"
  | .ok toks =>
      match runParser toks parseModule with
      | .error e => .error s!"{e.pos}: {e.msg}"
      | .ok m => .ok m

end Molfu
