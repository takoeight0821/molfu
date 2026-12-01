# 99 — Open questions

Design questions raised while writing v0. Each entry states the question and its
resolution. Numbers are stable IDs: a resolved entry stays in place and records
its resolution and where the remaining question moved. Q1–Q11 are resolved;
what remains is proof and measurement work, not design. The heavier entries are
Q4 (observation) and Q5 (evaluation order), whose obligations are noted in their
resolutions. Q11 was raised by the removal of general application and is the
reason a function lives in a field.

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

## Q6. Display names in the source

**Superseded by Q13.** This resolution kept a human-chosen *display name* in the
source, erased from the ABI. Q13 removes the concept: a name is derived and the
text cannot state it, so the text a programmer writes first is a **draft**, which
is not a program at all. The reason Q6 rejected anonymous definitions still
stands — a reference needs a spelling — but the spelling is a draft word, not a
name. See `docs/04-names.md` §4.1.

## Q7. Name length

**Superseded by Q14.** The answer is no longer "six syllables of hash plus a
final consonant": a name is `root + affix + one digest syllable` and an ending —
three syllables and a consonant — and a collision grows the digest by a syllable
instead of being an error. Length is a property of how crowded a structural
class is, not of the algorithm. See `docs/04-names.md` §4.8 and §4.9.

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

**Resolved: all elimination is codata.**

The surface syntax has no general application. The only elimination form is a
bridi: a juxtaposition with exactly one field-shaped word, the accessor. That
left two things stranded: a definition head is term-shaped and cannot be
observed, and the prelude names (`sumi`, `diku`, …) were term-shaped too.

The resolution is to make application reachable only *through* a projection. An
observation with arguments projects the field and then applies the projected
value:

```
a f b c     ==  (f projected from a) applied to b and c
```

So a function lives in a field. A definition with parameters still names a
lambda value; to call it, put the lambda in a codata field and observe that
field with arguments:

```
panen = { # panva = \ban, kot ->
    (ban = () ; kot) | (ban = (vun, tam) ; (vun, # panva tam kot)) } .
```

`# panva tam kot` is the recursive call: `#` is the object under definition, so
the lambda closes over itself, and the fixpoint at the top of the literal makes
the recursion work. From outside, `panen panva () (ban, ())` is
`panen((), (ban, ()))`.

The consequences:

1. **A parameter list stays.** `head p q = e` binds `\p, q -> e` to `head`, as
   `docs/02-core.md` §2.7 already said. It is not a call form; it is a lambda
   binding, and it is useful as a value to store in a field.
2. **Prelude words are re-spelled in field shape.** `sumi` → `sumta`,
   `diku` → `dikta`, `pili` → `pilta`, `mazu` → `mazda`, `duni` → `dunpa`, and
   the tuple index becomes `vorta`. Integers and tuples are primitive codata
   whose fields are those accessors, so `x sumta y` is `x + y` and
   `t vorta i` is element `i` of `t`.
3. **One elimination rule, one meaning per shape.** A field-shaped word is
   always an accessor; a term-shaped word is always a value. Option (B) —
   letting term-shaped words be accessors — was rejected because it would make
   the shape stop identifying the accessor and force a positional rule, which
   is what the shape axis exists to avoid.

The residual cost is that a lambda-valued binding cannot be called without
wrapping it in a literal. That is a surface inconvenience, not a semantic gap.
The second cost Q11 left behind — that a callable field's type could not be
written — is Q12.

This did not block M1: the lexer, parser, and printer do not depend on the
answer.

## Q12. The type annotation language

**Resolved: ascription `term : type`, with an arrow in the type grammar.**

Q11 made a function a field whose value is a lambda, but the annotation
language could only name a type: an interface name, a record, a tuple, or `⊥`.
So the field of a callable object had no type one could write:

```
noslun { panva: ??? }        -- nili -> surema, but there was no way to say it
```

Two changes, both small:

1. **An ascription is an expression: `e : T`.** It may annotate any term, not
   just a definition head. It binds looser than juxtaposition and tighter than
   `|`; `=` and `;` are looser still. Because `\x -> e` reaches as far right as
   possible, an ascent of a lambda needs brackets: `(\ban -> e) : nili ->
   surema`, and in `\ban -> e : T` the type belongs to the body.
2. **The type grammar has an arrow: `type ::= typeatom { "->" type }`,
   right-associative.** `nili -> surema -> banu` groups as
   `nili -> (surema -> banu)`, and `(nili -> surema) -> nili` needs the
   brackets for the domain. `->` was already reserved for lambda and
   existential, so no new operator enters the language.

An ascription is surface syntax only. Elaboration erases it — the core calculus
has no types (`docs/02-core.md` §2.2) — but it is part of the name hash, so
changing an annotation changes the machine name of the definitions that mention
it. This is the same treatment a definition's annotation already had.

What this does *not* do is check anything. Types are still optional, still
unchecked in v0 (N4), and the arrow is a way to write a type, not a promise
that the checker can use one. M4's checker is where the arrow starts to mean
something; Q3's nominal rule and the codata/non-codata split are the invariants
it has to enforce.

## Q13. Handles instead of display names

**Resolved: delete display names; derive field names too.**

The previous design had two layers: a human-chosen display name and a derived
machine name (`docs/04-names.md` §4.1). The display name was "metadata", which
sounds harmless and is not: it is a name that the compiler does not check, so
the source can say one thing and the ABI another, and no tool notices. Removing
the layer removes the failure mode.

