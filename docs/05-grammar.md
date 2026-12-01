# 05 — Grammar

## 5.1 Lexical structure

```
vowel       ::= "a" | "e" | "i" | "o" | "u"
consonant   ::= "p" | "b" | "t" | "d" | "k" | "g" | "f" | "v"
              | "s" | "z" | "c" | "j" | "x" | "m" | "n" | "l" | "r"
syllable    ::= consonant vowel

word        ::= predicate | name
predicate   ::= consonant vowel { syllable }
                [ consonant consonant vowel ]  -- at most one internal pair
                { syllable }
name        ::= consonant vowel { syllable }
                [ consonant consonant vowel ]  -- at most one internal pair
                { syllable }
                consonant                     -- final consonant

integer     ::= [ "-" ] digit { digit }
string      ::= '"' { character } '"'
operator    ::= "=" | ";" | "," | ":" | "(" | ")" | "{" | "}"
              | "->" | "\\" | "?" | "!" | "*" | "~"
```

`-` is not an operator on its own: it appears only in `->`, in the `--` comment
introducer, and in a negative integer. `predicate` and `name` are disjoint by
their final letter, so a word's shape is decided by its last character.

There are **no reserved words**. Every word is an identifier. The parser
separates words from operators and never asks whether a word is a keyword.

The lexer is a maximal-munch loop:

- A maximal run of letters is a **word**. It must match `predicate` or `name`;
  a run that breaks the shape rules is a lexical error.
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

definition  ::= word { word } [ ":" type ] [ string ] "=" expr

interface   ::= predicate "{" field { "," field } "}"

field       ::= predicate ":" type

type        ::= predicate
              | "{" field { "," field } "}"
              | "(" type { "," type } ")"
              | "⊥"

program     ::= "!" "{" expr "}"

expr        ::= eq { ";" expr }                 -- ";" is right-associative

eq          ::= choice [ "=" eq ]               -- "=" is right-associative

choice      ::= atom { atom }

atom        ::= primary { "(" expr { "," expr } ")" }

primary     ::= word
              | integer
              | "(" expr ")"
              | "(" expr "," expr { "," expr } ")"
              | "?" word "->" expr
              | "!" "{" expr "}"
              | "*" "{" expr "}"
              | "~"
              | "\\" word { "," word } "->" expr
```

## 5.3 Notes

- Precedence, tightest first: application, choice, `=`, `;`. `;` and `=` are
  right-associative. `,` separates arguments.
- `(e)` is grouping; `(e1, e2)` is a tuple. A one-element tuple is written
  `(e,)` only in the ABI, not in source; `*{…}` produces one-element tuples.
- A definition head is a word followed by its parameters. The optional type
  annotation and the optional tag string are part of the head. An interface
  name and its field names are predicate-shaped; a definition may use either
  shape.
- `!{…}` at top level is the program's entry. It corresponds to the calculus's
  `Programs ::= one{e}` and must have no free variables.
- An interface declaration `name { field: type, … }` is an item. It is not an
  expression and cannot appear inside one.
- `\x, y -> e` is an abstraction. `?x -> e` is an existential. `~` is failure.
- Application is curried: `f(a, b)` is `f(a)(b)`. Application is postfix and
  left-associative: `f(a)(b)` is `(f(a))(b)`.
- A definition head may use either word shape. The shape is a readability
  convention, not a grammar category.

## 5.4 Ambiguities and how they are resolved

| Ambiguity | Resolution |
|---|---|
| `(e)` vs `(e, e)` | comma presence |
| `f(x)` application vs `f (x)` choice | whitespace is significant: no space means application |
| `a b` choice vs `a` then `b` | choice; use `;` to sequence |
| `-` as comment vs negative integer vs arrow | `--` comment, `-` + digit integer, `->` arrow |
| `a = b ; c` | `=` binds tighter than `;`, so `(a = b) ; c` |
| `a = b c` | choice binds tighter than `=`, so `a = (b c)` |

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
