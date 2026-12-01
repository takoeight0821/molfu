# 04 — Names

## 4.1 Two layers of identifiers

molfu has two naming layers, and they are deliberately separate.

| Layer | Written by | Shape | Role |
|---|---|---|---|
| **display name** | the programmer | term | source handle, documentation |
| **machine name** | namegen | term | ABI, linking, caching |

- The source uses display names. They are term-shaped, so they are in the same
  shape as machine names and the substitution is shape-preserving.
- The ABI uses machine names. The compiler replaces every display name with the
  computed name of its definition.
- **Display names never enter the machine name.** They are metadata. Renaming a
  display name changes the source and nothing in the ABI.

The source is therefore written in Lojban-shaped words, and the compiled
artifact is written in *different* Lojban-shaped words. The mapping between them
is the manifest (§4.12).

The alternative — anonymous definitions referenced by a structural anchor — is
rejected. It would make the source unreadable and would duplicate the machine
name's job in the editor. Display names are the human handle; the machine name
is the ABI handle.

## 4.2 Why compute names

- **ABI stability.** An unrelated edit does not rename anything, so downstream
  code and caches stay valid.
- **No bikeshedding.** There is nothing to name, so there is nothing to argue
  about.
- **Content addressing.** A definition's name is a commitment to its content.
  Two identical definitions get one name and one artifact.
- **Reproducible builds.** Same source, same names, bit for bit.

## 4.3 The pipeline

```
source
  → parse                     (display names, comments, positions)
  → resolve display names      (definition graph)
  → normalize                  (erase display names, comments, positions,
                                declaration order; alpha-rename locals)
  → condense SCCs              (Tarjan)
  → topological order
  → feature vector per SCC
  → canonical serialization
  → SHA-256 → truncate → syllables
  → dedupe / collision check
  → manifest
```

Each step is deterministic. No step consults a clock, a random source, a
filesystem order, or a display name.

## 4.4 Normalization

Normalization makes two sources that differ only in irrelevant ways identical.

Erased:

- display names of top-level definitions and local binders,
- comments,
- source positions and file paths,
- declaration order,
- the split of the module into files.

Kept:

- the AST shape,
- literals,
- references to prelude functions (fixed vocabulary),
- type annotations,
- tags.

Local binders are alpha-renamed to de Bruijn indices. Top-level references are
resolved to definition nodes and later replaced by machine names. `#` in a
codata literal is a fixed self-reference, not a display name; it is kept as-is
and needs no alpha-renaming.

## 4.5 The definition graph and SCCs

Nodes are top-level definitions. An edge `A → B` means "A's body references B".

The graph is condensed into strongly connected components. A recursive group is
one SCC and is hashed as one unit. The condensation is a DAG; it is topologically
sorted. An SCC's name therefore depends only on its own content and on the names
of the SCCs it references — never on its position in the file.

## 4.6 The feature vector (v1)

For each SCC, in topological order:

```
namegen  = 1
kind     = "data" | "codata" | "function" | "interface"
type     = normalized type annotation, or "⊥" if absent
bodies   = [ canonical body of each member, in canonical order ]
```

A type annotation is a reference to an interface, a tuple, a record, an arrow,
or `⊥`. Normalization replaces display names with machine names, so the type is
nominal and the name is mechanical. An arrow (`nili -> surema`) is serialized
as `(-> d c)`, right-nested; a record as `(r …)` with its fields sorted; a tuple
as `(p …)`. An ascription inside an expression is `(: e T)`, so moving a type
from a definition's head onto the term it annotates changes nothing about the
hash, and changing the type changes it. Interfaces are types, never values (`docs/03-codata.md`
§3.2).

`kind` is the definition's elimination rule: `data` is eliminated by
unification, `codata` by observation, `function` by application. `function` is
the default; `data` marks a definition whose body is a tuple or integer, and
`codata` marks a definition whose body is a codata literal. A function
definition is a lambda over its parameters; a codata definition is a literal,
which elaborates to a fixpoint over a lambda. An `interface` declaration is a
type, not a value, so it has no body: its feature vector is its field set.

Since molfu has no general application, a `function` is called by storing it in
a codata field and observing that field with arguments (`docs/99-open-questions.md`
Q11). The kind is still a useful distinction for the name hash, because a lambda
body and a literal body have different shapes.

`bodies` is the interesting part:

