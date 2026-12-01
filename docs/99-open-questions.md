# 99 — Open questions

Design questions raised while writing v0. Each entry states the question and its
resolution. Numbers are stable IDs: a resolved entry stays in place and records
its resolution and where the remaining question moved. Q1–Q10 are resolved;
what remains for them is proof and measurement work, not design. The heavier
entries are Q4 (observation) and Q5 (evaluation order), whose obligations are
noted in their resolutions. Q11 is the one open design question, raised after
the surface syntax was settled.

## Q1. Confluence with recursive codata

**Resolved as a re-scoping: folded into Q4.** The Verse Calculus's "recursion"
exclusion is about *letrec* — equations that build cyclic values, as in the
even/odd example `∃x y. x = ⟨1, y⟩; y = (λz. x); x`. A codata literal is not
such an equation. It elaborates to a fixpoint over a lambda (`fix (λself. …)`),
so `#` is a lambda-bound variable and no cyclic substitution is introduced; the
paper's own argument keeps fixpoint-combinator recursion. In the typed fragment
a program cannot unify codata at all, so the lambda-unification exclusion is
enforced by the type system. The only unproved piece is the observation
primitive, whose rules are new; that is Q4. See `docs/03-codata.md` §3.7 and
`docs/04-names.md`
§4.6.

## Q2. Mutable state and codata merging

**Resolved: molfu has no mutable state.** Merging SCCs with identical
serialization is sound for the language's whole life, not just v0. Codata
identity is bisimulation: in a pure language, two objects with identical
definitions are observationally identical, so giving them one machine name is
correct. No tag is needed to tell codata apart. The "when state is added"
branch is closed — state is not added. See `docs/04-names.md` §4.9 and
`docs/00-overview.md` N3.

## Q3. Types

**Resolved: codata types are nominal.** An interface name is the type. The field
set is the interface's definition; matching a literal's clause heads to an
interface's fields is structural *inference*, not structural type identity. The
definition's annotation resolves the ambiguity when several interfaces share a
field set. Type equality is name equality; value equality is bisimulation. The
two are different relations, and that is fine: the type checker is a static
approximation that is sound but not complete. Types remain optional annotations
and part of the name hash; v0 does not check them. See `docs/03-codata.md` §3.2.

## Q4. Observation: commit, confluence, and type effects

**Resolved: the dynamic rule is the design, and it is a `split` consumer.** An
observation takes the first value of a field's computation. That is exactly the
`split` operator's `split-choice` rule: split a computation into its first value
and the rest. The paper's §5.3 gives `split` as the general form of `one`/`all`
and says "there are no complications using split instead." So observation's rules
are the `split` rules, and the confluence argument carries over.

A codata literal elaborates to a fixpoint, which is a lambda, not a letrec
equation. The paper's "well-behaved" condition excludes lambda unification and
letrec; fixpoints are allowed. Typed programs reject codata unification (Q1,
§3.1). So a codata program stays inside the well-behaved fragment and inherits
Theorem 4.1. No new confluence proof is needed; the remaining work is to show
the encoding is faithful. A full proof would re-run the paper's commutation
argument with `split` in place of `one`/`all`.

The type-effect alternative is not adopted. A type effect would track the commit
statically; molfu is pure (Q2), so there is no runtime effect to track. The
dynamic rule is simpler and more permissive: an observation may appear anywhere.
The type-effect version would restrict observations to single-value contexts
without buying anything in a pure language. See `docs/03-codata.md` §3.5 and
§3.7.

## Q5. Evaluation order

**Resolved as a design choice: fair outermost, left to right.** The reduction
relation is deterministic (Q4), so the strategy is deterministic once the order
of choice branches is fixed. Choices are ordered left to right; `one` takes the
first value, `all` reifies every branch, and an observation is a `split`
consumer that takes the first value. Because molfu is pure (Q2), choice
duplication is just nondeterminism; there is no effect to duplicate. Progress is
not claimed: the calculus is untyped and can diverge or get stuck. Fairness for
recursive codata is stated as an assumption. The remaining obligation is a
small-step proof or a cost model, which is M4 work, not a design question. See
`docs/03-codata.md` §3.8.

