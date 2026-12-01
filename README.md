# molfu

molfu is a programming language built on the Verse calculus: a small core with
logical variables, equations, and choice, plus first-class codata. It has **no
reserved words**: the syntax is carried entirely by operators, and every
alphabetic word is an identifier. Identifiers borrow Lojban's *idea* — the shape
of a word is determined by its spelling — but not Lojban's rules. The rules
here are our own, chosen for convenience. A word's spelling decides one thing
only: whether it is a **field** (observed) or a **term** (bound).

Status: **specification draft (v0)**. There is no implementation yet. The
documents in `docs/` are the normative spec and everything is subject to change.

## Three pillars

1. **Verse core.** `one` / `=` / choice / `fail`, with lazy let, lambda,
   application, constructors, patterns, and fix. Semantics follow *The Verse
   Calculus* (ICFP 2023), with deviations recorded in `docs/02-core.md`.
2. **First-class codata.** Objects defined by copatterns are ordinary values:
   they can be stored in tuples, passed and returned, and stored in codata
   fields. A codata literal is an expression: `{ kansa(#) = 0 ; resta(#) = # }`.
   Data is what you can unify; codata is what you can only observe.
3. **Mechanical identifiers.** Every user binding gets an identifier computed
   from its content — its AST, its call graph, and its type — and spelled as a
   term-shaped word. Display names are metadata and never affect the computed
   name.

## Reading order

| Document | Contents |
|---|---|
| `docs/00-overview.md` | goals, non-goals, relationship to Lojban and Verse |
| `docs/01-words.md` | alphabet, word shapes, lexing, bit budget |
| `docs/02-core.md` | the Verse core and its molfu syntax |
| `docs/03-codata.md` | data vs codata, copatterns, observation |
| `docs/04-names.md` | the name ABI (namegen v1) |
| `docs/05-grammar.md` | EBNF |
| `docs/99-open-questions.md` | design questions and their resolutions |

## Repository layout

```
docs/    normative specification
```

There is no code yet. `docs/04-names.md` describes the first component to be
built (namegen), because it is the design's riskiest part and it does not need
a type checker.

## Naming

`molfu` is a coined word (consonant-initial, vowel-final, one internal
consonant pair). It is a valid word in the language it names, though it is
field-shaped and therefore never used as a binding in source. Its assigned
place structure is:

> **molfu**: x1 is a well-formed molfu program; x2 is the value it yields.

The name does not encode anything; the language's identifiers are computed, not
chosen.
