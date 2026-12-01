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
              | "->" | "\\" | "?" | "!" | "*" | "~" | "|" | "."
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
`kad=kansa#` needs no spaces. Juxtaposing two words without a space produces
one longer word (or an error), never two words. Layout carries no meaning: a
newline is whitespace, and an item ends only at `.`.

## 5.2 Syntax

```
module      ::= item { "." item } [ "." ]

item        ::= definition
              | interface
              | program

definition  ::= term { term } [ ":" type ] [ string ] "=" expr

interface   ::= term "{" fielddecl { "," fielddecl } "}"

fielddecl   ::= field ":" type

type        ::= typeatom { "->" type }          -- "->" is right-associative

typeatom    ::= term
              | "{" fielddecl { "," fielddecl } "}"
              | "(" type ")"                    -- grouping, not a tuple
              | "(" type "," type { "," type } ")"
              | "⊥"

program     ::= "!" "{" expr "}"

expr        ::= eq { ";" expr }                 -- ";" is right-associative

eq          ::= choice [ "=" eq ]               -- "=" is right-associative

choice      ::= bridi { "|" bridi }             -- "|" is right-associative

bridi       ::= atom { atom } [ ":" type ]      -- exactly one atom is field-shaped

atom        ::= primary

primary     ::= term
              | field
              | integer
              | "#"
              | "(" ")"
              | "(" expr ")"
              | "(" expr "," expr { "," expr } ")"
              | literal
              | "?" term "->" expr
              | "!" "{" expr "}"
              | "*" "{" expr "}"
              | "~"
              | "\\" term { "," term } "->" expr

literal     ::= "{" clause { ";" clause } "}"

clause      ::= bridi "=" eq        -- the bridi must be `# f`; checked, not parsed
```

A **bridi** is a juxtaposition with exactly one field-shaped word. That word is
the **accessor** and may stand anywhere in the sequence; the other atoms are its
arguments, in source order. A bridi with two or more atoms is an
**observation**. A single atom is just that atom. Two field-shaped words at one
level is an error: parenthesise the inner bridi.

## 5.3 Notes

- Precedence, tightest first: observation (bridi), `|`, `=`, `;`. `|`, `=` and
  `;` are right-associative. `,` separates tuple elements and lambda
  parameters only.
- There is **no general application**. The only elimination form is a bridi.
  `kad kansa` is the observation of `kansa` at `kad`; a field that is observed
  must be declared by an interface, or be a prelude accessor
  (`docs/04-names.md` §4.10); `1 2 sumta` supplies two arguments;
  `kansa (resta kad)` nests, because the inner bridi is bracketed.
- `(e)` is grouping; `(e1, e2)` is a tuple; `()` is the empty tuple. A
  one-element tuple is written `(e,)` only in the ABI, not in source; `*{…}`
  produces one-element tuples.
- A definition head is a term followed by its parameters. The optional type
  annotation and the optional tag string are part of the head. An interface
  name is a term; its field names are fields.
- `!{…}` at top level is the program's entry. It corresponds to the calculus's
  `Programs ::= one{e}` and must have no free variables.
- An interface declaration `name { field: type, … }` is an item. It is not an
  expression and cannot appear inside one.
- `\x, y -> e` is an abstraction. `?x -> e` is an existential. `~` is failure.
- `.` separates items. It is a token, not layout: a newline does not end an
  item, and `kad = 0 be = 1` is an error, not two items.
- A definition head must be term-shaped. A field-shaped head is not a
  definition; it is a field declaration in an interface. The shape is a grammar
  category, not a readability convention.
- A `term` in a binding position is a word of a **draft**, not a name: no
  identifier can be chosen, any well-shaped word is accepted, and `molfu check`
  reports the name it becomes (`docs/04-names.md` §4.1). A draft is not a
  program, and the grammar says nothing about what its words mean. The same holds
  for the `field` in a clause head and for an accessor in a bridi.
- `:` has two jobs and they never collide. Between a definition head and its
  body it is the definition's annotation (`kad : surema = e`), and inside an
  expression it is an ascription (`0 : nili`). The head is a term, not an
  expression, so the parser can tell them apart. An ascription binds looser
  than juxtaposition and tighter than `|`, so a lambda or a choice must be
  bracketed before it can be ascribed (`(\ban -> e) : nili -> surema`).
- `{ clause ; … }` is a **codata literal**. Its `#` is the object being defined;
  each clause is an observation of `#`, and specifically `# f` — the object is
  `#` and the field takes no arguments (`docs/03-codata.md` §3.4). The literal is an expression, so it can
  be stored, passed, returned, or observed. An interface declaration is an
  item; a literal is an expression. The position decides which brace form is
  meant.
- A codata definition's right side is a literal. The unbraced form
  `kad = kad kansa = 0 ; kad resta = kad` is not a codata definition: its head
  is term-shaped, so it is a definition whose body is a sequence of equations.
- `#` is valid only inside a literal. Outside one it is a parse error.
- A definition head takes parameters; the body is a lambda over them, so
  `head p q = e` names the value `\p, q -> e`. It is a binding, not a call
  form. To call it, put the lambda in a codata field and observe that field with
  arguments: `panen = { # panva = \ban, kot -> … }` is called as
  `panen panva () (ban, ())`. An observation's non-accessor atoms are applied to
  the field's value, and that is the only application in the language. See
  `docs/99-open-questions.md` Q11.

## 5.4 Ambiguities and how they are resolved

| Ambiguity | Resolution |
|---|---|
| `(e)` vs `(e1, e2)` vs `()` | comma presence; `()` is the empty tuple |
| `a b` vs `a . b` | whitespace joins atoms into one bridi; `.` ends the item |
| which word in `a b c` is the accessor | the shape: field-shaped, and exactly one per bridi |
| `-` as comment vs negative integer vs arrow | `--` comment, `-` + digit integer, `->` arrow |
| `a = b ; c` | `=` binds tighter than `;`, so `(a = b) ; c` |
| `a = b | c` | `|` binds tighter than `=`, so `a = (b | c)` |
| `a = b` equation vs clause | the left side: an observation is a clause, a bare term is an equation |
| `{ … }` literal vs interface | position: an item is an interface, an expression is a literal |
| `#` self-reference vs identifier | `#` is an operator; no word is `#` |

## 5.5 Worked parse

```
surema { kansa: nili, resta: surema } .
kad : surema = { # kansa = 0 ; # resta = # } .
!{ kad kansa | (kad resta) kansa }
```

- Three items, separated by `.`. The trailing `.` is optional.
- The first is an interface: `surema` is term-shaped, its two field names are
  field-shaped.
- The second is a definition whose body is a codata literal. Inside it `#` is
  the object being defined. `# kansa = 0` is the clause "the `kansa` of `#` is
  `0`"; `# resta = #` is "the `resta` of `#` is `#` itself".
- The third is the program. Its body is a choice of two bridis. `kad kansa`
  observes the head of `kad`. `(kad resta) kansa` observes the tail and then
  its head. The parentheses are required: `kad resta kansa` would be one bridi
  with two field-shaped words, which is an error.

The literal is an ordinary expression, so the whole definition could have been
written inline, `!{ ({ # kansa = 0 ; # resta = # }) kansa }`, which is the
same observation of an anonymous object.
