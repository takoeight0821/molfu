/-
The lexer.

A maximal run of letters is a word; its shape is checked. A maximal run of
digits is an integer. Operators are matched one at a time (`->` before `-`),
which keeps `(#)` a sequence of three operators. `--` starts a comment that
runs to the end of the line. See `docs/05-grammar.md` §5.1.
-/

import Molfu.Token

namespace Molfu

structure LexError where
  pos : Nat
  msg : String
  deriving Repr

structure LexState where
  src : Array Char
  pos : Nat
  /-- True when whitespace or a comment immediately precedes the next token. -/
  spaced : Bool
  out : Array Token

/-- The character `i` positions ahead of the cursor, if any. -/
def LexState.at (st : LexState) (i : Nat) : Option Char := st.src[st.pos + i]?

private def digitsToInt (ds : List Char) : Int :=
  ds.foldl (fun acc c => acc * 10 + (c.toNat - '0'.toNat)) 0

private partial def takeLetters (st : LexState) (i : Nat) (acc : List Char) : Nat × List Char :=
  match st.at i with
  | some c => if isLetter c then takeLetters st (i + 1) (c :: acc) else (i, acc.reverse)
  | none => (i, acc.reverse)

private partial def takeDigits (st : LexState) (i : Nat) (acc : List Char) : Nat × List Char :=
  match st.at i with
  | some c => if isDigit c then takeDigits st (i + 1) (c :: acc) else (i, acc.reverse)
  | none => (i, acc.reverse)

/-- Consume up to and including the next newline. -/
private partial def skipComment (st : LexState) (i : Nat) : Nat :=
  match st.at i with
  | some '\n' => i + 1
  | some _ => skipComment st (i + 1)
  | none => i

/-- Consume a string body starting just after the opening quote. -/
private partial def takeString (st : LexState) (i : Nat) (acc : List Char) :
    Except LexError (Nat × List Char) :=
  match st.at i with
  | some '"' => .ok (i + 1, acc.reverse)
  | some c => takeString st (i + 1) (c :: acc)
  | none => .error ⟨st.pos, "unterminated string"⟩

/-- Emit the token starting at the cursor and advance by `len`. -/
private def pushToken (st : LexState) (k : TokenKind) (len : Nat) : LexState :=
  { st with
    pos := st.pos + len
    out := st.out.push { kind := k, spaced := st.spaced, pos := st.pos } }

private partial def loop (st : LexState) : Except LexError (Array Token) :=
  match st.at 0 with
  | none => .ok (st.out.push { kind := .eof, spaced := true, pos := st.pos })
  | some c =>
      if c = ' ' || c = '\n' || c = '\t' || c = '\r' then
        loop { st with pos := st.pos + 1, spaced := true }
      else if c = '-' then
        match st.at 1 with
        | some '-' =>
            loop { st with pos := st.pos + skipComment st 2, spaced := true }
        | some '>' =>
            loop (pushToken st (.op .arrow) 2)
        | some d =>
            if isDigit d then
              let (n, ds) := takeDigits st 1 []
              loop (pushToken st (.int (0 - digitsToInt ds)) n)
            else
              .error ⟨st.pos, "unexpected '-': only --, -> and negative integers use it"⟩
        | none => .error ⟨st.pos, "unexpected end of input after '-'"⟩
      else if isLetter c then
        let (n, ws) := takeLetters st 0 []
        let text := String.ofList ws
        match shapeOf text with
        | .ok shape =>
            loop (pushToken st (.word { text := text, shape := shape }) n)
        | .error msg => .error ⟨st.pos, msg⟩
      else if isDigit c then
        let (n, ds) := takeDigits st 0 []
        loop (pushToken st (.int (digitsToInt ds)) n)
      else if c = '"' then
        match takeString st 1 [] with
        | .ok (n, cs) =>
            loop (pushToken st (.str (String.ofList cs)) n)
        | .error e => .error e
      else
        match opOf c with
        | some o =>
            loop (pushToken st (.op o) 1)
        | none => .error ⟨st.pos, s!"unexpected character '{c}'"⟩

/-- Tokenize a whole source text. -/
def lex (src : String) : Except LexError (Array Token) :=
  loop ⟨src.toList.toArray, 0, true, #[]⟩

end Molfu