What replaces it is a **draft**: a text whose words are not names. It is not a
language entity — the grammar defines no second kind of identifier and no rule
gives a draft word a meaning — it is what the resolver accepts, and it is
meaningful only because it is incomplete. There is no contract on a draft word
beyond its shape (`docs/04-names.md` §4.1). The workflow is:

1. write a draft, using any words you like,
2. `molfu check` — for each word, the name it becomes,
3. `molfu resolve` — the program, with the names in place.

A text is a program when `resolve` is the identity on it. Nothing else in the
language depends on the spelling: elaboration and evaluation consume the
structure, and the name hash erases the draft's words before it starts (§4.4).

The same question for **fields** has the same answer, and it needs one extra
rule. A field has no body, so its content is its type and its position in its
interface. Canonical field order is therefore the order of the field types,
which is only well defined if no two fields of one interface share a type:

> an interface may not declare two fields of the same type.

With that rule a field's name is derived like any other
(`docs/04-names.md` §4.10), and an observation is a *check* rather than a
lookup: the word in field position must become the derived name. So the words in
`# kansa = 0` and in `kad kansa` are treated exactly the same way as binding
words. Which type of identity a field has is Q15.

The cost is real and is accepted: the program is unreadable, because every
identifier is a derived word. What a human edits is the draft, which is
readable, and which is not the ABI. `resolve` is the bridge, and the repository
keeps both sides: `drafts/` and `examples/`.

## Q14. Morphological name derivation

**Resolved: adopt the structural-signature scheme, with molfu's own tables.**

The proposal (Morphograph draft 0.1) is adopted in outline: signature from the
AST and the call graph, normalization, compression, morphological encoding,
and a certificate that keeps the full structure next to the short name. The
parts molfu changes, and why:

1. **No BLAKE3.** The implementation has no dependencies Q10-style, so the hash
   stays the hand-written SHA-256 (`Molfu/Sha256.lean`). The digest is read as
   base-85 digits over the 85 `CV` syllables of the word language, not as 5-bit
   chunks: 5 bits do not divide the syllable set, and reading 6.4 bits per
   syllable uses the alphabet exactly.
2. **The name has a readable prefix.** `root + affix` encode kind, recursion,
   arity, and branching, so `kat…` is a codata definition of arity two and
   `ne…` is a recursive interface. This is the "meaning" the plain hash lacked.
   `docs/04-names.md` §4.8 has the tables.
3. **A digest collision grows the digest.** The draft fixed the visible name and
   extended on collision; that is kept, and it is why truncation is no longer
   an error. Injectivity is by construction: a collision costs one syllable.
4. **Types are references, not structures.** Type annotations still enter the
   hash, but nominally: an interface is hashed once and referred to by name
   (Q3). Hashing the full type structure at every use would duplicate the
   interface's own name and make a name change propagate for no information.
5. **No effect signature.** molfu is pure (Q10); `E_f` has nothing to describe.
   If effects ever arrive, the slot is there and the version bumps.
6. **The digest stays transitive.** The draft's principle 4 ("only the function
   and its direct call structure") would avoid cascading renames by making a
   name blind to its callees' implementations. molfu keeps content addressing:
   a callee's name is inside the caller's serialization (Q-small locality), and
   `molfu diff` is how a cascade is inspected rather than prevented. The
   `root + affix` prefix is what stays stable and readable through it.

Item 3 is stronger than the draft's: the default digest is one syllable (three
syllables per name), so a name grows only when its structural class is crowded.

`namegen = 3` implements items 1–3 and the field labels; item 4 was already true
of `namegen = 1`; item 5 is vacuous. The certificate is the manifest of
`docs/04-names.md` §4.14, and `check`/`resolve` are §4.13.

## Q15. What identifies a field?

**Resolved: its type alone, not `(interface, type)`.**

A field label is `H(type, with names resolved)`. Deriving it from the pair
`(interface, type)` was the first design, and it is wrong for v0, because an
observation does not carry a type: `kad kansa` says "project the label `kansa`",
and there is nothing in the syntax that says which interface `kad` belongs to.
A label derived from an interface would therefore be uncheckable without the
type checker that M4 has not written yet — the checker would have to guess
which interface to use.

Deriving from the type alone gives three properties that matter:

1. **One label, one type.** `kansa: nili` is the same label in every interface
   that declares it, so labels compose like record labels.
2. **Locality for fields.** Adding or removing an interface never renames a
   field somewhere else. `(interface, type)` would rename every `kansa: nili`
   in the module as soon as the interface around one of them changed.
3. **A field is a check.** Whether a word in field position is right depends on
   the declared type only.

The price is that two unrelated concepts with the same type share a label. In
an untyped v0 that costs nothing (the observation means "this label", and M4
will type it); with types it is the usual record-label semantics, and
disambiguation, if ever wanted, belongs to M4's type-directed resolution, not to
the name.

Three rules make this well defined, and all are checked
(`docs/04-names.md` §4.10):

- **F1** a field word has one type in the module;
- **F2** an interface may not declare two fields of the same type;
- **F3** a field type may name only an interface, so an interface never depends
  on a definition — which is what lets interfaces be named before anything
  observes a field;
- **F4** an observed field must be declared, or be a prelude accessor. This is
  the one place where the "no reserved words, no external vocabulary" stance
  bends: the prelude accessors are fixed external text, exactly like an
  undeclared type name.
