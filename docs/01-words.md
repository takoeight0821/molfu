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

## No reserved words

molfu has **no reserved words**. The syntax is made entirely of **operators**
(symbols such as `=`, `;`, `,`, `(` `)`, `{` `}`, `:`, `->`, `\`, `?`, `!`,
`*`, `~`). An alphabetic word is never a keyword: every word in a program is an
identifier. The parser therefore never asks "is this word reserved?"; it only
separates words from operators.

This is the strongest form of the design goal "a grammar with no symbol table".
Lojban's cmavo — short words that carry syntax — are replaced by operators, so
the words in a molfu program are all identifiers.

## Word shapes

Every word is an identifier. Two shapes are recognised, and the shape is
determined by the first and last letter and by the word's internal structure.

| Shape | Form | Convention |
|---|---|---|
| **predicate** | starts with a consonant, ends with a vowel, at least two syllables | built-in vocabulary, fields, types |
| **name** | starts with a consonant, ends with a consonant, at least one syllable | user bindings, generated identifiers |

The shape is a *convention for readability and naming*, not a grammar category:
the parser treats every word as an identifier, and a definition may use either
shape. The distinction survives because it is useful: a reader can tell at a
glance whether a word is vocabulary or a user binding, and generated names are
always name-shaped.

Two structural rules apply to every word:

- A word starts with a consonant followed by a vowel. **No initial consonant
  clusters.**
- A word may contain **at most one internal consonant pair**, and that pair is
  followed by a vowel. A final consonant may follow it.

Vowel-initial words are not valid: every word starts with a consonant. This
drops Lojban's cmavo shape entirely, since cmavo exist to carry syntax and
molfu carries syntax with operators.

Examples:

| Word | Parse | Shape |
|---|---|---|
| `molfu` | mo + lf + u | predicate |
| `banu` | ba + nu | predicate |
| `sumji` | su + mj + i | predicate |
| `sorta` | so + rta | predicate |
| `ban` | ba + n | name |
| `kot` | ko + t | name |
| `banrot` | ba + nr + o + t | name |
| `sortax` | so + rta + x | name |

`bridi` is **not** a valid word: it starts with `br`, an initial cluster.
`klesi` is invalid for the same reason. Lojban's vocabulary is not reusable
directly; molfu's words are coined to fit these rules.

## Lexing

A word is a maximal run of letters. A maximal run of non-letters is an
operator, a comment, or a string. The lexer reads a word as follows:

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

Whitespace separates words from operators and words from each other. Juxtaposing
two words without a space produces a longer word or an error, never two words.
This is the one place molfu is stricter than Lojban: Lojban prose allows a pause
to separate words, molfu requires whitespace.

### Why the whitespace rule matters

Because there are no reserved words, the lexer never has to protect a keyword
from a longer word. The rule exists only to keep word boundaries unambiguous:
`ban` and `kot` are two words, `bankot` is one word. No reserved-word list is
needed at any point.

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
| cmene must avoid `la`/`lai`/`doi` | no restriction | no reserved words |
| pause may separate words | whitespace required | deterministic |
| 5 vowels + stress rules | 5 vowels, no stress | not needed |
| cmavo carry syntax | operators carry syntax | no reserved words |
| ~1350 gismu with fixed places | coined vocabulary | places change upstream |

The last row is the important one. Lojban's own documentation says gismu place
structures are not stable. Borrowing them would make the language's types
depend on a vocabulary that changes. molfu coins its own words and fixes their
places in this spec.
