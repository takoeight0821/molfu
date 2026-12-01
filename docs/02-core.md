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
    | e1 e2             choice: all values of e1, then all of e2
    | x = e             equation
    | ∃x. e             existential
    | fail              no values
    | e1(e2)            application
    | ⟨v1, …, vn⟩       tuple
    | one{e}            first value, or fail
    | all{e}            reify all values as a tuple
```

`;` and `=` are right-associative. Precedence, tightest first: application,
choice, `=`, `;`. So a choice of sequences groups each sequence in parentheses.
`λ` and `∃` scope as far to the right as possible.

The paper writes both application and choice as juxtaposition. molfu brackets
application (`e1(e2)`) so the two are unambiguous; choice stays juxtaposition.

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

Choice is juxtaposition: `e1 e2` yields every value of `e1`, then every value
of `e2`. It is deterministic and ordered. A variable is never bound to a choice;
instead the choice is floated outwards and its context is duplicated:

```
∃x. x = (1 2); ⟨x, x⟩   →   (∃x. x = 1; ⟨x, x⟩) (∃x. x = 2; ⟨x, x⟩)
```

In a branch of a choice, equations are solved locally. A variable bound in one
branch is not bound in another. Occurrences outside the choice are unaffected.

## 2.5 `one` and `all`

`one{e}` returns the first value of `e`, or fails if `e` fails. It needs only
one branch to produce a value, so it can discard the rest:

```
one{1 loop}      →  1
```

`all{e}` reifies every value of `e` into a tuple. It needs every branch to
resolve, so it cannot discard anything:

```
all{1 2 3}       →  ⟨1, 2, 3⟩
all{1}           →  ⟨1⟩
all{fail}        →  ⟨⟩
(all{1 loop})(0) →  loops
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
every alphabetic word is an identifier. See `docs/01-words.md`.

| Operator | Meaning |
|---|---|
| `<name> <param>* = <expr>` | definition (item) |
| `<name> <param>* : <type> = <expr>` | definition with a type |
| `<name> { <field>: <type>, … }` | interface declaration (item) |
| `<name> : <type>` | type annotation |
| `\<name>, <name> -> <expr>` | lambda |
| `?<name> -> <expr>` | existential |
| `!{<expr>}` | `one{…}` |
| `*{<expr>}` | `all{…}` |
| `~` | `fail` |
| `<expr1> = <expr2>` | equation |
| `<expr1> ; <expr2>` | sequence |
| `<expr1> <expr2>` | choice (juxtaposition) |
| `<expr>(<expr1>, <expr2>)` | curried application |
| `(<expr1>, <expr2>, …)` | tuple |
| `(<expr>)` | grouping |
| `"<string>"` | tag (in a definition head) |

### Expressions

| Syntax | Core |
|---|---|
| `<name>` | variable |
| `<integer>` | integer |
| `(<expr>)` | grouping |
| `(<expr1>, <expr2>, …)` | tuple |
| `<expr1> <expr2>` | choice (space-separated) |
| `<expr1>; <expr2>` | sequence |
| `<expr1> = <expr2>` | equation |
| `?<name> -> <expr>` | existential |
| `!{<expr>}` | `one{…}` |
| `*{<expr>}` | `all{…}` |
| `~` | `fail` |
| `\<name>, <name> -> <expr>` | `λx. λy. e` |
| `<name>(<expr1>, <expr2>)` | curried application |

Precedence, tightest first: application, choice, `=`, `;`. `,` separates
arguments; `=` and `;` are right-associative.

### Definitions

```
<name> <param>* = <expr>
<name> <param>* : <type> = <expr>
<name> <param>* : <type> "<tag>" = <expr>
```

A definition binds a name to a lambda over its parameters. The type annotation
and the tag are optional; the type is not checked in v0. Both are part of the
name hash.

### Programs

A program is a module of definitions followed by one top-level expression. The
expression must have no free variables, matching the calculus's `Programs ::=
one{e}` rule.

```
sortax ban = …
patkon ban kot = …

!{?ban -> sortax(ban)}
```

`!{…}` at the top level is the program's entry. The result is the first value
of the expression, or failure.

## 2.8 Prelude

The prelude is deliberately small. Its words are predicate-shaped with fixed
places.

| Predicate | Places | Meaning |
|---|---|---|
| `sumji` | x1, x2 → x3 | x3 is x1 + x2 |
| `difku` | x1, x2 → x3 | x3 is x1 − x2 |
| `pilji` | x1, x2 → x3 | x3 is x1 × x2 |
| `mazdu` | x1, x2 | x1 > x2 |
| `dunli` | x1, x2 | x1 = x2 as integers |

Tuples are indexed by applying them to an integer: `(10, 27, 32)(1)` is `27`.
Out-of-range or non-integer indices fail. The prelude is open: predicates are
added by spec revision, not by user code. User code binds identifiers; nothing
is reserved, so a user binding may shadow a prelude word. Codata fields such as
`kansa` and `resta` are not prelude predicates; they come from interface
declarations (`docs/03-codata.md`).

## 2.9 Worked example

`append` over tuples, written without pattern-matching sugar:

```
panen ban kot = (ban = () ; kot)  (ban = (vun, tam) ; (vun, panen(tam, kot)))
```

Read as: "if `ban` is the empty tuple, yield `kot`; otherwise, if `ban` is a
pair, yield a pair of the head and the append of the tail." The two sequences
are a choice. If neither matches, the definition fails.

The outer parentheses matter: `;` binds looser than choice, so a choice of two
sequences must group each sequence. Written without them, the expression would
be one sequence whose second step is a choice.

## 2.10 What is not in the core

- No `let`. Write `?<name> -> <name> = <expr> ; <body>`.
- No `if`. Write `!{ (<name> = 1 ; <then>) (<name> = 0 ; <else>) }`, or the
  thunk form of §2.6.
- No `case`. Write a choice of equations.
- No `data` declarations. Tuples are the only data constructor.
- No named data types in v0. Interfaces are the only named types
  (`docs/03-codata.md`); everything else is an annotation.
