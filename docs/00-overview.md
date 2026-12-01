# 00 — Overview

## What molfu is

molfu is a functional logic language. An expression does not evaluate to one
value; it evaluates to zero, one, or many values, or it gets stuck. Evaluation
is deterministic: choices are laid out in the syntax and explored in a fixed
order, so the same program always produces the same sequence of results.

The core is the Verse calculus. On top of it, molfu adds one thing the Verse
calculus does not have: **codata as a first-class value**.

Code in this document is written as a **draft** (`docs/04-names.md` §4.1): its
words are not names, and `molfu resolve` prints the program they denote. Drafts
are readable and programs are not, because every identifier in a program is
derived.

## Goals

- **G1. A small core.** Four ideas carry the semantics: `one`, `=`, choice, and
  `fail`. Everything else — `if`, pattern matching, `let`, recursion — is
  desugared into them. No special forms beyond the core.
- **G2. Codata that behaves like data.** A codata value can be put in a tuple,
  passed to a function, returned from a function, and stored in a codata field.
  It is not a "syntax-only" object or a callback in disguise. A codata literal
  `{ # kansa = 0 ; # resta = # }` is an expression, so it composes with the
  rest of the core.
- **G3. Identifiers computed, not chosen.** A name is derived from its content,
  so unrelated edits do not rename anything, and no text can state a name. The
  readable text a human edits is a draft; a program is canonical source
  (`docs/04-names.md` §4.1).
- **G4. No reserved words.** The syntax is carried entirely by operators. Every
  alphabetic word is an identifier, so the lexer never asks "is this a
  keyword?" and no identifier needs quoting or escaping. The only thing a word's
  spelling decides is whether it is a field or a term, which is a kind, not a
  keyword.

## Non-goals

- **N1. Lojban compatibility.** molfu is not Lojban. It borrows the *idea* that
  spelling determines word shape. It does not
  follow Lojban's phonology, grammar, or vocabulary.
- **N2. Verse syntax compatibility.** molfu does not copy Verse's syntax. It
  copies the calculus.
- **N3. Effects.** molfu has no mutable state, and no I/O or exceptions. The
  Verse calculus leaves effects open; molfu stays pure. Purity is what keeps
  codata merging sound (`docs/04-names.md` §4.9).
- **N4. A type checker in v0.** Types are optional annotations. They are part
  of the name hash, but v0 does not check them. Codata types are nominal
  (`docs/99-open-questions.md` Q3).

## Why this combination

The Verse calculus already gives logical variables, equations, and choice in a
deterministic core. Its weakness is that its only data structure is the tuple;
everything else must be encoded. Codata — objects defined by how they are
observed — is the natural dual, and it is the structure that programs actually
want (streams, objects, resource handles).

Codata is also the known hard spot. Earlier attempts in this workspace
(`anma`, `ziku`) flatten copatterns into lambdas and leave "covalues inside
data structures" open. molfu makes the split explicit and makes it a typing
rule:

> **A codata value may not appear on either side of `=`.** Data is unifiable;
> codata is not. Unifying a codata value is a type error, not a runtime failure.

This is not a new principle. It is the Verse calculus's own `u-fail` rule —
"a lambda is stuck, not failed" — generalized from lambdas to all codata. See
`docs/03-codata.md`.

## Relationship to Lojban

molfu takes two things from Lojban:

1. **Word shape from spelling.** Two shapes — **field** (vowel-final with one
   internal consonant pair) and **term** (everything else valid) — are disjoint
   by construction. The shape is a kind: a field is observed, a term is bound.
2. **Open syllables.** Generated names are consonant/vowel sequences. They are
   pronounceable and sortable.

molfu drops the rest: the apostrophe, the buffer vowel `y`, the 48 permissible
initial consonant pairs, the `la`/`lai`/`doi` prohibition on names, the
mandatory pause, Lojban's cmavo (particle words), and Lojban's actual grammar.
Instead of cmavo, the syntax is carried by operators. See `docs/01-words.md`.

## Relationship to the Verse calculus

The core rules are taken from the paper. The deviations are:

| Area | Verse calculus | molfu |
|---|---|---|
| Syntax | `∃x.`, `λx.`, `⟨v⟩`, `;` | operators and brackets |
| Choice | juxtaposition | the operator `|` |
| Elimination | application `f⟨x⟩` | observation only: a bridi with one field-shaped word |
| Codata | absent | first-class, `docs/03-codata.md` |
| Evaluation order | not formalized | fair outermost, left to right |
| Types | absent | optional annotations, unchecked in v0 |

The confluence theorem in the paper excludes lambda unification and letrec.
molfu's codata literals elaborate to fixpoints, not letrec equations, and typed
programs reject codata unification, so codata stays inside the well-behaved
fragment. The observation primitive is a `split` consumer and inherits the
paper's argument. The remaining obligation is to prove the encoding faithful;
see `docs/03-codata.md` §3.7 and `docs/99-open-questions.md` Q4.
