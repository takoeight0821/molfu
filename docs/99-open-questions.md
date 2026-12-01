# 99 — Open questions

Decisions that v0 does not settle. Each entry states the question, the current
position, and what would resolve it. Numbers are stable IDs: a resolved entry
records its resolution and points to where the remaining question moved.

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

The Verse calculus does not formalize a strategy. v0 states outermost, left to
right, but the interaction with choice duplication and with codata observation
is not worked out.

- *Current position*: stated, not proved.
- *What would resolve it*: a small-step strategy with a progress and
  determinism proof, or a cost model that shows the strategy is reasonable.

## Q6. Display names as the source handle

v0 uses display names as the source handle and erases them from the ABI. An
alternative is to make definitions anonymous and reference them by structural
anchor.

- *Current position*: display names are handles and metadata.
- *What would resolve it*: measuring whether display-name renaming is a
  frequent source edit. If it is, anonymous definitions with anchors may be
  worth the complexity.

## Q7. Name length

Six syllables plus a final consonant is about 42.5 bits. That is comfortable
for 10^5 definitions but not for 10^7.

- *Current position*: fixed length, spec constant.
- *What would resolve it*: measuring the definition count distribution of real
  modules. If modules are small, the length can shrink; if large, it must grow.

## Q8. Place structure and argument order

Lojban's gismu have fixed place structures, and Lojban's own documentation says
they change. molfu uses explicit argument lists and does not adopt Lojban's
place tags (`fa`, `fe`, `fi`, `fo`, `fu`) or `be`/`bei` partial application.

- *Current position*: explicit arguments only.
- *What would resolve it*: a library that needs named places, or a readability
  argument for place tags.

## Q9. Prelude vocabulary

The prelude is hand-written and fixed by spec. Its words are coined, not
borrowed from Lojban, because Lojban's places are unstable.

- *Current position*: small, closed, coined.
- *What would resolve it*: deciding whether the prelude should be written in
  molfu itself (self-hosting) or stay as primitive functions.

## Q10. Effects

molfu has no mutable state (Q2). The Verse calculus leaves effects open and
notes that they must be transactional. molfu's choice duplication makes effects
hard: a choice inside an effect would duplicate the effect.

- *Current position*: pure. Q2 closed the mutable-state branch; what remains is
  whether I/O or exceptions are added at all.
- *What would resolve it*: a design for transactional effects on top of the
  choice structure, or a decision to keep the language pure. The state branch is
  already closed.
