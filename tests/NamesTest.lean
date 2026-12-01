/-
M2 checks: the stability properties of `docs/04-names.md` §4.11.

Each check is a property, not a snapshot, except for the one golden name that
pins `namegen = 1`: if the algorithm changes, that check fails on purpose and
the version must be bumped (`docs/04-names.md` §4.13).
-/

import Molfu

namespace Molfu.Tests

open Molfu

/-- Draft word to name, sorted by word. -/
def nameMap (src : String) : Except String (List (String × String)) :=
  match Names.runSource src with
  | .error e => .error e
  | .ok r =>
      let pairs := r.byWord
      let rec ins (p : String × String) : List (String × String) → List (String × String)
        | [] => [p]
        | q :: qs =>
            if Names.strLt p.1 q.1 then p :: q :: qs else q :: ins p qs
      let rec sort : List (String × String) → List (String × String)
        | [] => []
        | p :: ps => ins p (sort ps)
      .ok (sort pairs)

/-- The generated names of a module, ignoring the draft's words. -/
def nameSet (src : String) : Except String (List String) :=
  match nameMap src with
  | .error e => .error e
  | .ok pairs => .ok (Names.sortStrs (pairs.map (·.2)))

/-- Renaming every word consistently must not move any machine name. -/
def sameNames (a b : String) : Bool :=
  match nameSet a, nameSet b with
  | .ok x, .ok y => x == y
  | _, _ => false

def nameOf (src word : String) : Option String :=
  match nameMap src with
  | .error _ => none
  | .ok pairs => (pairs.find? (fun p => p.1 == word)).map (·.2)

/-- The default name is root + affix + `digestLen` syllables + a term ending. -/
def nameLenOk (src : String) : Bool :=
  match nameMap src with
  | .error _ => false
  | .ok [] => false
  | .ok pairs => pairs.all fun (_, n) => n.length == 2 + 2 + 2 * Names.digestLen + 1

/-- A name is `root + affix + digest` and a term ending: an odd length of at
least three syllables plus a consonant, grown by one syllable per collision. -/
def namesHaveLen (src : String) : Bool :=
  match nameMap src with
  | .error _ => false
  | .ok pairs =>
      pairs.all fun (_, n) => n.length >= 7 && (n.length - 3) % 2 == 0

/-- A module of `n` distinct definitions whose structure is the same, so their
names all start from the same root and affix and must grow on collision. -/
def manyDefs (n : Nat) (reverse : Bool) : String :=
  let cons := "pbtkgfvs".toList
  let vows := "aeiou".toList
  let words := (cons.flatMap fun c => vows.map fun v => s!"{c}{v}")
      ++ (cons.flatMap fun c => vows.map fun v => s!"{c}{v}n")
  let idx := if reverse then (List.range n).reverse else List.range n
  String.intercalate "" (idx.map fun i =>
    s!"{words.getD i "pa"} = {i} .\n")

def namesOf (src : String) : List String :=
  match nameSet src with
  | .ok ns => ns
  | .error _ => []

def growsOnCollision (n : Nat) : Bool :=
  let ns := namesOf (manyDefs n false)
  ns.length == n && ns.eraseDups.length == n && ns.any (fun s => s.length > 7)

def growthIsOrderIndependent (n : Nat) : Bool :=
  namesOf (manyDefs n false) == namesOf (manyDefs n true)

/-- The first syllable of a definition's name. -/
def prefixIs (src display head : String) : Bool :=
  match nameOf src display with
  | some n => n.startsWith head && n.length > head.length
  | none => false

/-- Every generated name is a term-shaped word (§4.11 shape safety). -/
def allNamesAreWords (src : String) : Bool :=
  match nameMap src with
  | .error _ => false
  | .ok pairs =>
      pairs.all fun (_, n) =>
        match shapeOf n with
        | .ok .term => true
        | _ => false

/-- Two distinct components never share a name (§4.11 injectivity). -/
def namesAreDistinct (src : String) : Bool :=
  match nameMap src with
  | .error _ => false
  | .ok pairs =>
      let ns := pairs.map (·.2)
      ns.eraseDups.length == ns.length

