# molfu

molfu is a programming language built on the Verse calculus: a small core with
logical variables, equations, and choice, plus first-class codata. It has **no
reserved words**: the syntax is carried entirely by operators, and every
alphabetic word is an identifier. Identifiers borrow Lojban's *idea* — the shape
of a word is determined by its spelling — but not Lojban's rules. The rules
here are our own, chosen for convenience. A word's spelling decides one thing
only: whether it is a **field** (observed) or a **term** (bound).

Status: **specification draft (v0)**, with M1 (words, lexer, parser, printer),
M2 (namegen, now with morphological encoding), M3 (elaboration to the core
calculus), and M3.5 (`check` / `resolve`, derived field names) implemented in
Lean 4.
`docs/` is the normative spec and is subject to change. Type checking and
evaluation are next.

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
3. **Mechanical identifiers.** No identifier is chosen. Every binding and every
   field gets a name computed from its content — its AST and call graph for a
   definition, its type for a field — and the program's text cannot state what
   anything is called. The spelling is a stem plus an ending:
   `root + affix + digest` for a definition, the digest alone for a field, and
   then a **declension** — one consonant makes a term, `C C V` makes a field. So
   the two shapes of `docs/01-words.md` are produced by the ending, not by a
   prefix: `dapagop` is a term, `cuvbo` is a field. The words an author types
   belong to a **draft**, and a draft is not a program: the words are not names,
   `molfu check` reports the name each one becomes, and `molfu resolve` prints
   the program. This repository keeps the two apart — `drafts/` is readable,
   `examples/` is what it denotes.

## Reading order

| Document | Contents |
|---|---|
| `docs/00-overview.md` | goals, non-goals, relationship to Lojban and Verse |
| `docs/01-words.md` | alphabet, word shapes, lexing, bit budget |
| `docs/02-core.md` | the Verse core and its molfu syntax |
| `docs/03-codata.md` | data vs codata, copatterns, observation |
| `docs/04-names.md` | the name ABI (namegen 3): derived names, morphology, fields |
| `docs/05-grammar.md` | EBNF |
| `docs/99-open-questions.md` | design questions and their resolutions |

Types are optional and unchecked in v0. A definition's annotation sits on its
head (`kad : surema = e`), and any term may carry an ascription
(`0 : nili`). The type grammar has a right-associative arrow, so a callable
field can be typed: `noslun { panva: nili -> surema }`. Elaboration erases
both, and both take part in the name hash (`docs/99-open-questions.md` Q12).

## Repository layout

```
docs/       normative specification
Molfu/      the Lean library
Main.lean   the `molfu` command line front end
tests/      the checks run by `lake test`
drafts/     the readable drafts (`stream`, `nats`, `types`), comments and all
examples/   the programs those drafts denote: canonical, so every word is a name
            (each carries an English-word reading of itself as a trailing comment)
```

Four milestones are built. **M1** is words, lexing, parsing, and printing.
**M2** is namegen: the mechanical identifier pipeline of `docs/04-names.md`,
including a hand-written SHA-256. M2 needs no type checker, so it could settle
the design's riskiest question before typing existed: renaming a word may not
move any machine name, and changing a definition may move only itself and its
callers. **M3** is elaboration: surface syntax is lowered to the core calculus
(`Molfu/Core.lean`), a codata literal becoming a fixpoint. M3 also runs the
checks that need no types — name resolution, `#` scoping, clause heads,
duplicate clauses — and deliberately stops there: v0 annotations are kept but
not checked (`docs/00-overview.md` N4, `docs/03-codata.md` §3.7). **M3.5** is
the name layer's other half: field labels are derived from their types, an
observed field has to be declared, and `molfu check` / `molfu resolve` are the
bridge from a draft to a program.

## Building

Lean 4, pinned by `lean-toolchain`, with no library dependencies.

```
lake build      # library and the `molfu` executable
lake test       # 178 checks: words, lexing, parsing, round trips,
                # namegen (morphology, fields), elaboration, check/resolve

lake exe molfu tokens drafts/stream.molfu
lake exe molfu ast drafts/stream.molfu
lake exe molfu pretty drafts/stream.molfu
lake exe molfu pretty drafts/nats.molfu
lake exe molfu core drafts/nats.molfu          # the elaborated core module
lake exe molfu pretty drafts/types.molfu       # annotations and arrow types
lake exe molfu names drafts/nats.molfu         # the name manifest
lake exe molfu check drafts/stream.molfu       # every word, and its name
lake exe molfu resolve drafts/stream.molfu     # the program that draft denotes
lake exe molfu check examples/stream.molfu     # canonical: exits 0
lake exe molfu diff a.molfu b.molfu            # which machine names moved
```

| Module | Role |
|---|---|
| `Molfu/Word.lean` | `field` vs `term`, shape validation |
| `Molfu/Token.lean` | operators and tokens |
| `Molfu/Lexer.lean` | maximal-munch lexer |
| `Molfu/Syntax.lean` | `Expr`, `Ty`, `Item`, `Module` |
| `Molfu/Parser.lean` | hand-written recursive descent |
| `Molfu/Pretty.lean` | printer, used by the round-trip checks |
| `Molfu/Names.lean` | namegen: normalization, SCCs, feature vectors, manifest |
| `Molfu/Sha256.lean` | hand-written SHA-256 |
| `Molfu/Core.lean` | the core calculus: the elaborated program |
| `Molfu/Elab.lean` | surface syntax → core, with the checks of §3.7 |
| `Molfu/Resolve.lean` | `check` and `resolve`: a draft → a program |
| `tests/TestRunner.lean` | the checks |
| `tests/NamesTest.lean` | the namegen stability properties |
| `tests/ElabTest.lean` | elaboration: shapes, checks, core round trips |
| `tests/ResolveTest.lean` | field labels, the field rules, `check`/`resolve` |

## Naming

`molfu` is a coined word (consonant-initial, vowel-final, one internal
consonant pair). It is a valid word in the language it names, though it is
field-shaped and therefore never used as a binding in source. Its assigned
place structure is:

> **molfu**: x1 is a well-formed molfu program; x2 is the value it yields.

The name does not encode anything; the language's identifiers are computed, not
chosen.
