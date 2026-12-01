# 04 — Names

## 4.1 One layer of identifiers

molfu has exactly one layer of identifiers, and it is computed.

| Layer | Written by | Shape | Role |
|---|---|---|---|
| **handle** | anyone; it is not a name | term, or field | a placeholder the checker resolves |
| **name** | namegen | term, or field | the identifier, in the ABI and in the canonical source |

The word a programmer types in a binding position is a **handle**, not a name.
It only has to be a word of the right shape and has to be used consistently;
nothing about its spelling survives. `molfu check` reports, for every handle,
the name it should have been; `molfu resolve` prints the canonical module with
the handles replaced. Writing a program therefore means writing handles,
checking, and — if you care to — copying the names back.

```
programmer writes      kad = 0 .
checker says           kad  ->  dapavid
canonical source       dapavid = 0 .
```

There is no display name anywhere: no comment, no tag, no metadata, no field of
the manifest, and no source position carries a human-chosen name that has to
agree with the derived one. The handle exists only so the source can be written
and read by a human; it is erased before anything is hashed (§4.4).

**Why not hide the names entirely?** Because a reference needs a spelling. The
handle is that spelling, and it is the one place where a wrong answer is
harmless: the checker replaces it. The alternative — an anonymous definition
referenced by a structural anchor — would make the source unreadable and would
make the checker's job the author's job.

## 4.2 Why compute names

- **Nothing to bikeshed.** The only words a programmer types are handles, and
  the checker overwrites them.
- **ABI stability.** An unrelated edit does not rename anything, so downstream
  code and caches stay valid.
- **Content addressing.** A definition's name is a commitment to its content.
  Two identical definitions get one name and one artifact.
- **Readable structure.** The first two syllables of a name say what the
  definition *is*: its kind, its recursion, its arity and its branching
  (§4.8). A name is not an opaque hash.
- **Reproducible builds.** Same source, same names, bit for bit.

## 4.3 The pipeline

```
source
  → parse                     (handles, comments, positions)
  → resolve handles           (definition graph, local binders)
  → normalize                 (erase handles, comments, positions,
                               declaration order; alpha-rename locals)
  → condense SCCs             (reachability closure)
  → topological order
  → structural signature      (kind, recursion, arity, branching, calls)
  → feature vector per SCC
  → canonical serialization
  → SHA-256 → base 85 → root + affix + digest + terminator
  → dedupe / collision check (grow the digest on a collision)
  → manifest + structural certificate
```

Each step is deterministic. No step consults a clock, a random source, a
filesystem order, or the spelling of a handle.

## 4.4 Normalization

Normalization makes two sources that differ only in irrelevant ways identical.

Erased:

- the spelling of every handle — top-level and local,
- comments,
- source positions and file paths,
- declaration order, interface field order, clause order,
- the split of the module into files.

Kept:

- the AST shape,
- literals,
- references to prelude words (fixed external vocabulary),
- type annotations,
- tags.

Local binders are alpha-renamed to de Bruijn indices. Top-level references are
resolved to definition nodes and then replaced by names. `#` in a codata
literal is a fixed self-reference, not a handle; it is kept as-is and needs no
alpha-renaming.

## 4.5 The definition graph and SCCs

Nodes are top-level definitions. An edge `A → B` means "A references B", in its
body, in its annotation, or in its field types.

The graph is condensed into strongly connected components. A recursive group is
one SCC and is hashed as one unit. The condensation is a DAG; it is
topologically sorted. An SCC's name therefore depends only on its own content
and on the names of the SCCs it references — never on its position in the file.

## 4.6 The structural signature

A component's signature is what the name says about it:

```
kind      = "data" | "codata" | "function" | "interface"
recursive = the component references itself (its size is 1 with a self edge,
            or it is a cycle of several definitions)
arity     = the largest parameter count among its members
branches  = the number of `|` nodes in its bodies, quantized
calls     = the number of other components it references
```

`kind`, `recursive`, `arity` and `branches` are visible in the word (§4.8);
`calls` is recorded in the manifest. The full serialization (§4.7) is what the
digest commits to, so a name still changes when anything else about the
definition changes.

`kind` is the definition's elimination rule: `data` is eliminated by
unification, `codata` by observation, `function` by application. `function` is
the default; `data` marks a body that is a tuple or an integer, and `codata`
marks a body that is a codata literal. An `interface` declaration is a type, not
a value, so it has no body: its signature is its field set.

Since molfu has no general application, a `function` is called by storing it in
a codata field and observing that field with arguments
(`docs/99-open-questions.md` Q11). The kind is still a useful distinction,
because a lambda body and a literal body have different shapes.

## 4.7 Canonical serialization

One component is serialized with length prefixes, so no value can contain a
delimiter that another value could mimic:

