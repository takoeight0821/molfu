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
> to a variable. `du(codata, codata)` is a type error.

This is the Verse calculus's own `u-fail` rule — "a lambda is stuck, not
failed" — generalized from lambdas to all codata. It is not a new principle; it
is the same principle applied to more values.

## 3.2 Interfaces

A codata type is declared as an interface: a set of named fields, each with a
type.

```
ka surema (kansa: nilji, resta: surema)
```

Reads: "the interface `surema` has field `kansa` of type `nilji` and field
`resta` of type `surema`."

- Field names are **predicate words** (vowel-final). They are vocabulary, not
  bindings, so they are hand-written.
- Type names are predicate words too. `nilji` is the integer type.
- An interface is a type; it is never a value. You cannot put an interface in a
  tuple.

Interfaces are open in the sense that a module may declare new ones. Interfaces
are closed in the sense that a field set cannot be extended after declaration.

## 3.3 Objects

An object is a codata value. It is defined by a set of copattern clauses: one
per field, giving the field's value.

```
la kad : surema = du(kansa(kad), 0); du(resta(kad), kad)
```

Reads: "`kad` is a `surema` whose `kansa` is 0 and whose `resta` is `kad`."

- The left side of each clause is an **observation** of the object being
  defined: a field applied to the object's name.
- The right side is the field's value. It may be a choice; see §3.5.
- Every field of the interface must have a clause. A missing clause is an
  error; an extra clause is an error.
- The object's name is a **name** word, like any other user binding. It gets a
  mechanical name in the ABI.

A clause is written with `du`, but it is **definitional, not unification**. The
left side names a field of the object being defined; the right side is that
field's value. The type checker tells the two apart: if the left side is an
observation of a codata-typed name under definition, the `du` is a clause;
otherwise it is a runtime equation. §3.1's rule still holds — a codata value
never appears on either side of a *runtime* `du`.

The object is recursive: `resta(kad)` is `kad` itself. This is how streams and
infinite structures are written.

## 3.4 Observation

An observation is an application of a field to an object:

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
la kad : surema = du(kansa(kad), 1 2); du(resta(kad), kad)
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
observation is a third such boundary.

The alternative — letting the choice escape the object and duplicate the
observation context — is what molfu rejects. It would turn every object into a
search tree. The commit rule keeps an object a single value.

## 3.6 First-class codata

A codata value is a value. It can be:

- **stored in a tuple**: `(kad, 1)` is a tuple whose first element is an object.
- **passed to a function**: `la xanpan ban = panen(kad, ban)`.
- **returned from a function**: `la makad ban = (kad, ban)`.
- **stored in a codata field**: `ka vara (nervo: surema)` and
  `la vad : vara = du(nervo(vad), kad)`.

This is the point of the design. Earlier attempts in this workspace flatten
copatterns into lambdas, which loses the object's identity and makes
"covalues inside data structures" an open question. molfu keeps the object as
a value and makes storage ordinary.

### What storage costs

Because unification never compares two codata values, data that contains codata
is not itself unifiable *as a whole*. But it can still be pattern-matched,
provided the codata components are bound to variables:

```
du(ban, (vun, tam))        -- vun binds to the object; no comparison happens
du((kad, 1), (kad, 1))     -- type error: compares two objects
```

So a list of streams works: the list's spine is data and is matched
structurally; the elements are codata and are only bound, never compared. This
is the case the earlier designs could not express.

## 3.7 Recursion and confluence

Codata is inherently recursive: a stream's tail is another stream. The Verse
calculus's confluence theorem (Theorem 4.1) excludes recursion and lambda
unification. molfu's codata is both recursive and lambda-like.

Therefore:

> **v0 makes no confluence claim.** The reduction relation is defined and is
> deterministic, but it is not proved confluent. A well-behaved subset (no
> recursive codata, no lambda unification) inherits the paper's theorem.

This is a recorded gap. The alternative — restricting codata to be non-recursive
— would remove streams and objects, which is the whole point. The other
alternative — proving skew confluence for the full calculus — is future work.

## 3.8 Evaluation order

The Verse calculus does not formalize an evaluation strategy; it only asserts
that "fair outermost evaluation should normalize". molfu v0 chooses:

- **Outermost, left to right.** An expression is reduced at the outermost
  position that is a redex.
- **Observations are outermost.** `kansa(e)` reduces only when `e` is a head
  value.
- **No reduction under a lambda**, except as needed to reach a head value.

This is a choice, not a theorem. It is stated so that the implementation has a
fixed target. Fairness for recursive codata is not proved in v0; a stream whose
observation diverges will diverge.

## 3.9 Worked example

```
ka surema (kansa: nilji, resta: surema)

la nat : surema = du(kansa(nat), 0); du(resta(nat), nat)

la natsun ban : surema = du(kansa(natsun(ban)), ban); du(resta(natsun(ban)), natsun(sumji(ban, 1)))

pa(kansa(natsun(0)))            -- 0
pa(kansa(resta(natsun(0))))     -- 1
pa(kansa(resta(resta(natsun(0)))))  -- 2
```

`natsun` is a function returning an object. Each application creates a new
object; each object's tail is another object. Nothing is computed until a
`kansa` is observed. The three `pa(…)` expressions observe the same definition
at three depths.

A tuple of objects:

```
la paron ban = (natsun(ban), natsun(ban))

pa(kansa(paron(0)(0)))     -- 0, from the first element
```

The tuple is data; its elements are codata. The tuple is pattern-matched; the
elements are only observed. `paron(0)` is a tuple; `paron(0)(0)` indexes its
first element, which is the object `natsun(0)`; `kansa(…)` observes it.