def sameName (a b : String) (da db : String) : Bool :=
  match nameOf a da, nameOf b db with
  | some x, some y => x == y
  | _, _ => false

def differs (a b : String) (da db : String) : Bool :=
  match nameOf a da, nameOf b db with
  | some x, some y => x != y
  | _, _ => false

/-- A one-field interface: a field's name is derived from its type, so every
observed field has to be declared somewhere (`docs/04-names.md` §4.10). -/
def ifaceSrc : String := "surema { kansa: nili } . "

def streamSrc : String :=
  "surema { kansa: nili, resta: surema } .
   sorpan { panva: nili -> surema } .
   nat : surema = { # kansa = 0 ; # resta = # } .
   natsun = { # panva = \\ban -> { # kansa = ban ; # resta = natsun panva (ban sumta 1) } } .
   !{ (natsun panva 0) kansa }"

def streamRenamed : String :=
  "suraxa { kansa: nili, resta: suraxa } .
   sonrak { panva: nili -> suraxa } .
   kado : suraxa = { # kansa = 0 ; # resta = # } .
   sonrat = { # panva = \\ban -> { # kansa = ban ; # resta = sonrat panva (ban sumta 1) } } .
   !{ (sonrat panva 0) kansa }"

def leafBefore : String := ifaceSrc ++ "kad = 0 . be = 1 . ba = kad kansa ."
def leafAfter : String := ifaceSrc ++ "kad = 9 . be = 1 . ba = kad kansa ."
def siblingAfter : String :=
  ifaceSrc ++ "kad = 0 . be = 1 . ba = kad kansa . ze = 7 ."

/-- The number of components a module condenses to. -/
def groupCount (src : String) : Nat :=
  match Names.runSource src with
  | .ok r => r.groups.length
  | .error _ => 0

def namesTests : List (String × Bool) :=
  [ -- determinism
    ("names: determinism", sameNames streamSrc streamSrc),
    -- irrelevance: comments, layout, declaration order
    ("names: comments and layout",
      sameNames streamSrc
        ("-- a comment\n\n" ++ streamSrc.replace " . " " .\n\n")),
    ("names: declaration order",
      sameNames "kad = 0 . be = 1 ." "be = 1 . kad = 0 ."),
    ("names: display names",
      sameNames streamSrc streamRenamed),
    -- locality: a leaf changes only itself and its callers
    ("names: locality leaf", differs leafBefore leafAfter "kad" "kad"),
    ("names: locality caller", differs leafBefore leafAfter "ba" "ba"),
    ("names: locality sibling",
      sameName leafBefore siblingAfter "be" "be"),
    ("names: locality unaffected caller",
      sameName leafBefore siblingAfter "ba" "ba"),
    -- dedupe: identical definitions share one name
    ("names: dedupe", sameName "kad = 0 . be = 0 ." "kad = 0 . be = 0 ." "kad" "be"),
    ("names: dedupe merges entries",
      groupCount "kad = 0 . be = 0 ." == 1 && groupCount "kad = 0 . be = 1 ." == 2),
    ("names: distinct groups", groupCount "kad = 0 . be = 1 ." == 2),
    -- tags pin a name
    ("names: tag changes the name", differs "kad \"a\" = 0 ." "kad \"b\" = 0 ." "kad" "kad"),
    ("names: tag is inside the name",
      differs "kad \"a\" = 0 ." "kad = 0 ." "kad" "kad"),
    -- content
    ("names: literals", differs "kad = 0 ." "kad = 1 ." "kad" "kad"),
    ("names: types", differs "kad : nili = 0 ." "kad : banu = 0 ." "kad" "kad"),
    ("names: kinds",
      differs "kad = 0 ." (ifaceSrc ++ "kad = { # kansa = 0 } .") "kad" "kad"),
    -- what is erased
    ("names: renaming a parameter moves nothing", sameNames "kad ba = ba ." "kad be = be ."),
    ("names: clause order",
      sameNames (ifaceSrc ++ "kad = { # kansa = 0 ; # kansa = 1 } .")
                (ifaceSrc ++ "kad = { # kansa = 1 ; # kansa = 0 } .")),
    ("names: interface field order",
      sameNames "surema { kansa: nili, resta: surema } ."
                "surema { resta: surema, kansa: nili } ."),
    ("names: renaming a bound variable moves nothing",
      sameNames "kad = \\ba -> ba ." "kad = \\be -> be ."),
    -- recursion
    ("names: mutual recursion is one group",
      sameName "ba = bu . bu = ba ." "ba = bu . bu = ba ." "ba" "bu"),
    ("names: mutual order",
      sameNames "ba = bu . bu = ba ." "bu = ba . ba = bu ."),
    -- shape safety and injectivity
    ("names: all names are words", allNamesAreWords streamSrc),
    ("names: names are distinct", namesAreDistinct streamSrc),
    -- the morphology: root says kind and recursion, affix says arity/branching
    ("names: length is root + affix + digest + ending", nameLenOk "kad = 0 ."),
    ("names: length is three syllables plus a consonant",
      match nameOf "kad = 0 ." "kad" with
      | some n => n.length == 7
      | none => false),
    ("names: lengths are odd and at least 7", namesHaveLen streamSrc),
    ("names: a collision grows the digest", growsOnCollision 80),
    ("names: growth does not depend on declaration order",
      growthIsOrderIndependent 80),
    ("names: root data", prefixIs "kad = 0 ." "kad" "da"),
    ("names: root function", prefixIs "kad = \\ba -> ba ." "kad" "fa"),
    ("names: root codata",
      prefixIs (ifaceSrc ++ "kad = { # kansa = 0 } .") "kad" "ka"),
    ("names: root interface", prefixIs "surema { kansa: nili } ." "surema" "na"),
    ("names: root interface recursive",
      prefixIs "surema { kansa: nili, resta: surema } ." "surema" "ne"),
    ("names: root function recursive",
      prefixIs "kad = kad ." "kad" "fe"),
    ("names: affix arity 1", prefixIs "kad ba = ba ." "kad" "fata"),
    ("names: affix arity 2", prefixIs "kad ba be = ba ." "kad" "faka"),
    ("names: affix arity 4+", prefixIs "kad ba be bu bi = ba ." "kad" "fama"),
    ("names: affix branching 1", prefixIs "kad = 0 | 1 ." "kad" "fape"),
    ("names: affix branching 3+", prefixIs "kad = 0 | 1 | 2 | 3 ." "kad" "fapo"),
    -- the declension: one stem, two endings. A term ends in a consonant, a
    -- field ends in a consonant pair and a vowel, so the shape is the ending
    -- and not a prefix (`docs/01-words.md`, `docs/04-names.md` §4.8).
    ("names: a term and a field differ only in the ending",
      let n := 1234567
      let t := Names.tailOf n 1
      let f := Names.fieldWord n 1
      t.length == 3 && f.length == 5 && t.take 2 == f.take 2
        && (match t.toList with | [_, _, c] => isConsonant c | _ => false)
        && (match f.toList with
            | [_, _, c1, c2, v] => isConsonant c1 && isConsonant c2 && isVowel v
            | _ => false)
        && (match shapeOf t with | .ok sh => sh == .term | .error _ => false)
        && (match shapeOf f with | .ok sh => sh == .field | .error _ => false)),
    -- the golden name: `namegen = 2` is pinned on purpose
    ("names: golden",
      match nameOf "kad = 0 ." "kad" with
      | some n => n == "dapagop"
      | none => false),
    ("names: digest is stable",
      match Names.runSource "kad = 0 ." with
      | .ok r => (r.groups.headD Names.Group.empty).digest ==
          "200a20d406122bf2f1136ef4d607193b4b1f1965ee67bfe709a0fac3ad9613da"
      | .error _ => false) ]

end Molfu.Tests