- Each member's body is serialized with local binders as de Bruijn indices.
- References to members of the same SCC become local indices (`%0`, `%1`, …).
  (`%` is serialization notation only; it is not source syntax, so it cannot be
  confused with the codata literal's `#`.)
- References to other SCCs become that SCC's **machine name**.
- A reference to the SCC's own name — an interface naming itself in a field type,
  as in `surema { kansa: nili, resta: surema }`, or a definition calling itself —
  becomes the self marker (`S` in an expression, `TS` in a type).
- A name this module does not define becomes `?<name>`. Only the prelude
  vocabulary (`sumta`, `vorta`, `nili`, …) lives there; the serialization is
  display-free for every name the module itself introduces.
- Members are sorted by their canonical serialization, so the order in which
  they were written does not matter.

Because references become machine names, the SCC's name transitively depends on
everything it calls. That is the intended locality: a change to a leaf changes
the leaf and its transitive callers, and nothing else.

### What is excluded

- source position, declaration order, file split,
- comments,
- display names,
- the order of members within an SCC,
- the order of fields in an interface declaration (fields are sorted by name).

### What is included

- AST shape and literals,
- type annotations,
- tags,
- callee machine names,
- the namegen version.

## 4.7 Canonical serialization

The feature vector is serialized as length-prefixed binary, not as text. Each
field is written as `length` followed by `bytes`, so no value can contain a
delimiter that another value could mimic. Two serializations are equal iff their
feature vectors are equal.

## 4.8 Digest to name

1. `d = SHA-256(serialization)`.
2. Read the first 8 bytes as a big-endian integer, reduce modulo
   `85^6 × 17 = 6 411 541 765 625`.
3. Split into 6 syllables and one final consonant:
   - `s0 = n mod 85; n = n div 85`, then `s1 … s5` the same way.
   - `final = n mod 17`.
4. Map syllable index `0 … 84` to consonant `i div 5` and vowel `i mod 5`,
   using the alphabet order in `docs/01-words.md`.
5. Map final index `0 … 16` to the same consonant order.
6. Concatenate: `s0 s1 s2 s3 s4 s5 final`.

The result is a term-shaped word of 6 open syllables plus a final consonant:
about 42.5 bits. Generated names never use an internal consonant pair, so the
lexer treats them as ordinary term words.

### Why there is nothing to collide with

molfu has no reserved words; the syntax is operators. A generated name is
term-shaped — consonant-initial and consonant-final — so it is a well-formed
identifier like any other. It cannot collide with syntax because syntax is not
made of words, and it cannot collide with a field because it is term-shaped.
The lexical rules, not a reserved-word list, guarantee this.

## 4.9 Dedupe and collisions

Two SCCs with the same serialization are the same definition. They are
**merged**: one machine name, one ABI entry, and the manifest lists all their
display names (sorted, so declaration order does not reach the manifest).
Because the name is a function of the serialization alone, merging is not a
bookkeeping convenience: two identical SCCs would receive the same name anyway. This is safe because molfu has no mutable state; two objects with
identical definitions are observationally identical.

> Two codata objects with identical definitions are observationally identical,
> because molfu has no mutable state. Merging them is therefore sound for the
> language's whole life, not just v0. No tag is needed to tell codata apart.

A *truncation* collision — two different SCCs mapping to the same 42.5-bit name
— is an error. namegen reports both definitions, their display names, and their
digests. The user resolves it by adding a tag (§4.10) or by raising the name
length for the module.

## 4.10 Tags

A tag pins a name by mixing a string into the feature vector. It is the escape
hatch for truncation collisions and for deliberate stability.

```
sortax ban "sort" = …
```

The string `"sort"` is part of the definition's feature vector. A tagged
definition is exempt from the irrelevance property: changing its tag changes its
name. Tags are the only way to influence a name, and they are visible in the
source.

## 4.11 Stability properties

| Property | Statement |
|---|---|
| **Determinism** | Same source → same names, always. |
| **Irrelevance** | Comments, display names, positions, declaration order, and file split never change a name. |
| **Locality** | Changing a definition changes its SCC and its transitive callers only. |
| **Injectivity** | Distinct SCCs get distinct names; truncation collisions are errors. |
| **Shape safety** | Generated names are always term-shaped. Since nothing is reserved, they cannot collide with syntax, and since they are term-shaped they cannot collide with a field. |

## 4.12 The manifest

namegen emits `molfu.names.json`:

```json
{
  "namegen": 1,
  "names": {
    "banotikuvamet": {
      "kind": "function",
      "type": "⊥",
      "display": ["sortax"],
      "source": ["src/sort.molfu:12:1"],
      "digest": "9f3c…"
    }
  }
}
```

The manifest is the bridge between the two layers. Tooling shows the display name
with the machine name; the compiler links by machine name; the manifest records
both. It is regenerated on every build and never edited by hand.

## 4.13 Versioning

`namegen = 1` is part of the feature vector. Changing the algorithm — the
feature set, the serialization, the length, the syllable mapping — bumps the
version. A bump changes every name in every module. That is a deliberate,
recorded break, not an accident. The name ABI is versioned like any other
interface.

## 4.14 Implementation (M2)

`Molfu/Sha256.lean` is a hand-written FIPS 180-4 implementation and
`Molfu/Names.lean` is the namegen pipeline; both are dependency-free like the
rest of the implementation. The pipeline in `Names.run` is:

1. `collect` — one `Decl` per named item, in source order. Program items are not
   named. Duplicate display names are an error.
2. Reference edges — `refsExpr` / `refsTy`, with parameters pushed onto the
   binder stack.
3. `closure` (Warshall) and `sccIds` — the condensation, by reachability.
4. `nameAll` — dependency-first naming; `serialOf` tries every member
   permutation up to `permuteLimit = 6` and keeps the least serialization, so
   the order of members never reaches the hash.
5. SHA-256, truncation, syllable mapping, and the manifest.

Two command line views make the properties observable:

```
molfu names examples/nats.molfu      # print molfu.names.json
molfu diff before.molfu after.molfu  # which names moved, and which did not
```

`molfu diff` prints `  d  name` for a stable name, `* d  old -> new` for a
moved one, `-` / `+` for a name that disappeared or appeared, and exits non-zero
when anything moved.

The stability properties of §4.11 are checked by `tests/NamesTest.lean`, run by
`lake test`. Each is a property, not a transcript: determinism, irrelevance
(comments, layout, declaration order, display names, bound variable names,
clause order, interface field order), locality, injectivity, shape safety, and
dedupe. One check is a pinned golden name — `kad = 0 .` must be
`kukoliragojat`, and its digest is fixed too. That check exists to make an
accidental change to the algorithm fail loudly: if it fires, bump `namegen`
(§4.13) rather than editing the golden value.

Still open on this side of the boundary: the manifest's `source` field is empty
(positions are dropped during normalization, so §4.4 makes it a tool concern),
and name generation currently treats the prelude vocabulary as fixed, external
text rather than resolving it against a real prelude module (M5).