```
(G2
  (M I0 ...)                     interface: its canonical field set
  (M F0 4:nili (l1 @0))          definition: kind, annotation, body
)
```

Markers, all serialization-only:

| marker | meaning |
|---|---|
| `@k` | local binder, de Bruijn index |
| `%k` | a member of the same component, canonical position |
| `#<name>` | another component, by name |
| `?<handle>` | a name this module does not define |
| `S` / `TS` | `#`, the object under definition |
| `(: e T)` | an ascription |
| `(-> d c)` | an arrow type |

A component's members are serialized in every order they can be written in, and
the least serialization is kept, so the order of the members never reaches the
hash. Above `permuteLimit = 6` members the written order is used.

## 4.8 Morphology

A name is four parts, and each part is made of syllables `C V`:

```
name = root + affix + digest + terminator
        1       1       6         1 consonant
```

**Root.** Consonant by kind, vowel by recursion:

| kind | plain | recursive |
|---|---|---|
| data | `da` | `de` |
| codata | `ka` | `ke` |
| function | `fa` | `fe` |
| interface | `na` | `ne` |

**Affix.** Consonant by arity, then vowel by branching:

| arity | consonant | | branches | vowel |
|---|---|---|---|---|
| 0 | `p` | | 0 | `a` |
| 1 | `t` | | 1 | `e` |
| 2 | `k` | | 2 | `i` |
| 3 | `s` | | 3 or more | `o` |
| 4 or more | `m` | | | |

So `kat` reads "codata, arity two", `fe` reads "function, recursive", and the
prefix of a name can be read without looking anything up.

**Digest.** One syllable, from the SHA-256 of the serialization, read as a
base-85 digit in little-endian order, then a terminator consonant from the same
number. Every syllable is one of the 85 `C V` pairs of `docs/01-words.md`, so a
name is always consonant-initial, vowel-consonant alternating, and
consonant-final: term-shaped, which is the shape of a value.

So the default name is **three syllables and a consonant** — `dapavid` for
`kad = 0 .` — and the whole digest space of one structural class is
`85 * 17 = 1445`, about 10.5 bits. That is deliberately small: names are short
first and unique second. Two components whose serializations differ but whose
digests agree do not collide, they cost a syllable: the digest grows by one
syllable and the name is retried (§4.9). In a module of a few hundred
definitions of the same shape, some names are therefore four or five syllables
long, and that is the intended trade.

The alternative — a fixed long digest — buys collision-freedom up front with
seventeen-character names for every definition, including the first one in a
file. Growing on collision puts the length where the multiplicity is.

**Field names** are the same idea with the field shape (consonant-initial,
vowel-final, exactly one internal consonant pair). They are derived in §4.10.

## 4.9 Collisions, dedupe, and injectivity

- **Dedupe.** Two components with the *same* serialization are the same
  definition: they get one name and one manifest entry, and the entry lists
  every handle that resolved to it.
- **Collision.** Two components with *different* serializations must not share a
  name. When the digest of a new component lands on a name already taken by a
  different serialization, the digest grows by one syllable and the name is
  retried: `85 ^ 2 * 17`, then `85 ^ 3 * 17`, and so on. A collision costs
  length, never correctness, so the name is injective by construction.
- **Order.** Components whose dependencies are all named are compared by their
  serializations, and the least is named first. So which component keeps the
  short name on a collision is a function of content, not of the order the
  source declared them in (§4.4).
- **Injectivity is by construction**, and the manifest is checked against it
  before it is written.

## 4.10 Fields

A field has no body, so it has no content to hash in the way a definition does.
What a field *is* is its position in its interface:

```
field id = (interface name, field type, occurrence index among fields of
            that same type)
```

The occurrence index is needed only when an interface has two fields of the
same type, and there is no canonical order for those, so:

> **An interface may not declare two fields of the same type.** This is
> checked, not assumed. It is what makes field order irrelevant (§4.4): the
> canonical order of a field set is the order of its type serializations.

A field name is therefore derived from structure alone, and is field-shaped:

```
field = xi + digest(2 syllables) + C1 + C2 + V
```

`xi` marks a field, the two syllables are the digest of the field id, and the
`C1 C2 V` tail provides the single internal consonant pair and the final vowel
that the field shape requires. The digest grows by a syllable on collision, as
for definitions, so a field name is injective too.

Because a field name is derived, an observation is a *check*, not a lookup: a
handle in field position (`a f b`, `# f = e`) must resolve to the derived name
of a field of the interface of `a` — or of a primitive codata field, for the
prelude words.

## 4.11 Tags

A tag pins a name by mixing a string into the feature vector. It is the escape
hatch for deliberate stability, for the interface a stranger links against, and
for a name you want to survive an algorithm bump.

