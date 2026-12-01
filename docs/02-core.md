# 02 — The core

The core is the Verse calculus. This document states the calculus, then gives
molfu's surface syntax for it.

## 2.1 Values and results

An expression evaluates to a **sequence of values**, in order. Duplicates are
kept. An expression may also *fail* (yield no values) or get *stuck* (wait for
a variable).

- A value is a variable, an integer, a tuple, a lambda, or a codata object.
- A **head value** is an integer, a tuple, a lambda, or a codata object. A
  variable is a value but not a head value.

```
v   ::= x | hnf
hnf ::= k | ⟨v, …, v⟩ | λx. e | codata
```

## 2.2 Expressions

```
e ::= v                 value
    | e1 ; e2           sequence (right-associative)
    | e1 | e2           choice: all values of e1, then all of e2
    | x = e             equation
    | ∃x. e             existential
    | fail              no values
    | a f               observation: the field f of a
    | ⟨v1, …, vn⟩       tuple
    | one{e}            first value, or fail
    | all{e}            reify all values as a tuple
```

`|`, `=` and `;` are right-associative. Precedence, tightest first:
observation, choice, `=`, `;`. So a choice of sequences groups each sequence in
parentheses. `λ` and `∃` scope as far to the right as possible.

The paper writes both application and choice as juxtaposition. molfu has **no
general application**: the only elimination form is an observation, written as
a *bridi* — a juxtaposition with exactly one field-shaped word, which may sit
anywhere in the sequence. Choice therefore needs its own operator, `|`.

An observation carries a list of arguments: `a f b c` observes `f` at `a` with
arguments `b` and `c`. Nesting needs brackets, `f (g a)`, because two
field-shaped words at one level cannot be told apart.

The codata literal `{ # field = e ; … }` is a derived form: it constructs a
codata object with `#` as the fixpoint variable. See `docs/03-codata.md`.

## 2.3 Equations and unification

`x = e` is an equation. It succeeds when `x` unifies with a value of `e`, and
fails when unification is impossible. Equations are *solved*, not executed:
their order is immaterial unless a choice is involved. A stuck equation is
left alone and retried after other equations make progress. This is
**residuation**.

Unification is standard first-order unification on head values, with one
exception: **a lambda is never unified.** Unifying a lambda with anything is
stuck, not failed. molfu extends this to all codata: unifying a codata object
is a type error. See `docs/03-codata.md`.

## 2.4 Choice

Choice is the operator `|`: `e1 | e2` yields every value of `e1`, then every
value of `e2`. It is deterministic and ordered. A variable is never bound to a
choice; instead the choice is floated outwards and its context is duplicated:

```
∃x. x = (1 | 2); ⟨x, x⟩   →   (∃x. x = 1; ⟨x, x⟩) | (∃x. x = 2; ⟨x, x⟩)
```

In a branch of a choice, equations are solved locally. A variable bound in one
branch is not bound in another. Occurrences outside the choice are unaffected.

## 2.5 `one` and `all`

`one{e}` returns the first value of `e`, or fails if `e` fails. It needs only
one branch to produce a value, so it can discard the rest:

```
!{1 | loop}      →  1
```

`all{e}` reifies every value of `e` into a tuple. It needs every branch to
resolve, so it cannot discard anything:

```
*{1 | 2 | 3}     →  ⟨1, 2, 3⟩
*{1}             →  ⟨1⟩
*{fail}          →  ⟨⟩
*{1 | loop}      →  loops
```

Both consume choice: inside the argument of `one` or `all`, a choice is
resolved before the outer expression continues. Both also make variables bound
outside the argument rigid. This is the "value boundary" that molfu's codata
observation uses.

## 2.6 Lazy evaluation

Evaluation is **lenient**, not lazy and not strict. An expression is only
evaluated when something needs its value. In particular:

- No evaluation happens under a lambda.
- `one` evaluates only as far as its first value.
- `all` evaluates all of its argument, because the tuple's length depends on it.

`if` is desugared through `one` and thunks, so the untaken branch stays
unevaluated:

```
if e1 then e2 else e3
  = (one{ (e1 ; λ⟨⟩. e2) (λ⟨⟩. e3) })⟨⟩
```

## 2.7 Surface syntax

### Operators

molfu has **no reserved words**. The syntax is carried entirely by operators;
every alphabetic word is an identifier. Words come in two shapes, `field` and
`term`; the shape tells a bridi which of its words is the accessor. See
`docs/01-words.md`.

