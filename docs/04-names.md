# 04 — Names

## 4.1 Every identifier is derived

molfu has exactly one kind of identifier, and **nothing in the language lets you
choose it**. A name is a function of the program's structure: its AST, its call
graph, and — for a field — its type. There is no syntax for "this is called
foo", no display name, no tag, no annotation, and no comment the compiler reads.
The invariant is:

> every identifier in a program is derived; the program's text cannot state
> what anything is called.

That leaves one question: the text has to spell a definition somehow *before*
the name can be computed, because the name depends on the whole module. The text
that gets written first is therefore a **draft**, and a draft is not a program.

| | what it is | status |
|---|---|---|
| **draft** | a text whose words are not names | denotes a program; is not one |
| **program** | canonical source: every word already is its derived name | what the language defines |

A draft's words have no contract at all beyond being words of a valid shape
(`docs/01-words.md`): nothing compares them to anything, nothing records them,
and `resolve` overwrites them (§4.4). Three consequences follow:

- two drafts that differ only in their words denote **the same program**, with
  the same names, the same artifacts, and the same meaning;
- writing a word is not naming anything, and there is nothing to agree or
  disagree with — the mapping runs draft → program and never back;
- the only text that is a program in the strict sense is the **canonical**
  source, in which every word already is the name it denotes.

So the workflow is not "choose names and have them overwritten"; it is "write a
draft, and let the names appear".

```
draft       kad = 0 .
program     dapagop = 0 .
```

A draft is not a language feature either: the grammar does not define a second
kind of identifier, and no rule says what a draft's words mean. It is the input
the resolver happens to accept, and it is meaningful only because it is
incomplete. That is what keeps the invariant exact: *every identifier a program
has is derived*, and what a draft writes is not an identifier.

`molfu check` reports, for every word of a draft, the name it becomes, and exits
non-zero unless the text is already a program. `molfu resolve` prints the
program (§4.13). The repository keeps the two apart: `drafts/` holds the readable
drafts, comments and all, and `examples/` holds the programs they denote.

**Why not make the author write the names directly?** Because a name depends on
the module, so it cannot be known while the module is being written: a program
would have to be written and then rewritten until it reached a fixed point, by
hand. `resolve` is that fixed point computed, and `check` is the test that it has
been reached. The alternative — an anonymous definition referenced by a
structural anchor — would make the source unreadable and would make the
checker's job the author's job.

## 4.2 Why compute names

- **Nothing to choose.** The only words an author types belong to a draft, which
  is not a program; the identifiers themselves are given (§4.1).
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
  → parse                     (a draft: words, comments, positions)
  → resolve references        (definition graph, local binders)
  → normalize                 (erase the draft's words, comments, positions,
                               declaration order; alpha-rename locals)
  → condense SCCs             (reachability closure)
  → topological order
  → structural signature      (kind, recursion, arity, branching, calls)
  → feature vector per SCC
  → canonical serialization
  → SHA-256 → base 85 → root + affix + digest + ending
  → dedupe / collision check (grow the digest on a collision)
  → manifest + structural certificate
```

Each step is deterministic. No step consults a clock, a random source, a
filesystem order, or the spelling of a word in the draft.

## 4.4 Normalization

Normalization makes two sources that differ only in irrelevant ways identical.

Erased:

- the spelling of every word of the draft — top-level and local,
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
literal is a fixed self-reference, not a word of the draft; it is kept as-is and
needs no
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
(G3
  (M I0 4:nili 5:surema)         interface: its field types, no labels
  (M F0 4:nili (l1 @0))          definition: kind, annotation, body
)
```

Markers, all serialization-only:

| marker | meaning |
|---|---|
| `@k` | local binder, de Bruijn index |
| `%k` | a member of the same component, canonical position |
| `#<name>` | another component, by name |
| `?<word>` | a name this module does not define |
| `S` / `TS` | `#`, the object under definition |
| `(: e T)` | an ascription |
| `(-> d c)` | an arrow type |
| `(r T …)` | a record type: its field types, no labels |
| `(o "label" …)` | an observation, by field label (§4.10) |

A component's members are serialized in every order they can be written in, and
the least serialization is kept, so the order of the members never reaches the
hash. Above `permuteLimit = 6` members the written order is used.

## 4.8 Morphology

A name is a **stem** and an **ending**, and every part is made of syllables
`C V`:

```
term   = root + affix + digest + C        three syllables and a consonant
field  =         digest        + C C V    one syllable and three letters
```

The ending is the word's **declension**. `docs/01-words.md` decides a word's
shape from how it ends — one final consonant is a term, a final consonant pair
and a vowel is a field — so the ending, and nothing else, tells the two
categories apart. No name carries a marker at its front saying which kind it is;
the shape does that, the way Lojban tells a brivla from a cmene by its last
letter rather than by a prefix.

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
base-85 digit in little-endian order. Every syllable is one of the 85 `C V`
pairs of `docs/01-words.md`, so a stem is always an alternation of consonant and
vowel, and the ending decides the shape with no ambiguity.

