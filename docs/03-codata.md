# 03 — Codata

> **Surface syntax note.** The examples below were written before the bridi
> rewrite. Read `field(#)` as the clause `# field = …` and `field(x)` as the
> observation `x field`. `docs/05-grammar.md` §5.2 is the current grammar, and
> the M1 parser implements it. How a *parameterised* definition is called (the
> `natsun(0)` form below) is Q11 in `docs/99-open-questions.md`.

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
```

Reads: "the interface `surema` has field `kansa` of type `nili` and field
`resta` of type `surema`."

- Field names are **field-shaped words** (vowel-final with one internal
  consonant pair). They are labels, not bindings, so they are hand-written.
- Type names are **term-shaped words**. `nili` is the integer type.
- An interface is a type; it is never a value. You cannot put an interface in a
  tuple.

Interfaces are open in the sense that a module may declare new ones. Interfaces
are closed in the sense that a field set cannot be extended after declaration.

An interface name **is** the type. Two interfaces with the same field set are
still different types: an object of one is not an object of the other. The field
set is the interface's definition, and matching a literal's clause heads to an
interface's fields is structural *inference*. The type annotation resolves the
ambiguity when several interfaces share a field set. Type equality is name
equality; value equality is bisimulation (§3.1). The type checker is a static
approximation: it compares names, while the dynamic identity of objects compares
definitions.

## 3.3 Objects

An object is a codata value. It is defined by a set of copattern clauses: one
per field, giving the field's value. The clauses are written in a braced
literal. The hole `#` stands for the object being defined.

```
kad : surema = { # kansa = 0 ; # resta = # }
```

Reads: "`kad` is a `surema` whose `kansa` is 0 and whose `resta` is `kad`."

- Each clause is `field(target) = value`, where `target` is `#` or another
  observation of `#`. The outermost observation names the field being defined;
  the target is the object it is defined on. The first projection in the path
  is the field the clause refines.
- `#` is the object being defined. It may appear on the left side (as the
  target) and on the right side (as the object).
- The clauses are separated by `;`.
- The right side is the field's value. It may be a choice; see §3.5.
- Every field of the interface must have a clause. A missing clause is an
  error; an extra clause is an error.
- The literal's type is the interface whose field set matches the set of first
  projections in its clauses. The interface name is the type; the field set is
  only how the interface is inferred. The definition's type annotation resolves
  an ambiguity.
- The literal is an expression. It can be stored in a tuple, passed to a
  function, returned, or stored in a field.
- The object's name is a **term-shaped** word, like any other user binding. It
  gets a mechanical name in the ABI.

A clause is written with `=`, but it is **definitional, not unification**. The
left side names a field of the object being defined; the right side is that
field's value. The **shape** tells the two apart: the left side's head is
field-shaped, so the parser already knows it is a clause and not a runtime
equation. No type checker is needed for the discrimination. §3.1's rule still
holds — a codata value never appears on either side of a *runtime* `=`.

The object is recursive: `# resta` is `#` itself. This is how streams and
infinite structures are written. `#` is valid only inside a literal; outside
one it is a parse error. A codata definition's right side is a literal; an
unbraced sequence of equations is not a codata definition.

## 3.4 Observation

An observation is a field applied to an object (a bridi in the current
syntax):

```
kansa(kad)      →  0
kansa(resta(kad))  →  0
```

Observation is the only way to eliminate a codata value. There is no pattern
match, no projection on the raw object, no "unwrap".

Observation is **lazy**: nothing is computed until a field is observed. Defining
`kad` allocates nothing. Observing `kansa(kad)` computes the first field only.

## 3.5 Observation is commit

A field's value may be a choice:

```
kad : surema = { # kansa = 1 2 ; # resta = # }
```

The field `kansa` has two candidate values. Observing it must produce one value,
because an observation is a value boundary. The rule:

> **Observing a field resolves choices inside it to their first value.** The
> observation behaves like `one{…}`.

So `kansa(kad)` is `1`, and always `1` — the calculus is deterministic, so the
first value is always the same. No memoization or mutable state is needed; the
commitment is a consequence of determinism, not of storage.

This is the same boundary as `one` and `all` in the core: inside the argument of
`one` or `all`, a choice is resolved before the outer expression continues. An
observation is a third such boundary. More precisely it is a `split` consumer:
`split{e}⟨f, g⟩` distinguishes failure from a first value and exposes the rest
(§3.7). Observation only needs the first value, so `one` is the special case;
`split` is the general form the paper recommends when effects are in play.

The alternative — letting the choice escape the object and duplicate the
observation context — is what molfu rejects. It would turn every object into a
search tree. The commit rule keeps an object a single value.

## 3.6 First-class codata

A codata value is a value. It can be:

- **stored in a tuple**: `(kad, 1)` is a tuple whose first element is an object.
- **passed to a function**: `xanpan ban = panen(kad, ban)`.
- **returned from a function**: `makad ban = (kad, ban)`.
- **stored in a codata field**: `vara { nervo: surema }` and
  `vad : vara = { # nervo = kad }`.
