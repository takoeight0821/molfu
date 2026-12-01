# 05 — Grammar

## 5.1 Lexical structure

```
vowel       ::= "a" | "e" | "i" | "o" | "u"
consonant   ::= "p" | "b" | "t" | "d" | "k" | "g" | "f" | "v"
              | "s" | "z" | "c" | "j" | "x" | "m" | "n" | "l" | "r"
syllable    ::= consonant vowel

word        ::= consonant vowel { syllable }
                [ consonant consonant vowel ]  -- at most one internal pair
                { syllable }
                [ consonant ]                  -- optional final consonant

field       ::= word ending in a vowel with exactly one internal pair
term        ::= word that is not a field

integer     ::= [ "-" ] digit { digit }
string      ::= '"' { character } '"'
operator    ::= "#" | "=" | ";" | "," | ":" | "(" | ")" | "{" | "}"
              | "->" | "\\" | "?" | "!" | "*" | "~"
```

`-` is not an operator on its own: it appears only in `->`, in the `--` comment
introducer, and in a negative integer. `field` and `term` are disjoint by
construction: a word is a field exactly when it ends in a vowel and contains
exactly one internal pair. Every other valid word is a term.

There are **no reserved words**. Every word is an identifier. The parser
separates words from operators and never asks whether a word is a keyword.

The lexer is a maximal-munch loop:

- A maximal run of letters is a **word**. It must match `word`; a run that
  breaks the shape rules is a lexical error. Its shape is then `field` or
  `term`.
- A maximal run of operator characters is an **operator**, matched longest
  first (`->` before `-`).
- `--` starts a comment that runs to the end of the line. A single `-` followed
  by a digit starts a negative integer; a `-` followed by `>` is `->`.
- `"` starts a string literal, which runs to the next `"`.

Whitespace separates two adjacent words. Operators are self-delimiting, so
`a=b` and `panen(ban)` need no spaces. Juxtaposing two words without a space
produces one longer word (or an error), never two words.

## 5.2 Syntax

```
module      ::= { item } [ program ]

item        ::= definition
              | interface

definition  ::= term { term } [ ":" type ] [ string ] "=" expr

interface   ::= term "{" fielddecl { "," fielddecl } "}"

fielddecl   ::= field ":" type

type        ::= term
              | "{" fielddecl { "," fielddecl } "}"
              | "(" type { "," type } ")"
              | "⊥"

program     ::= "!" "{" expr "}"

expr        ::= eq { ";" expr }                 -- ";" is right-associative

eq          ::= choice [ "=" eq ]               -- "=" is right-associative

choice      ::= atom { atom }

atom        ::= primary { "(" expr { "," expr } ")" }

primary     ::= term
              | field
              | integer
              | "#"
              | "(" expr ")"
              | "(" expr "," expr { "," expr } ")"
              | literal
              | "?" term "->" expr
              | "!" "{" expr "}"
              | "*" "{" expr "}"
              | "~"
              | "\\" term { "," term } "->" expr

literal     ::= "{" clause { ";" clause } "}"

clause      ::= observation "=" eq

observation ::= field "(" ( "#" | observation ) ")"
```

## 5.3 Notes

- Precedence, tightest first: application, choice, `=`, `;`. `;` and `=` are
  right-associative. `,` separates arguments.
- `(e)` is grouping; `(e1, e2)` is a tuple. A one-element tuple is written
  `(e,)` only in the ABI, not in source; `*{…}` produces one-element tuples.
- A definition head is a term followed by its parameters. The optional type
  annotation and the optional tag string are part of the head. An interface
  name is a term; its field names are fields.
- `!{…}` at top level is the program's entry. It corresponds to the calculus's
  `Programs ::= one{e}` and must have no free variables.
- An interface declaration `name { field: type, … }` is an item. It is not an
  expression and cannot appear inside one.
- `\x, y -> e` is an abstraction. `?x -> e` is an existential. `~` is failure.
- Application is curried: `f(a, b)` is `f(a)(b)`. Application is postfix and
  left-associative: `f(a)(b)` is `(f(a))(b)`.
- A definition head must be term-shaped. A field-shaped head is not a
  definition; it is a field declaration in an interface. The shape is a grammar
  category, not a readability convention.
- `{ clause ; … }` is a **codata literal**. Its `#` is the object being defined;
  each clause is an observation of `#`. The literal is an expression, so it can
  be stored, passed, returned, or observed. An interface declaration is an
  item; a literal is an expression. The position decides which brace form is
  meant.
- A codata definition's right side is a literal. The unbraced form
  `kad = kansa(kad) = 0 ; resta(kad) = kad` is not a codata definition: its head
  is term-shaped, so it is a function definition whose body is a sequence of
  equations.
- `#` is valid only inside a literal. Outside one it is a parse error.

## 5.4 Ambiguities and how they are resolved

| Ambiguity | Resolution |
|---|---|
| `(e)` vs `(e, e)` | comma presence |
| `f(x)` postfix vs `f (x)` choice | whitespace is significant: no space means postfix application or observation |
| `a b` choice vs `a` then `b` | choice; use `;` to sequence |
| `-` as comment vs negative integer vs arrow | `--` comment, `-` + digit integer, `->` arrow |
| `a = b ; c` | `=` binds tighter than `;`, so `(a = b) ; c` |
| `a = b c` | choice binds tighter than `=`, so `a = (b c)` |
| `f(x)` application vs observation | head shape: field-shaped head is an observation, term-shaped head is an application |
| `a = b` equation vs clause | left head shape: field-shaped head is a clause, term-shaped head is an equation |
| `{ … }` literal vs interface | position: an item is an interface, an expression is a literal |
| `#` self-reference vs identifier | `#` is an operator; no word is `#` |

## 5.5 Worked parse

```
panen ban kot = (ban = () ; kot)  (ban = (vun, tam) ; (vun, panen(tam, kot)))

!{?ban -> panen((), (ban, ()))}
```

- The definition head is `panen ban kot`.
- The body is a choice of two sequences. Each sequence is parenthesized:
  `ban = () ; kot` and `ban = (vun, tam) ; (vun, panen(tam, kot))`. The
  parentheses are required, because `;` binds looser than choice.
- The program is `!{?ban -> panen((), (ban, ()))}`: one existential binding
  `ban`, then an application of `panen` to two tuples, observed for its first
  value.

Note that `ban = ()` binds `ban` to the empty tuple; `ban = (vun, tam)` binds
`ban` to a pair. Since both are in a choice, `panen` tries the first, then the
second. That is pattern matching, without a pattern-matching form.