| Operator | Meaning |
|---|---|
| `<term> <term>* = <expr>` | definition (item) |
| `<term> <term>* : <type> = <expr>` | definition with a type |
| `<term> { <field>: <type>, … }` | interface declaration (item) |
| `<term> : <type>` | type annotation |
| `<expr> .` | item separator |
| `\<term>, <term> -> <expr>` | lambda |
| `?<term> -> <expr>` | existential |
| `!{<expr>}` | `one{…}` |
| `*{<expr>}` | `all{…}` |
| `~` | `fail` |
| `<expr1> = <expr2>` | equation |
| `<expr1> ; <expr2>` | sequence |
| `<expr1> | <expr2>` | choice |
| `<expr> <expr> …` | bridi: exactly one space-separated word is field-shaped |
| `{ # <field> = <expr>; … }` | codata literal |
| `#` | self-reference in a codata literal |
| `(<expr1>, <expr2>, …)` | tuple |
| `()` | empty tuple |
| `(<expr>)` | grouping |
| `"<string>"` | tag (in a definition head) |

### Expressions

| Syntax | Core |
|---|---|
| `<term>` | variable |
| `<integer>` | integer |
| `(<expr>)` | grouping |
| `(<expr1>, <expr2>, …)` | tuple |
| `<expr1> | <expr2>` | choice |
| `<expr1>; <expr2>` | sequence |
| `<expr1> = <expr2>` | equation |
| `?<term> -> <expr>` | existential |
| `!{<expr>}` | `one{…}` |
| `*{<expr>}` | `all{…}` |
| `~` | `fail` |
| `\<term>, <term> -> <expr>` | `λx. λy. e` |
| `<expr> <expr> …` | observation (bridi) |
| `{ # <field> = <expr>; … }` | codata literal |
| `#` | self-reference (the fixpoint variable of a codata literal) |

Precedence, tightest first: observation, `|`, `=`, `;`. `,` separates tuple
elements and lambda parameters; `|`, `=` and `;` are right-associative. The
shape, not the position, picks the accessor in a bridi. A left side that is an
observation is what makes a copattern clause a clause rather than an equation.

### Definitions

```
<term> <term>* = <expr>
<term> <term>* : <type> = <expr>
<term> <term>* : <type> "<tag>" = <expr>
```

A definition binds a term-shaped name to a lambda over its parameters. The head
and every parameter must be term-shaped; a field-shaped head is a field
declaration, not a definition. The type annotation and the tag are optional;
the type is not checked in v0. Both are part of the name hash.

### Programs

A program is a module of definitions followed by one top-level expression. The
expression must have no free variables, matching the calculus's `Programs ::=
one{e}` rule.

```
kad : surema = { # kansa = 0 ; # resta = # } .

!{ ?ba -> ba kansa }
```

`!{…}` at the top level is the program's entry. The result is the first value
of the expression, or failure.

## 2.8 Prelude

The prelude is deliberately small. Its words are term-shaped with fixed
places.

| Function | Places | Meaning |
|---|---|---|
| `sumi` | x1, x2 → x3 | x3 is x1 + x2 |
| `diku` | x1, x2 → x3 | x3 is x1 − x2 |
| `pili` | x1, x2 → x3 | x3 is x1 × x2 |
| `mazu` | x1, x2 | x1 > x2 |
| `duni` | x1, x2 | x1 = x2 as integers |

Tuples are indexed through a field-shaped accessor; the exact spelling is part
of Q11. Out-of-range or non-integer indices fail. The prelude is open:
functions are added by spec revision, not by user code. User code binds
identifiers; nothing is reserved, so a user binding may shadow a prelude word.
Codata fields such as `kansa` and `resta` are field-shaped and are not prelude
functions; they come from interface declarations (`docs/03-codata.md`).

> **Q11 consequence.** The prelude names above (`sumi`, `diku`, `pili`, `mazu`,
> `duni`) are term-shaped, so they cannot be accessors in a bridi. Either the
> prelude is re-spelled in field shape or term-shaped words are allowed as
> accessors under a positional rule. See `docs/99-open-questions.md` Q11.

## 2.9 Worked example

`append` over tuples, written without pattern-matching sugar:

```
panen ban kot = (ban = () ; kot) | (ban = (vun, tam) ; (vun, panen tam kot))
```

Read as: "if `ban` is the empty tuple, yield `kot`; otherwise, if `ban` is a
pair, yield a pair of the head and the append of the tail." The two sequences
are a choice. If neither matches, the definition fails.

The parentheses matter: `;` binds looser than `|`, so a choice of two sequences
must group each sequence. Written without them, the expression would be one
sequence whose second step is a choice.

> The tail call `panen tam kot` is a bridi, so `panen` must be field-shaped for
> it to parse; as written it is term-shaped and the parser rejects it. That is
> exactly Q11, and this example is subject to its answer. The pattern-matching
> idea it illustrates is unaffected.

## 2.10 What is not in the core

- No generic `let`. Write `?<term> -> <term> = <expr> ; <body>`.
- No general application. Elimination is observation (a bridi); how a
  parameterised definition is called is Q11.
- No `if`. Write `!{ (<term> = 1 ; <then>) (<term> = 0 ; <else>) }`, or the
  thunk form of §2.6.
- No `case`. Write a choice of equations.
- No `data` declarations. Tuples are the only data constructor.
- No named data types in v0. Interfaces are the only named types
  (`docs/03-codata.md`); everything else is an annotation.
