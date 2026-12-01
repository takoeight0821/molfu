# 03 — Codata

> **Surface syntax note.** The examples below were written before the bridi
> rewrite. Read `field(#)` as the clause `# field = …` and `field(x)` as the
> observation `x field`. `docs/05-grammar.md` §5.2 is the current grammar, and
> the M1 parser implements it. A call such as `natsun(0)` needs the lambda to
> live in a field: the definition names a lambda value, and an observation
> applies the field's value to the atoms after the accessor. See
> `docs/99-open-questions.md` Q11.

## 3.1 The split

molfu has two kinds of structure. They differ in how they are introduced and
how they are eliminated.

| | **data** | **codata** |
|---|---|---|
| Introduced by | constructors (`⟨…⟩`, integers) | copatterns (a table of observations) |
| Eliminated by | patterns (unification) | observations (field access) |
| Unifiable | yes | **no** |
| Identity | structural | definitional |

The rule that makes the split load-bearing:

> **Unification never compares two codata values.** It may bind a codata value
> to a variable. `(codata) = (codata)` is a type error.

This is the Verse calculus's own `u-fail` rule — "a lambda is stuck, not
failed" — generalized from lambdas to all codata. It is not a new principle; it
is the same principle applied to more values.

## 3.2 Interfaces

A codata type is declared as an interface: a set of named fields, each with a
type.

```
surema { kansa: nili, resta: surema }

nat : surema = { # kansa = 0 ; # resta = # }

natsun = { # panva = \ban ->
    { # kansa = ban ; # resta = natsun panva (ban sumta 1) } }

!{ (natsun panva 0) kansa }                     -- 0
!{ ((natsun panva 0) resta) kansa }             -- 1
!{ (((natsun panva 0) resta) resta) kansa }     -- 2
```

`natsun` is an object whose field `panva` holds a lambda. Observing that field
with an argument builds a stream; each stream's tail is built the same way.
Nothing is computed until a `kansa` is observed. The three `!{…}` expressions
observe the same definition at three depths. The recursive call inside the
literal is `natsun panva (ban sumta 1)`: the definition's own name is a value,
`panva` is the accessor, and the atom after it is the argument.

A tuple of objects:

```
paron = { # panva = \ban -> (natsun panva ban, natsun panva ban) }

!{ ((paron panva 0) vorta 0) kansa }     -- 0, from the first element
```

The tuple is data; its elements are codata. The tuple is index-observed with
`vorta`; the elements are only observed with their own accessors.
`(paron panva 0) vorta 0` is the first element, which is the object
`natsun panva 0`; `kansa` observes it.

The same object as a literal, written inline:

```
!{ ({ # kansa = 0 ; # resta = # }) kansa }   -- 0
```

The literal is an expression; it is observed immediately. A literal denotes the
same object whether it is bound to a name or written inline, and it can be
stored wherever a value can.
