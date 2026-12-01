# 01 — Words

## Alphabet

| | |
|---|---|
| Vowels | `a` `e` `i` `o` `u` |
| Consonants | `p` `b` `t` `d` `k` `g` `f` `v` `s` `z` `c` `j` `x` `m` `n` `l` `r` |

- 5 vowels, 17 consonants. 85 syllables of the form consonant + vowel.
- `c` is /ʃ/, `j` is /ʒ/, `x` is /x/. The rest are read as in English.
- No `h`, no `y`, no apostrophe. Nothing else is a letter.
- Case is not distinguished. `Ban` and `ban` are the same word.

## Word classes

Every word falls into exactly one of three classes. The class is determined by
the first and last letter and by the word's shape; the lexer never needs a
symbol table.

| Class | Shape | Role |
|---|---|---|
| **particle** | starts with a vowel, or is exactly `CV` | syntax |
| **predicate** | starts with a consonant, ends with a vowel, at least two syllables | built-in vocabulary |
| **name** | starts with a consonant, ends with a consonant, at least one syllable | user bindings |

Two shape rules apply to predicates and names:

- A word starts with a consonant followed by a vowel. **No initial consonant
  clusters.**
- A word may contain **at most one internal consonant pair**, and that pair is
  followed by a vowel. A final consonant may follow it.

Examples:

| Word | Parse | Class |
|---|---|---|
| `a` | vowel | particle |
| `pa` | CV | particle |
| `no` | CV | particle |
| `molfu` | mo + lf + u | predicate |
| `banu` | ba + nu | predicate |
| `sumji` | su + mj + i | predicate |
| `ban` | ba + n | name |
| `kot` | ko + t | name |
| `banrot` | ba + nr + o + t | name |
| `sortax` | so + rt + a + x | name |

`bridi` is **not** a valid word: it starts with `br`, an initial cluster.
`klesi` is invalid for the same reason. Lojban's vocabulary is not reusable
directly; molfu's words are coined to fit these rules.

## Lexing

A word is a maximal run of letters. Runs that start with a vowel are particles.
Runs that start with a consonant are read as follows:

```
read a consonant, then a vowel      -> first syllable
loop:
  if next two letters are C V       -> consume both, another syllable
  if next two letters are C C       -> consume the pair (at most once),
                                       then require a vowel and consume it
  if next letter is C and then end  -> consume it as the final consonant, stop
  otherwise                         -> stop
```

The word is a **name** if it ended on a consonant, a **predicate** if it ended
on a vowel. A run that breaks the shape rules is a lexical error.

Whitespace is the only word separator. Juxtaposing two words without a space
produces a longer word or an error, never two words. This is the one place
molfu is stricter than Lojban: Lojban prose allows a pause to separate words,
molfu requires whitespace.

### Why the whitespace rule matters

`la` is a particle and also a prefix of longer words. `la` + `ban` written
without a space is `laban`, a single predicate word. So `la ban` (with a space)
is a definition head and a name; `laban` is not. The lexer needs no lookahead
beyond two characters and no reserved-word list.

## Bit budget

Generated names are **plain open syllables plus a final consonant**, with no
internal pair. A name of length `n` therefore has

```
85^n  ×  17  states
```

For `n = 6`: `85^6 × 17 ≈ 6.4 × 10^12`, or about **42.5 bits**. With 10^5
definitions the birthday-bound collision probability is about 0.08%. That is
comfortable for a first version; the length is a spec constant, not a function
of program size.

The final consonant is always a single consonant, so "no consonant pair" is
satisfied by construction. An internal pair would cost states and make the
lexer branch, so generated names never use one.

## Deviations from Lojban

| Lojban | molfu | Why |
|---|---|---|
| 17 consonants + `'` | 17 consonants, no `'` | simpler lexer |
| `y` buffer vowel | none | not needed |
| 48 permissible initial pairs | no initial clusters | simpler lexer |
| one internal pair allowed | one internal pair allowed | keeps `molfu` valid |
| cmene must avoid `la`/`lai`/`doi` | no restriction | whitespace separates |
| pause may separate words | whitespace required | deterministic |
| 5 vowels + stress rules | 5 vowels, no stress | not needed |
| ~1350 gismu with fixed places | coined vocabulary | places change upstream |

The last row is the important one. Lojban's own documentation says gismu place
structures are not stable. Borrowing them would make the language's types
depend on a vocabulary that changes. molfu coins its own words and fixes their
places in this spec.
