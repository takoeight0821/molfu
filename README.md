# molfu

molfu is a programming language built on the Verse calculus: a small core with
logical variables, equations, and choice, plus first-class codata. It has **no
reserved words**: the syntax is carried entirely by operators, and every
alphabetic word is an identifier. Identifiers borrow Lojban's *idea* — the shape
of a word is determined by its spelling — but not Lojban's rules. The rules
here are our own, chosen for convenience. A word's spelling decides one thing
only: whether it is a **field** (observed) or a **term** (bound).

Status: **specification draft (v0)**, with M1 implemented in Lean 4. `docs/` is
the normative spec and is subject to change. The implementation covers words,
lexing, parsing, and printing; elaboration and evaluation are next.

## Three pillars

1. **Verse core.** `one` / `=` / choice / `fail`, with lazy let, lambda,
   constructors, patterns, and fix. Semantics follow *The Verse Calculus*
   (ICFP 2023), with deviations recorded in `docs/02-core.md`. General
   application is replaced by codata observation, so a function is a field whose
   value is a lambda: `natsun panva 0` observes `panva` at `natsun` and applies
   it to `0`.
2. **First-class codata.** Objects defined by copatterns are ordinary values:
   they can be stored in tuples, passed and returned, and stored in codata
   fields. A codata literal is an expression: `{ # kansa = 0 ; # resta = # }`.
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
docs/       normative specification
Molfu/      the Lean library
Main.lean   the `molfu` command line front end
tests/      the checks run by `lake test`
examples/   sample programs
```

The first milestone, **M1**, is words, lexing, parsing, and printing. It is
built. `docs/04-names.md` describes **M2** (namegen), the design's riskiest
part, which needs no type checker.

## Building

Lean 4, pinned by `lean-toolchain`, with no library dependencies.

```
lake build      # library and the `molfu` executable
lake test       # word shapes, lexing, parsing, parse/print round trips

lake exe molfu tokens examples/stream.molfu
lake exe molfu ast examples/stream.molfu
lake exe molfu pretty examples/stream.molfu
lake exe molfu pretty examples/nats.molfu
```

| Module | Role |
|---|---|
| `Molfu/Word.lean` | `field` vs `term`, shape validation |
| `Molfu/Token.lean` | operators and tokens |
| `Molfu/Lexer.lean` | maximal-munch lexer |
| `Molfu/Syntax.lean` | `Expr`, `Ty`, `Item`, `Module` |
| `Molfu/Parser.lean` | hand-written recursive descent |
| `Molfu/Pretty.lean` | printer, used by the round-trip checks |
| `tests/TestRunner.lean` | the checks |

## Naming

`molfu` is a coined word (consonant-initial, vowel-final, one internal
consonant pair). It is a valid word in the language it names, though it is
field-shaped and therefore never used as a binding in source. Its assigned
place structure is:

> **molfu**: x1 is a well-formed molfu program; x2 is the value it yields.

The name does not encode anything; the language's identifiers are computed, not
chosen.