```
sortax "sort" = …        -- the string is part of the definition's signature
```

A tagged definition is exempt from irrelevance: changing its tag changes its
name. Tags are the only way to influence a name. A tag is a string, not a
handle: it is content, and it is visible in the source.

## 4.12 Stability properties

| Property | Statement |
|---|---|
| **Determinism** | Same source → same names, always. |
| **Irrelevance** | Comments, handles, positions, declaration order, field order, clause order, and file split never change a name. |
| **Locality** | Changing a definition changes its SCC and its transitive callers only. |
| **Injectivity** | Distinct serializations get distinct names; a collision grows the digest. |
| **Shape safety** | Generated names are always well-shaped: term-shaped for definitions, field-shaped for fields. |
| **Readability** | The first two syllables carry kind, recursion, arity, and branching. |

Locality is transitive on purpose: a callee's name is inside a caller's
serialization, so changing the callee renames the caller. That is what content
addressing means, and it is the price of never having to trust a stale name. The
`root + affix` prefix is the part that stays readable through such a change.

## 4.13 The workflow: `check` and `resolve`

```
molfu check program.molfu        # every handle, and the name it should be
molfu resolve program.molfu      # the canonical module (names in place of handles)
molfu names program.molfu        # the manifest / structural certificate
molfu diff before.molfu after.molfu
```

`molfu check` exits non-zero when any handle differs from its derived name, so
it is usable as a build step: a repository whose sources say what the checker
says is a canonical source tree. `molfu resolve` is the same computation
printing the fixed point; a module is canonical exactly when
`resolve` is the identity on it.

`molfu diff` matches components by *name*, not by handle: renaming a handle is
not a change. It prints `  name  (handles)` for a stable name, `- name` and
`+ name` for a name that disappeared or appeared, and exits non-zero when
anything moved.

## 4.14 The manifest and the structural certificate

namegen emits `molfu.names.json`:

```json
{
  "namegen": 2,
  "names": {
    "dapavid": {
      "kind": "data",
      "type": "⊥",
      "recursive": false,
      "arity": 0,
      "branches": 0,
      "calls": 0,
      "handles": ["kad"],
      "fields": [],
      "source": [],
      "digest": "ec85778565e06f65ae211a7cbba450b37a56fc7fb7e3244b6b75f39826923918"
    }
  }
}
```

A name cannot be inverted into a structure, so the manifest keeps the structure
next to the name. It is the certificate of §4.2 of the proposal: `kind`,
`recursive`, `arity`, `branches`, `calls` are the signature; `digest` is the
commitment; `handles` records which spellings resolved here (metadata for
`check`, never hashed); `fields` lists an interface's derived field names in
canonical order. The manifest is regenerated on every build and is never edited
by hand.

## 4.15 Versioning

`namegen = 2` is part of every serialization and of the manifest. Changing the
morphology — the root or affix tables, the digest length, the syllable mapping,
the field encoding — bumps the version. A bump changes every name in every
module. That is a deliberate, recorded break, not an accident. The name ABI is
versioned like any other interface.

`namegen = 1` was the pre-morphology algorithm: six syllables of hash and a
terminator, no root, no affix. It is retired. `namegen = 2` began with a
six-syllable digest and was shortened to one syllable plus growth before it was
ever shipped; the version did not move, because no artifact outside this
repository had been built with the longer form.

## 4.16 Implementation

`Molfu/Sha256.lean` is a hand-written FIPS 180-4 implementation and
`Molfu/Names.lean` is the namegen pipeline; both are dependency-free like the
rest of the implementation.

Implemented (`namegen = 2`):

1. `collect` — one `Decl` per named item, in source order. Program items are not
   named; duplicate handles are an error.
2. Reference edges — `refsExpr` / `refsTy`, with parameters pushed onto the
   binder stack.
3. `closure` and `sccIds` — the condensation, by reachability.
4. `feats` — kind, recursion, arity, branching per component.
5. `serialOf` — every member permutation up to `permuteLimit = 6`, keeping the
   least serialization.
6. `nameAll` — dependency-first; `rootOf`, `affixOf`, `tailOf`; a collision
   registry that grows the digest and retries.
7. SHA-256, base-85 digits, the manifest with the structural certificate.

Next (`namegen = 3`, M3.5): field names (§4.10), `check` and `resolve`
(§4.13), the no-duplicate-field-types check, and the manifest's `handles` and
`fields`. Until then, the words in the examples and tests are still handles, and
`molfu names` already reports the name each one has.

Still open on this side of the boundary: the manifest's `source` field is empty
(positions are dropped during normalization, so §4.4 makes it a tool concern),
and name generation treats the prelude vocabulary as fixed, external text rather
than resolving it against a real prelude module (M6).
