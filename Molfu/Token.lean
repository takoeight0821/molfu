/-
Tokens. molfu has no reserved words: every word is an identifier, and the
whole syntax is carried by operators. See `docs/02-core.md` and
`docs/05-grammar.md`.
-/

import Molfu.Word

namespace Molfu

/-- The operator alphabet. -/
inductive Op where
  | hash
  | eq
  | semi
  | comma
  | colon
  | lparen
  | rparen
  | lbrace
  | rbrace
  | arrow
  | backslash
  | question
  | bang
  | star
  | tilde
  | bar
  | dot
  | bottom
  deriving DecidableEq, Repr

/-- The source spelling of an operator. -/
def Op.text : Op → String
  | .hash => "#"
  | .eq => "="
  | .semi => ";"
  | .comma => ","
  | .colon => ":"
  | .lparen => "("
  | .rparen => ")"
  | .lbrace => "{"
  | .rbrace => "}"
  | .arrow => "->"
  | .backslash => "\\"
  | .question => "?"
  | .bang => "!"
  | .star => "*"
  | .tilde => "~"
  | .bar => "|"
  | .dot => "."
  | .bottom => "⊥"

/-- A single-character operator, if `c` is one. `->` is lexed separately. -/
def opOf (c : Char) : Option Op :=
  match c with
  | '#' => some .hash
  | '=' => some .eq
  | ';' => some .semi
  | ',' => some .comma
  | ':' => some .colon
  | '(' => some .lparen
  | ')' => some .rparen
  | '{' => some .lbrace
  | '}' => some .rbrace
  | '\\' => some .backslash
  | '?' => some .question
  | '!' => some .bang
  | '*' => some .star
  | '~' => some .tilde
  | '|' => some .bar
  | '.' => some .dot
  | '⊥' => some .bottom
  | _ => none

inductive TokenKind where
  | word (w : Word)
  | int (n : Int)
  | str (s : String)
  | op (o : Op)
  | eof
  deriving DecidableEq, Repr

structure Token where
  kind : TokenKind
  /-- True when whitespace or a comment immediately precedes the token. This is
  how `f(x)` and `f (x)` keep different meanings. -/
  spaced : Bool
  pos : Nat
  deriving Repr

/-- A human-readable name for error messages. -/
def describe : TokenKind → String
  | .word w => s!"word {w.text}"
  | .int n => s!"integer {n}"
  | .str s => s!"string \"{s}\""
  | .op o => s!"operator {o.text}"
  | .eof => "end of input"

end Molfu