## Q6. Display names as the source handle

**Resolved: keep display names as the source handle.** Display names are
human-chosen metadata; they are erased from the ABI. The alternative —
anonymous definitions referenced by structural anchor — would make source
unreadable and would duplicate the machine name's job in the editor. The
empirical question (is renaming frequent?) is a usability measurement, not a
blocker: renaming a display name never changes the ABI, which is the point. The
measurement is deferred; the design choice is made. See `docs/04-names.md` §4.1.

## Q7. Name length

**Resolved as a design choice: six syllables default, per-module length.** The
default is about 42.5 bits, comfortable for 10^5 definitions. A module can raise
the length; truncation collisions are errors resolved by tags or a longer name.
The definition-count distribution of real modules is a measurement for later; the
design does not depend on it. See `docs/04-names.md` §4.8 and §4.9.

## Q8. Place structure and argument order

**Resolved: explicit argument lists only.** Lojban's gismu have fixed place
structures, and Lojban's own documentation says they change. molfu does not adopt
place tags (`fa`, `fe`, `fi`, `fo`, `fu`) or `be`/`bei` partial application.
Explicit arguments are unambiguous and do not depend on an unstable place
structure. A library that needs named places can encode them as a record type.

## Q9. Prelude vocabulary

**Resolved: the prelude stays small, closed, and coined in v0.** The words are
coined, not borrowed from Lojban, because Lojban's places are unstable. The
prelude is a small set of primitive functions; writing it in molfu itself
(self-hosting) is a later milestone. The vocabulary is already stable, so
self-hosting does not change the words.

## Q10. Effects

**Resolved: the language stays pure.** The mutable-state branch is closed (Q2).
I/O and exceptions are also out of scope: without state there is no store to
mutate, and the choice structure makes transactional effects hard. The design
does not add effects. If effects are ever added, `split` is the primitive to
control ordering (paper §5.3), but that is not a v0 goal. See
`docs/00-overview.md` N3.

## Q11. Calling a parameterised definition

**Open. Raised by the removal of general application.**

The surface syntax no longer has application. The only elimination form is a
bridi: a juxtaposition with exactly one field-shaped word, the accessor. That is
enough for codata (`kad kansa`) and for prelude-style relations (`1 2 sumta`),
but two things are stranded:

1. A definition head is term-shaped (`panen ban kot = …`), and a definition
   cannot be *observed*, because an accessor must be field-shaped. So a
   parameterised definition has no call form.
2. The prelude names (`sumi`, `diku`, `pili`, `mazu`, `duni`) are term-shaped
   and cannot be accessors either. Tuples used to be indexed by application,
   `(10, 27, 32)(1)`.

Two resolutions are possible.

- **(A) All elimination is codata.** A callable is a codata object whose field
  is the accessor: `panen = { # panva = \ban, kot -> … }`, called as
  `() (ban, ()) panva`. A definition with a parameter list becomes sugar, or is
  dropped. Prelude words are re-spelled in field shape (`sumi` → `sumta`,
  `diku` → `dikta`, `pili` → `pilta`, `mazu` → `mazda`, `duni` → `dunpa`), and
  an observation that carries arguments applies the field's value to them —
  Malgo's `#(args).field`. This keeps one elimination rule and one meaning per
  word shape.
- **(B) Accessors may be term-shaped.** Then the shape no longer identifies the
  accessor, so position must: the accessor is the last atom, or the first.
  That contradicts "the accessor may appear in any position" and reintroduces a
  positional rule that the shape axis was meant to remove.

Recommendation: (A). It is the only option that keeps the shape axis meaningful
while leaving application out, and it makes the "lambdas are largely
expressible via codata" claim literal: a lambda stored in a field is a function.

Not blocking M1: the lexer, parser, and printer do not depend on the answer.
