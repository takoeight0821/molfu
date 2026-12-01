/-
M2 checks: the stability properties of `docs/04-names.md` §4.11.

Each check is a property, not a snapshot, except for the one golden name that
pins `namegen = 1`: if the algorithm changes, that check fails on purpose and
the version must be bumped (`docs/04-names.md` §4.13).
-/

import Molfu

namespace Molfu.Tests

open Molfu

/-- Display to machine name, sorted by display name. -/
def nameMap (src : String) : Except String (List (String × String)) :=
  match Names.runSource src with
  | .error e => .error e
  | .ok r =>
      let pairs := r.byDisplay
      let rec ins (p : String × String) : List (String × String) → List (String × String)
        | [] => [p]
        | q :: qs =>
            if Names.strLt p.1 q.1 then p :: q :: qs else q :: ins p qs
      let rec sort : List (String × String) → List (String × String)
        | [] => []
        | p :: ps => ins p (sort ps)
      .ok (sort pairs)

/-- The generated names of a module, ignoring display names. -/
def nameSet (src : String) : Except String (List String) :=
  match nameMap src with
  | .error e => .error e
  | .ok pairs => .ok (Names.sortStrs (pairs.map (·.2)))

/-- Renaming every display name consistently must not move any machine name. -/
def sameNames (a b : String) : Bool :=
  match nameSet a, nameSet b with
  | .ok x, .ok y => x == y
  | _, _ => false

def nameOf (src display : String) : Option String :=
  match nameMap src with
  | .error _ => none
  | .ok pairs => (pairs.find? (fun p => p.1 == display)).map (·.2)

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

def streamSrc : String :=
  "surema { kansa: nili, resta: surema } .
   nat : surema = { # kansa = 0 ; # resta = # } .
   natsun = { # panva = \\ban -> { # kansa = ban ; # resta = natsun panva (ban sumta 1) } } .
   !{ (natsun panva 0) kansa }"

def streamRenamed : String :=
  "suraxa { kansa: nili, resta: suraxa } .
   kado : suraxa = { # kansa = 0 ; # resta = # } .
   sonrat = { # panva = \\ban -> { # kansa = ban ; # resta = sonrat panva (ban sumta 1) } } .
   !{ (sonrat panva 0) kansa }"

def leafBefore : String := "kad = 0 . be = 1 . ba = kad kansa ."
def leafAfter : String := "kad = 9 . be = 1 . ba = kad kansa ."
def siblingAfter : String := "kad = 0 . be = 1 . ba = kad kansa . ze = 7 ."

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
    ("names: kinds", differs "kad = 0 ." "kad = { # kansa = 0 } ." "kad" "kad"),
    -- what is erased
    ("names: parameter names", sameNames "kad ba = ba ." "kad be = be ."),
    ("names: clause order",
      sameNames "kad = { # kansa = 0 ; # resta = # } ."
                "kad = { # resta = # ; # kansa = 0 } ."),
    ("names: interface field order",
      sameNames "surema { kansa: nili, resta: surema } ."
                "surema { resta: surema, kansa: nili } ."),
    ("names: bound variable names",
      sameNames "kad = \\ba -> ba ." "kad = \\be -> be ."),
    -- recursion
    ("names: mutual recursion is one group",
      sameName "ba = bu . bu = ba ." "ba = bu . bu = ba ." "ba" "bu"),
    ("names: mutual order",
      sameNames "ba = bu . bu = ba ." "bu = ba . ba = bu ."),
    -- shape safety and injectivity
    ("names: all names are words", allNamesAreWords streamSrc),
    ("names: names are distinct", namesAreDistinct streamSrc),
    ("names: name length",
      match nameOf "kad = 0 ." "kad" with
      | some n => n.length == 13
      | none => false),
    -- the golden name: `namegen = 1` is pinned on purpose
    ("names: golden",
      match nameOf "kad = 0 ." "kad" with
      | some n => n == "kukoliragojat"
      | none => false),
    ("names: digest is stable",
      match Names.runSource "kad = 0 ." with
      | .ok r => (r.groups.headD Names.Group.empty).digest ==
          "c3a0fcf389ac9eed7bc4337efaca2b12363675791d12eead2aea3fc97ddf5db5"
      | .error _ => false) ]

end Molfu.Tests