**Ending.** One consonant for a term, from the same number; `C C V` for a field.
A term therefore ends in a consonant, and a field ends in a vowel preceded by a
pair: the two shapes of §1, produced by the ending alone.

So the default term name is **three syllables and a consonant** — `dapagop` for
`kad = 0 .` — and the whole space of one structural class is
`85 * 17 = 1445`, about 10.5 bits. That is deliberately small: names are short
first and unique second. Two components whose serializations differ but whose
digests agree do not collide, they cost a syllable: the digest grows by one
syllable and the name is retried (§4.9). In a module of a few hundred
definitions of the same shape, some names are therefore four or five syllables
long, and that is the intended trade.

The alternative — a fixed long digest — buys collision-freedom up front with
seventeen-character names for every definition, including the first one in a
file. Growing on collision puts the length where the multiplicity is.

A field has no kind, arity or branching to describe, so its stem is the digest
alone: a field name is five letters, `cuvbo`, and nothing in it is readable.
That is the honest encoding: a field's only structure is its type, and a label
is only ever used where that type is known. It is derived in §4.10.

## 4.9 Collisions, dedupe, and injectivity

- **Dedupe.** Two components with the *same* serialization are the same
  definition: they get one name, and the words of the draft that resolved to it
  are remembered as a diagnostic (`check` prints them; the manifest does not,
  because a draft's words are not part of the program).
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

A field has no body, so the only content it has is its **type**:

```
field label = H(field type, with every name resolved to a machine name)
```

That is the whole rule, and it is deliberately not `(interface, type)`. A label
is what an observation names, and in v0 an observation carries no type
(`docs/99-open-questions.md` Q15): `kad kansa` says "project the label `kansa`",
not "project field 2 of `surema`". Deriving a label from its type alone gives
three properties that `(interface, type)` would not:

- **One label, one type.** Two interfaces that both declare `kansa: nili` share
  the label, which is what makes a label usable across types.
- **Locality for fields.** Adding or removing an interface never renames a
  field somewhere else, because no label mentions an interface.
- **A label is a check, not a definition.** The same word in field position is
  right or wrong depending only on the declared type.

Four rules follow, and all four are checked:

> **F1** A field word has one type in the module.
> **F2** An interface may not declare two fields of the same type — they would
> be one label, and there would be no canonical order between them.
> **F3** A field type may name only an interface. A type names a type, so an
> interface never depends on a definition; that is what lets the interfaces be
> named before anything observes a field.
> **F4** A field that is observed (`a f b`, `# f = e`) must be declared by some
> interface, or be a prelude accessor. There is nowhere else a label could come
> from.

A field name is the same morphology with the field ending (§4.8):

```
field = digest(1 syllable) + C1 + C2 + V
```

`kansa: nili` is `cuvbo`: five letters, ending in a pair and a vowel. Nothing is
prefixed — the field shape is the ending, exactly as `docs/01-words.md` says —
so a name never carries a marker saying which category it belongs to. The space
is `85 * 17 * 17 * 5 = 122825`, about 17 bits, and the digest grows by a
syllable on collision, assigned in the order of the type serializations so that
growth does not depend on declaration order.

The prelude accessors (`sumta`, `dikta`, `pilta`, `mazda`, `dunpa`, `vorta`) are
fixed external text, like an undeclared type name: a module may use them without
declaring them, and they keep their spelling in the hash.

## 4.11 Tags

A tag pins a name by mixing a string into the feature vector. It is the escape
hatch for deliberate stability, for the interface a stranger links against, and
for a name you want to survive an algorithm bump.

```
sortax "sort" = …        -- the string is part of the definition's signature
```

A tagged definition is exempt from irrelevance: changing its tag changes its
name. Tags are the only way to influence a name. A tag is a string, not a word of a
draft: it is content, it survives into the program, and it is visible in the
source.

## 4.12 Stability properties

| Property | Statement |
|---|---|
| **Determinism** | Same source → same names, always. |
| **Irrelevance** | Comments, the draft's words, positions, declaration order, field order, clause order, and file split never change a name. |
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
molfu check draft.molfu          # every word, and the name it becomes
molfu resolve draft.molfu        # the program (names in place of the draft's words)
molfu names program.molfu        # the manifest / structural certificate
molfu diff before.molfu after.molfu
```

`molfu check` exits non-zero unless every word already *is* the name it derives
to, so it is usable as a build step: a tree of canonical source passes, and a
draft does not.
`molfu resolve` is the same computation printing the fixed point; a module is
canonical exactly when `resolve` is the identity on it, which is what `check`
reports with no `*`.

```
$ molfu check drafts/stream.molfu
names
  * surema  nepakup
  * kad     kapajur
  * sorkon  fapapon
fields
  * kansa  cuvbo
  * resta  puvge
0 of 5 draft words are already names

$ molfu resolve drafts/stream.molfu
nepakup { cuvbo: nili, puvge: nepakup } .
kapajur : nepakup = { # cuvbo = 0 ; # puvge = # } .
fapapon : nili = kapajur cuvbo .

$ molfu check examples/stream.molfu     # the program that draft denotes
names
    nepakup  nepakup
    kapajur  kapajur
    fapapon  fapapon
fields
    cuvbo  cuvbo
    puvge  puvge
5 of 5 draft words are already names (canonical)
```

`examples/` is the fixed point of `drafts/`: `resolve` maps one to the other, and
`lake test` holds the two together, so the claim "names are derived, never
written" is checked by the repository and not only by the prose. Each program in
`examples/` carries, as a trailing comment, the same program written with English
words — a reading aid, since a derived name says nothing about intent. The
comment cannot disturb the program: it is erased before hashing, which is the
same reason `check` still calls the file canonical.

Bound variables are not part of the ABI: they are alpha-renamed before hashing,
so `resolve` leaves them as written, which also makes it idempotent.

`molfu diff` matches components by *name*, not by draft word: renaming a word is
not a change. It prints `  name  (words)` for a stable name, `- name` and
`+ name` for a name that disappeared or appeared, and exits non-zero when
anything moved.

## 4.14 The manifest and the structural certificate

namegen emits `molfu.names.json`:

```json
{
  "namegen": 3,
  "names": {
    "dapagop": {
      "kind": "data",
      "type": "⊥",
      "recursive": false,
      "arity": 0,
      "branches": 0,
      "calls": 0,
      "source": [],
      "digest": "200a20d406122bf2f1136ef4d607193b4b1f1965ee67bfe709a0fac3ad9613da"
    }
  },
  "fields": {
    "cuvbo": {"type": "nili"},
    "puvge": {"type": "surema"}
  }
}
```

A name cannot be inverted into a structure, so the manifest keeps the structure
next to the name. It is the certificate of §4.2 of the proposal: `kind`,
`recursive`, `arity`, `branches`, `calls` are the signature; `digest` is the
commitment; `fields` lists every derived field label with the type it is derived
from. Nothing in the manifest mentions a draft: the words that were resolved
here are diagnostics of `check`, and a program does not have them. The manifest
is regenerated on every build and is never edited by hand.

## 4.15 Versioning

`namegen = 3` is part of every serialization and of the manifest. Changing the
morphology — the root or affix tables, the digest length, the syllable mapping,
the field encoding — bumps the version. A bump changes every name in every
module. That is a deliberate, recorded break, not an accident. The name ABI is
versioned like any other interface.

`namegen = 1` was the pre-morphology algorithm: six syllables of hash and a
consonant, no root, no affix. It is retired. `namegen = 2` began with a
six-syllable digest and was shortened to one syllable plus growth before it was
ever shipped; the version did not move, because no artifact outside this
repository had been built with the longer form. `namegen = 3` derives field
labels and takes them out of the interface serialization: a label is a function
of its type, so writing it into the interface's own hash would be circular. It
also replaced the field's `xi` prefix with the declension ending of §4.8, and
that moved the names of every definition that observes a field, because a label
is in the observation's serialization. The version did not move a second time
for the same reason as `namegen = 2`: nothing outside this repository had been
built with the prefixed form.

## 4.16 Implementation

`Molfu/Sha256.lean` is a hand-written FIPS 180-4 implementation and
`Molfu/Names.lean` is the namegen pipeline; both are dependency-free like the
rest of the implementation.

Implemented (`namegen = 3`):

1. `collect` — one `Decl` per named item, in source order. Program items are not
   named; two declarations spelled with the same word are an error.
2. Reference edges — `refsExpr` / `refsTy`, with parameters pushed onto the
   binder stack.
3. `closure` and `sccIds` — the condensation, by reachability.
4. `feats` — kind, recursion, arity, branching per component.
5. `serialOf` — every member permutation up to `permuteLimit = 6`, keeping the
   least serialization.
6. `nameAll` — dependency-first; `rootOf`, `affixOf`, `tailOf`; a collision
   registry that grows the digest and retries.
7. SHA-256, base-85 digits, the manifest with the structural certificate.
8. `collectFields` and `labelMap` — field labels (§4.10), with F1–F4 checked.
   Interface components are named first, because a label needs an interface's
   machine name and an interface depends only on interfaces.
9. `Resolve.run` — `check` and `resolve` (§4.13).
10. `tests/TestRunner.lean` — `exampleTests` holds `drafts/` and `examples/`
    together: resolving a draft must give the program beside it, and that
    program must be canonical.

Next is M4, type checking: nominal interfaces, observation typing, and the rule
that codata is not unifiable (`docs/03-codata.md`). The name layer does not need
to move for that.

Still open on this side of the boundary: the manifest's `source` field is empty
(positions are dropped during normalization, so §4.4 makes it a tool concern),
and name generation treats the prelude vocabulary as fixed, external text rather
than resolving it against a real prelude module (M6).
