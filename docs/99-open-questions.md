# 99 — Open questions

Decisions that v0 does not settle. Each entry states the question, the current
position, and what would resolve it.

## Q1. Confluence with recursive codata

The Verse calculus's Theorem 4.1 excludes lambda unification and recursion.
molfu's codata is both. v0 makes no confluence claim.

- *Current position*: proceed without a claim; keep the reduction relation
  deterministic and outermost.
- *What would resolve it*: a skew-confluence result for the calculus with
  codata, or a restricted fragment (non-recursive codata) that is proved and a
  separate argument for the recursive part.

## Q2. Mutable state and codata merging

v0 merges SCCs with identical serialization, including codata. That is safe
because v0 has no mutable state. Once state exists, two identical object
definitions are no longer observationally identical.

- *Current position*: merge everything in v0.
- *What would resolve it*: when state is added, exempt codata SCCs from merging
  and require a tag to disambiguate.

## Q3. Types

Types are optional annotations and are part of the name hash, but v0 does not
check them. The Verse calculus is untyped.

- *Current position*: annotations are documentation and name input only.
- *What would resolve it*: a type checker in M3. The open design question is
  whether codata types are structural (a field set) or nominal (an interface
  name). v0's interfaces are nominal.

## Q4. Observation as a type effect

"Observation is commit" is stated as a dynamic rule: observing a field resolves
choices to their first value. An alternative is to make it a type effect: an
observation is only allowed where a single value is expected.

- *Current position*: dynamic rule.
- *What would resolve it*: showing that the dynamic rule is sound without a
  type system, or that the type-effect version is more useful in practice.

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
  molfu itself (self-hosting) or stay as primitive predicates.

## Q10. Effects

v0 has no effects. The Verse calculus leaves effects open and notes that they
must be transactional. molfu's choice duplication makes effects hard: a choice
inside an effect would duplicate the effect.

- *Current position*: pure v0.
- *What would resolve it*: a design for transactional effects on top of the
  choice structure, or a decision to keep the language pure.
