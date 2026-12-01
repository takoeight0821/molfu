/-
Molfu's words.

Every letter run is an identifier. A word's *shape* is decided by its
spelling: `field` when it ends in a vowel and contains exactly one internal
consonant pair, `term` otherwise. See `docs/01-words.md`.
-/

namespace Molfu

/-- The two word shapes. -/
inductive Shape where
  /-- A label that is observed. `C V (CV)* CCV (CV)*` (ends in a vowel). -/
  | field
  /-- A value that is bound. Everything else. -/
  | term
  deriving DecidableEq, Repr

/-- A lexical word: its spelling and its shape. -/
structure Word where
  text : String
  shape : Shape
  deriving DecidableEq, Repr

/-- The five vowels. -/
def isVowel (c : Char) : Bool :=
  match c with
  | 'a' | 'e' | 'i' | 'o' | 'u' => true
  | _ => false

/-- The seventeen consonants. There is no `h`, no `y`, no apostrophe. -/
def isConsonant (c : Char) : Bool :=
  match c with
  | 'p' | 'b' | 't' | 'd' | 'k' | 'g' | 'f' | 'v' | 's' | 'z'
  | 'c' | 'j' | 'x' | 'm' | 'n' | 'l' | 'r' => true
  | _ => false

def isLetter (c : Char) : Bool := isVowel c || isConsonant c

def isDigit (c : Char) : Bool :=
  match c with
  | '0' | '1' | '2' | '3' | '4' | '5' | '6' | '7' | '8' | '9' => true
  | _ => false

/--
Validate a maximal run of letters and return its shape.

The accepted form is `C V (CV)* [CCV] (CV)* [C]`, with at most one `CC`
pair. The word is `field`-shaped when it ends on a vowel *and* used exactly
one pair; every other valid word is `term`-shaped.
-/
def shapeOf (s : String) : Except String Shape :=
  match s.toList with
  | c0 :: c1 :: rest =>
      if isConsonant c0 == false then
        .error s!"word {s}: must start with a consonant"
      else if isVowel c1 == false then
        .error s!"word {s}: the first consonant must be followed by a vowel"
      else
        go s rest 0
  | _ => .error s!"word {s}: a word needs at least a consonant and a vowel"
where
  go (s : String) : List Char → Nat → Except String Shape
    | [], pairs => .ok (if pairs == 1 then .field else .term)
    | [c], _ =>
        if isConsonant c then .ok .term
        else .error s!"word {s}: the last character must be a consonant"
    | c :: c2 :: rest, pairs =>
        if isVowel c then
          .error s!"word {s}: two vowels in a row"
        else if isConsonant c == false then
          .error s!"word {s}: unexpected character '{c}'"
        else if isVowel c2 then
          go s rest pairs
        else if isConsonant c2 then
          if pairs != 0 then
            .error s!"word {s}: more than one internal consonant pair"
          else
            match rest with
            | v :: rest' =>
                if isVowel v then go s rest' (pairs + 1)
                else .error s!"word {s}: a consonant pair must be followed by a vowel"
            | [] => .error s!"word {s}: a consonant pair must be followed by a vowel"
        else
          .error s!"word {s}: unexpected character '{c2}'"

end Molfu
