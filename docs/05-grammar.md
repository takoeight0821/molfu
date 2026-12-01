# 05 — Grammar

## 5.1 Lexical structure

```
vowel       ::= "a" | "e" | "i" | "o" | "u"
consonant   ::= "p" | "b" | "t" | "d" | "k" | "g" | "f" | "v"
              | "s" | "z" | "c" | "j" | "x" | "m" | "n" | "l" | "r"
syllable    ::= consonant vowel

particle    ::= vowel { letter }              -- vowel-initial
              | consonant vowel               -- or exactly CV
predicate   ::= consonant vowel { syllable }
                [ consonant consonant vowel ]  -- at most one internal pair
                { syllable }
name        ::= consonant vowel { syllable }
                [ consonant consonant vowel ]  -- at most one internal pair
                { syllable }
                consonant                     -- final consonant

integer     ::= [ "-" ] digit { digit }
string      ::= '"' { character } '"'
```

The lexer is a maximal-munch loop over letter runs:

- A run that starts with a vowel is a particle.
- A run that starts with a consonant is read as syllables. A consonant that is
  followed by a vowel starts a syllable. A consonant followed by a consonant
  followed by a vowel is an internal pair (at most one per word). A consonant
  followed by anything else is the final consonant and ends the word.
- The word is a **predicate** if it ends with a vowel, a **name** if it ends
  with a consonant. A run that violates the shape rules is a lexical error.

Whitespace separates words. Two words without whitespace are one word. Comments
run from `--` to the end of the line.

## 5.2 Syntax

```
module      ::= { item } [ program ]

item        ::= definition
              | interface

definition  ::= "la" name { name } [ ":" type ] [ string ] "=" expr

interface   ::= "ka" predicate "(" field { "," field } ")"
field       ::= predicate ":" type

type        ::= predicate
              | "(" type { "," type } ")"
              | "⊥"

program     ::= "pa" "(" expr ")"

expr        ::= choice [ ";" expr ]         -- ";" is right-associative

choice      ::= atom { atom }

atom        ::= name
              | integer
              | "(" expr ")"
              | "(" expr "," expr { "," expr } ")"
              | "du" "(" expr "," expr ")"
              | "da" "(" name "," expr ")"
              | "pa" "(" expr ")"
              | "ro" "(" expr ")"
              | "no"
              | "lo" name { "," name } "ku" expr
              | atom "(" expr { "," expr } ")"
```

## 5.3 Notes

- `;` binds looser than choice. Choice binds looser than application.
  `;` is right-associative: `a ; b ; c` is `a ; (b ; c)`.
- `(e)` is grouping; `(e1, e2)` is a tuple. A one-element tuple is written
  `(e,)` only in the ABI, not in source; `all` produces one-element tuples.
- `la` introduces a definition. Its parameters are names. The optional type
  annotation and the optional tag string are part of the definition head.
- `pa(...)` at top level is the program's entry. It corresponds to the
  calculus's `Programs ::= one{e}` and must have no free variables.
- `ka` declares a codata interface. It is not an expression and cannot appear
  inside one.
- `lo ... ku` is an abstraction. `lo x, y ku e` is `λx. λy. e`.
- Application is curried: `f(a, b)` is `f(a)(b)`.
- `du(a, b)` is an equation. `da(x, e)` is an existential. `no` is failure.
- Field and type names are predicate words. Everything the user binds is a name
  word.

## 5.4 Ambiguities and how they are resolved

| Ambiguity | Resolution |
|---|---|
| `la` as a particle vs. the start of a longer word | maximal munch; whitespace separates |
| `(e)` vs. `(e, e)` | comma presence |
| `f(x)` application vs. `f (x)` choice | whitespace is significant: no space means application |
| `a b` choice vs. `a` then `b` | choice; use `;` to sequence |
| `-` as comment vs. negative integer | `--` starts a comment; a single `-` starts a number |

## 5.5 Worked parse

```
la panen ban kot = (du(ban, ()) ; kot)  (du(ban, (vun, tam)) ; (vun, panen(tam, kot)))

pa(da(ban, panen((), (ban, ()))))
```

- The definition head is `la panen ban kot =`.
- The body is a choice of two sequences. Each sequence is parenthesized:
  `du(ban, ()) ; kot` and `du(ban, (vun, tam)) ; (vun, panen(tam, kot))`. The
  parentheses are required, because `;` binds looser than choice.
- The program is `pa(da(ban, panen((), (ban, ()))))`: one existential binding
  `ban`, then an application of `panen` to two tuples.

Note that `du(ban, ())` binds `ban` to the empty tuple; `du(ban, (vun, tam))`
binds `ban` to a pair. Since both are in a choice, `panen` tries the first, then
the second. That is pattern matching, without a pattern-matching form.
