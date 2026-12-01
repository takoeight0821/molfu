# 03 — Codata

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
sorpan { panva: nili -> surema }

nat : surema = { # kansa = 0 ; # resta = # }

natsun = { # panva = \ban ->
    { # kansa = ban ; # resta = natsun panva (ban sumta 1) } }

!{ (natsun panva 0) kansa }                     -- 0
!{ ((natsun panva 0) resta) kansa }             -- 1
!{ (((natsun panva 0) resta) resta) kansa }     -- 2
```

Every field used here is declared by an interface. That is not decoration: a
field's name is derived from its type (`docs/04-names.md` §4.10), so a field
that no interface declares has no name to derive, and `molfu check` rejects it.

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

Codata types are **nominal** (`docs/99-open-questions.md` Q3): the interface name
is the type, and the field set is the interface's definition. A literal does not
name its type. Matching a literal's clause heads against an interface's fields is
*inference* — structural — while type equality stays name equality. When two
interfaces have the same field set, the annotation on the definition picks one:

```
banu { kansa: nili, resta: banu }
suraxa { kansa: nili, resta: suraxa }

nat : banu = { # kansa = 0 ; # resta = # }
```

`nat` has type `banu`, not `suraxa`, though its literal fits both. Type checking
is not implemented in v0 (§3.7).

## 3.3 The literal is a fixpoint

A codata literal has no name of its own. It denotes the object whose fields are
given by its clauses, where `#` stands for that object:

```
{ # kansa = 0 ; # resta = # }
```

elaborates to

```
fix (λself. { kansa ⟼ 0 ; resta ⟼ self })
```

`#` is a variable bound by the literal's own fixpoint. This is why a literal is
self-sufficient: writing it inline, binding it to a name, or storing it in a
tuple all give the same object. It is also why a literal is *not* a letrec
equation: no cyclic substitution is introduced, only a fixpoint over a lambda
(`docs/99-open-questions.md` Q1).

`#` is valid only inside a literal, and it always refers to the **nearest**
enclosing literal:

```
kad = { # kansa = # ; # resta = { # kansa = # } }
```

The first `#` is `kad`; the third is the inner literal. Elaboration rejects a
`#` outside any literal.

A literal's clauses are a table, so they are order-independent and an accessor
appears at most once. Duplicate clauses are rejected: two clauses for `kansa`
would give the object two heads.

## 3.4 Clause heads are `#` observations

A clause head is written exactly like an observation of `#`, and it must be one:
the object is `#`, and the field takes no arguments.

```
kad = { # kansa = 0 }          -- fine: the field kansa of #
kad = { kad kansa = 0 }        -- rejected: the object is not #
kad = { # panva ban = ban }     -- rejected: the field takes an argument
```

A field whose value is a function stores a lambda; the arguments are supplied by
the observation, not by the clause head. That is why §3.2 writes
`# panva = \ban -> …` rather than `# panva ban = …`. A clause head with arguments
would introduce a function *of the clause table*, which the calculus has no form
for; the lambda in the field is the whole story.

Aside from the head, a clause body is an ordinary expression, and its clauses are
elaborated in the same scope plus `#`. What a field's value *is* is not checked in
v0: `kansa` is expected to be a `nili` because `surema` says so, but nothing
enforces it.

## 3.5 Observation

An observation `a f b c` has two steps:

1. **Project** `f` from `a`. If `a` is a codata value, this selects a clause.
2. **Apply** the projected value to `b` and `c` (if any). If it is not callable,
   that is a stuck term, not a failure.

The observation's own rule is the calculus's `split` (`docs/99-open-questions.md`
Q4): it takes the first value of the field's computation. This is the one
primitive whose rules are new; it is the general form of `one`/`all`, and the
paper's confluence argument carries over with `split` in place of them. There is
no type effect. An observation may appear anywhere, including inside a clause
body or under a choice.

Nothing is computed until an observation demands it. `natsun panva 0` builds no
stream; `(natsun panva 0) kansa` builds the first cell and reads its head.

## 3.6 Data and codata sit side by side

The split is about unification, not about position. Codata may be stored in data
(tuples, integers' fields, another codata's fields) and data may be stored in
codata. In `paron`, a tuple holds two streams; in `nat`, a stream holds an
integer. There is no coercion in either direction: a value's kind is determined
by how it was introduced, and observing a data value or unifying a codata value
is a type error.

Because codata are values like any other, a codata field may hold another codata
value, and a field may hold a lambda that returns codata. That is what makes
`natsun` a stream *generator* rather than a stream.

## 3.7 What v0 checks

M3 elaborates surface syntax to the core calculus and checks only what the
literal's own structure requires:

- names resolve (globals, parameters, `#`);
- `#` appears only inside a literal;
- a clause head observes `#` and takes no arguments;
- clauses do not repeat an accessor;
- a module has at most one program.

Types are **not** checked (`docs/00-overview.md` N4). An annotation may be
written on a definition's head or as an ascription `e : T` on any term, and the
type grammar has an arrow (`nili -> surema`) so a callable field can be typed
(`docs/99-open-questions.md` Q12). Annotations take part in the name hash
(`docs/04-names.md` §4.6) and are erased by elaboration, so a mismatched
annotation is accepted and has no runtime effect.

The typing rule that the design relies on — "codata is not unifiable" — is
therefore an unchecked assumption in v0, not an enforced invariant. Q1 and Q4's
confluence argument holds for the *typed* fragment: a program that unifies two
codata values is outside it. Enforcing the rule needs the type checker, which is
what makes type checking more than a convenience. The remaining obligations are
those noted there: that a codata literal's fixpoint encoding is faithful, and
that `split` substitutes for `one`/`all` in the paper's commutation argument.

## 3.8 Evaluation order and fairness

The reduction relation is deterministic once the order of choice branches is
fixed (`docs/99-open-questions.md` Q5): fair outermost, left to right. Choices
are ordered left to right; `one` takes the first value, `all` reifies every
branch, and an observation takes the first value of the projected field.

Progress is not claimed. The calculus is untyped, so a term may diverge or get
stuck: observing a field a literal does not define, or applying a value that is
not callable, is stuck rather than failed. The type checker is what would rule
these out; without it, they are programs that do not produce a value.

Fairness for recursive codata — a stream whose every cell is defined by an
observation of itself still yields its head — is stated as an assumption, not
proved. The obligation is a small-step proof or a cost model, which is M4 work.