- **written inline**: `({ # kansa = 0 ; # resta = # }, 1)` is a tuple whose
  first element is a literal.

This is the point of the design. Earlier attempts in this workspace flatten
copatterns into lambdas, which loses the object's identity and makes
"covalues inside data structures" an open question. molfu keeps the object as
a value and makes storage ordinary.

### What storage costs

Because unification never compares two codata values, data that contains codata
is not itself unifiable *as a whole*. But it can still be pattern-matched,
provided the codata components are bound to variables:

```
ban = (vun, tam)        -- vun binds to the object; no comparison happens
(kad, 1) = (kad, 1)     -- type error: compares two objects
```

So a list of streams works: the list's spine is data and is matched
structurally; the elements are codata and are only bound, never compared. This
is the case the earlier designs could not express.

## 3.7 Recursion and confluence

Codata is inherently recursive: a stream's tail is another stream. The Verse
calculus's confluence theorem (Theorem 4.1) excludes "recursion" and lambda
unification. Read carefully, the exclusion is about *letrec*: equations that
build cyclic values, as in the even/odd example
`∃x y. x = ⟨1, y⟩; y = (λz. x); x`. The paper's own argument is that a fixpoint
combinator still gives recursion without losing expressiveness, so
fixpoint-based recursion is not excluded.

molfu's codata literal is a fixpoint, not a letrec equation. It elaborates to
`fix (λself. …)`, so `#` is a lambda-bound variable and no cyclic substitution
is introduced. And because unifying codata is a type error (§3.1), a well-typed
program contains no lambda-unification equation either. The first exclusion is
enforced by the type system (once types are checked); the second is avoided by
elaborating literals to fixpoints rather than to letrec equations.

The observation primitive is the one piece that is genuinely new. It is a
`one`/`split` consumer (§3.5), so its rules are the paper's `split` rules. The
paper's §5.3 says there are no complications replacing `one`/`all` with `split`.
A codata literal is a fixpoint, not a letrec, and typed programs reject codata
unification, so the program stays in the well-behaved fragment. Therefore the
observation rules inherit Theorem 4.1 for well-behaved terms; the remaining
obligation is to show the encoding is faithful. A full proof would re-run the
paper's commutation argument with `split` in place of `one`/`all`.

> **Confluence is inherited, not re-proved.** The reduction relation is
deterministic and the observation primitive is a `split` consumer. The open
design question is resolved; the remaining work is the encoding-faithfulness
proof, not a new confluence theorem. See `docs/99-open-questions.md` Q4.

The alternative — restricting codata to be non-recursive — would remove streams
and objects, which is the whole point. Skew confluence for the full calculus is
no longer needed for the codata extension, because the well-behaved fragment
suffices.

## 3.8 Evaluation order

The Verse calculus does not formalize an evaluation strategy; it only asserts
that "fair outermost evaluation should normalize". molfu v0 chooses:

- **Outermost, left to right.** An expression is reduced at the outermost
  position that is a redex.
- **Observations are outermost.** `kansa(e)` reduces only when `e` is a head
  value.
- **No reduction under a lambda**, except as needed to reach a head value.

The interaction with choice duplication and codata observation is settled by the
boundaries: choices are ordered left to right and consumed at `one`, `all`, and
`split`; an observation is a `split` consumer. Because molfu is pure, choice
duplication is just nondeterminism; there is no effect to duplicate. Progress is
not claimed: the calculus is untyped and can diverge or get stuck. Fairness for
recursive codata is stated as an assumption, not proved; a stream whose
observation diverges will diverge. The remaining obligation is a small-step
proof or a cost model, which is M4 work.

## 3.9 Worked example

```
surema { kansa: nili, resta: surema }

nat : surema = { # kansa = 0 ; # resta = # }

natsun ban : surema = { # kansa = ban ; # resta = natsun(sumi(ban, 1)) }

!{kansa(natsun(0))}            -- 0
!{kansa(resta(natsun(0)))}     -- 1
!{kansa(resta(resta(natsun(0))))}  -- 2
```

`natsun` is a function returning an object. Each application creates a new
object; each object's tail is another object. Nothing is computed until a
`kansa` is observed. The three `!{…}` expressions observe the same definition
at three depths.

A tuple of objects:

```
paron ban = (natsun(ban), natsun(ban))

!{kansa(paron(0)(0))}     -- 0, from the first element
```

The tuple is data; its elements are codata. The tuple is pattern-matched; the
elements are only observed. `paron(0)` is a tuple; `paron(0)(0)` indexes its
first element, which is the object `natsun(0)`; `kansa(…)` observes it.

The same object as a literal, written inline:

```
!{kansa({ # kansa = 0 ; # resta = # })}   -- 0
```

The literal is an expression; it is observed immediately. A literal denotes the
same object whether it is bound to a name or written inline, and it can be
stored wherever a value can.
