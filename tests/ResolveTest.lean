/-
M3.5 checks: field names, `check`, and `resolve` (`docs/04-names.md` §4.10 and
§4.13).

The point of these checks is the workflow: write a draft, ask the checker what
its words become, and get a text that `check` calls canonical — a program.
-/

import Molfu

namespace Molfu.Tests

open Molfu

/-- A module with every word replaced by its name, as source. -/
def resolved (src : String) : Option String :=
  match Resolve.run src with
  | .ok o => some (Module.render o.module)
  | .error _ => none

/-- `check` on a module. -/
def canonicalOf (src : String) : Option Bool :=
  match Resolve.run src with
  | .ok o => some o.canonical
  | .error _ => none

/-- A source text is canonical when every word already is its name. -/
def isCanonical (src : String) : Bool :=
  canonicalOf src == some true

/-- Field word to label. -/
def labelsOf (src : String) : List (String × String) :=
  match Names.runSource src with
  | .ok r => r.byField
  | .error _ => []

def labelOf (src word : String) : Option String :=
  (labelsOf src).find? (fun p => p.1 == word) |>.map (·.2)

def sameLabel (a b : String) (ha hb : String) : Bool :=
  match labelOf a ha, labelOf b hb with
  | some x, some y => x == y
  | _, _ => false

def differsLabel (a b : String) (ha hb : String) : Bool :=
  match labelOf a ha, labelOf b hb with
  | some x, some y => x != y
  | _, _ => false

def fails (src : String) : Bool :=
  match Names.runSource src with
  | .error _ => true
  | .ok _ => false

/-- A field name is a digest syllable and the field ending `C1 C2 V`: five
letters, field-shaped by the ending, with no marker at the front. -/
def fieldShapeOk (src word : String) : Bool :=
  match labelOf src word with
  | none => false
  | some n =>
      n.length == 5
        && (match shapeOf n with | .ok sh => sh == .field | .error _ => false)
        -- the last three letters are the ending: a consonant pair and a vowel
        && (match n.toList with
            | [_, _, c1, c2, v] => isConsonant c1 && isConsonant c2 && isVowel v
            | _ => false)

def resolveSrc : String :=
  "surema { kansa: nili, resta: surema } .
   sorpan { panva: nili -> surema } .
   nat : surema = { # kansa = 0 ; # resta = # } .
   natsun = { # panva = \\ban -> { # kansa = ban ; # resta = natsun panva (ban sumta 1) } } .
   !{ (natsun panva 0) kansa }"

/-- The same module with every word of the draft renamed: field labels and
definition names must not move. -/
def resolveRenamed : String :=
  "suraxa { kansa: nili, resta: suraxa } .
   sonrak { panva: nili -> suraxa } .
   kado : suraxa = { # kansa = 0 ; # resta = # } .
   sonrat = { # panva = \\ban -> { # kansa = ban ; # resta = sonrat panva (ban sumta 1) } } .
   !{ (sonrat panva 0) kansa }"

def resolveTests : List (String × Bool) :=
  [ -- the workflow
    ("resolve: the resolved module is canonical",
      match resolved resolveSrc with
      | some out => isCanonical out
      | none => false),
    ("resolve: a canonical module is its own resolution",
      match resolved resolveSrc with
      | some out => resolved out == some out
      | none => false),
    ("resolve: a draft is not canonical",
      canonicalOf resolveSrc == some false),
    ("resolve: the draft itself is not canonical", !isCanonical resolveSrc),
    ("resolve: every draft word gets a name",
      match Resolve.run resolveSrc with
      | .ok o => o.names.length == 4 && o.fields.length == 3
      | .error _ => false),
    -- field names are derived from the type, so a word rename moves nothing
    ("resolve: renaming words moves no field label",
      labelsOf resolveSrc == labelsOf resolveRenamed),
    -- field labels
    ("field: shape", fieldShapeOk resolveSrc "kansa"),
    ("field: the same type is one label",
      sameLabel "ba { kansa: nili } ." "bu { resta: nili } ." "kansa" "resta"),
    ("field: a different type is a different label",
      differsLabel "ba { kansa: nili } ." "bu { resta: banu } ." "kansa" "resta"),
    ("field: recursion keeps the label",
      sameLabel "ba { kansa: nili, resta: ba } ."
                "ba { kansa: nili, resta: ba } ." "kansa" "kansa"),
    -- the rules that make a label a function of its type
    ("field: one interface may not repeat a type", fails "ba { kansa: nili, resta: nili } ."),
    ("field: one word has one type",
      fails "ba { kansa: nili } . bu { kansa: banu } ."),
    ("field: a type must be an interface",
      fails "ba = 0 . bu { kansa: ba } ."),
    -- an observed field has to be declared, or be a prelude accessor
    ("field: an undeclared field is an error", fails "kad = 0 kansa 1 ."),
    ("field: an undeclared clause field is an error",
      fails "kad = { # kansa = 0 } ."),
    ("field: a prelude accessor needs no declaration",
      !fails "kad = 0 sumta 1 ."),
    -- bound variables are not part of the ABI
    ("resolve: a parameter keeps its word",
      match resolved "kad = \\ban -> ban ." with
      | some out => out.contains "ban"
      | none => false) ]

end Molfu.Tests
