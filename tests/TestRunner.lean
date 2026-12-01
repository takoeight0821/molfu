/-
M1 checks: word shapes, lexing, parsing, and parse/print/parse round trips.

Run with `lake test`.
-/

import Molfu
import tests.NamesTest
import tests.ElabTest
import tests.ResolveTest

open Molfu

def shapeIs (want : Shape) (s : String) : Bool :=
  match shapeOf s with
  | .ok sh => sh == want
  | .error _ => false

def shapeFails (s : String) : Bool :=
  match shapeOf s with
  | .ok _ => false
  | .error _ => true

def kindName (t : Token) : String :=
  match t.kind with
  | .word w => s!"w:{w.text}:{if w.shape == .field then "field" else "term"}"
  | .int n => s!"i:{n}"
  | .str s => s!"s:{s}"
  | .op o => s!"o:{o.text}"
  | .eof => "eof"

def kinds (src : String) : List String :=
  match lex src with
  | .error _ => ["<lex error>"]
  | .ok toks => toks.toList.map kindName

def parsesOk (src : String) : Bool :=
  match parse src with
  | .ok _ => true
  | .error _ => false

def parsesFails (src : String) : Bool :=
  match parse src with
  | .ok _ => false
  | .error _ => true

/-- The printer's output must parse back to the same tree. -/
def roundTrips (src : String) : Bool :=
  match parse src with
  | .error _ => false
  | .ok m1 =>
      match parse (Module.render m1) with
      | .error _ => false
      | .ok m2 => reprStr m1 == reprStr m2

/-- The programs in `examples/` are the fixed points of the drafts in `drafts/`:
`resolve` maps one to the other, and the program is already canonical. This is
the claim of `docs/04-names.md` §4.1 held by the repository rather than by the
prose. -/
def exampleTests : IO (List (String × Bool)) := do
  let mut out : List (String × Bool) := []
  for n in ["nats", "stream", "types"] do
    let draft ← IO.FS.readFile s!"drafts/{n}.molfu"
    let program ← IO.FS.readFile s!"examples/{n}.molfu"
    out := out ++ [(s!"examples: {n} is the program its draft denotes",
      match parse draft, parse program with
      | .ok _, .ok m =>
          match Resolve.run draft with
          | .ok o => reprStr o.module == reprStr m
          | .error _ => false
      | _, _ => false)]
    out := out ++ [(s!"examples: {n} is canonical",
      match Resolve.run program with
      | .ok o => o.canonical
      | .error _ => false)]
  pure out

def tests : List (String × Bool) :=
  [ -- word shapes: field
    ("field molfu", shapeIs .field "molfu"),
    ("field kansa", shapeIs .field "kansa"),
    ("field resta", shapeIs .field "resta"),
    ("field banna", shapeIs .field "banna"),
    ("field kantara", shapeIs .field "kantara"),
    -- word shapes: term
    ("term surema", shapeIs .term "surema"),
    ("term natsun", shapeIs .term "natsun"),
    ("term ba", shapeIs .term "ba"),
    ("term banrot", shapeIs .term "banrot"),
    ("term kot", shapeIs .term "kot"),
    -- word shapes: rejected
    ("reject hama", shapeFails "hama"),
    ("reject a", shapeFails "a"),
    ("reject xr", shapeFails "xr"),
    ("reject baanna", shapeFails "baanna"),
    ("reject kantra", shapeFails "kantra"),
    ("reject bantrau", shapeFails "bantrau"),
    -- lexing
    ("lex words", kinds "kad kansa" == ["w:kad:term", "w:kansa:field", "eof"]),
    ("lex no spaces", kinds "ba=be" == ["w:ba:term", "o:=", "w:be:term", "eof"]),
    ("lex comment", kinds "-- hi\nkad" == ["w:kad:term", "eof"]),
    ("lex negative", kinds "-5" == ["i:-5", "eof"]),
    ("lex arrow", kinds "#->" == ["o:#", "o:->", "eof"]),
    ("lex dot", kinds "kad.kansa" == ["w:kad:term", "o:.", "w:kansa:field", "eof"]),
    ("lex string", kinds "\"hi\"" == ["s:hi", "eof"]),
    -- parsing
    ("parse interface", parsesOk "surema { kansa: nili, resta: surema } ."),
    ("parse literal", parsesOk "kad : surema = { # kansa = 0 ; # resta = # } ."),
    ("parse observation", parsesOk "kad = kansa ba ."),
    ("parse definition param", parsesOk "kad ba = ba ."),
    ("parse lambda", parsesOk "kad = \\ba -> ba ."),
    ("parse existential", parsesOk "!{ ?ba -> ba } ."),
    ("parse tuple", parsesOk "!{ (1, 2) } ."),
    ("parse program", parsesOk "!{ 1 | ~ } ."),
    ("parse nested observation", parsesOk "!{ kansa (resta ba) } ."),
    ("parse items", parsesOk "kad = 0 . be = 1 ."),
    ("reject hash outside literal", parsesFails "kad = # ."),
    ("reject two field words", parsesFails "kad = kansa resta ."),
    ("reject no field word", parsesFails "kad = ba be bu ."),
    ("reject field head", parsesFails "kansa = ba ."),
    ("reject field param", parsesFails "kad kansa = ba ."),
    ("reject missing dot", parsesFails "kad = 0 be = 1 ."),
    -- round trips
    ("rt interface", roundTrips "surema { kansa: nili, resta: surema } ."),
    ("rt literal", roundTrips "kad : surema = { # kansa = 0 ; # resta = # } ."),
    ("rt nested literal", roundTrips "kad : surema = { # kansa = 0 ; # resta = { # kansa = 1 ; # resta = # } } ."),
    ("rt precedence", roundTrips "kad = ba | be ; bu = 0 ."),
    ("rt seq", roundTrips "kad = ba ; be ; bu ."),
    ("rt eq", roundTrips "kad = ba = be = bu ."),
    ("rt choice", roundTrips "kad = ba | be | bu ."),
    ("rt observation", roundTrips "kad = kansa 1 2 ."),
    ("rt lambda", roundTrips "kad = \\ba, be -> ba ."),
    ("rt tuple", roundTrips "kad = (ba, (be, bu)) ."),
    ("rt program", roundTrips "!{ 1 | ~ } ."),
    ("rt inline literal", roundTrips "!{ ({ # kansa = 0 ; # resta = # }) kansa } ."),
    ("rt call with args", roundTrips "!{ ((natsun panva 0) resta) kansa } ."),
    ("rt callable literal",
      roundTrips "natsun = { # panva = \\ban -> { # kansa = ban ; # resta = natsun panva (ban sumta 1) } } ."),
    ("rt accessor in the middle", roundTrips "kad = ba kansa be ."),
    ("rt accessor first", roundTrips "kad = kansa ba be ."),
    ("rt items", roundTrips "kad = 0 . be = 1 ."),
    ("rt tag", roundTrips "kad : nili \"tag\" = 0 ."),
    -- Q12: ascription and arrow types
    ("rt ascription", roundTrips "kad = 0 : nili ."),
    ("rt ascription of an observation", roundTrips "kad = ba kansa : nili ."),
    ("rt ascribed lambda", roundTrips "kad = (\\ba -> ba) : nili -> nili ."),
    ("rt chained ascription", roundTrips "kad = (0 : nili) : banu ."),
    ("rt arrow type", roundTrips "natsun { panva: nili -> surema } ."),
    ("rt arrow is right-associative", roundTrips "banu { kansa: nili -> surema -> banu } ."),
    ("rt arrow grouping", roundTrips "banu { kansa: (nili -> surema) -> nili } ."),
    ("rt tuple type", roundTrips "banu { kansa: (nili, surema) } ."),
    ("rt ascription in a clause", roundTrips "kad = { # kansa = 0 : nili } ."),
    ("rt ascription in an interface value",
      roundTrips "natsun = { # panva = (\\ban -> { # kansa = ban }) : nili -> surema } ."),
    ("ascription needs no brackets once", parsesOk "kad = 0 : nili ."),
    ("two ascriptions need brackets", parsesFails "kad = 0 : nili : banu ."),
    ("a definition annotation is not an ascription",
      match parse "kad : nili = 0 ." with
      | .ok m => reprStr m |>.contains "annot"
      |> (fun hasAnnot => not hasAnnot)
      | .error _ => false) ]
  ++ Molfu.Tests.namesTests ++ Molfu.Tests.elabTests
  ++ Molfu.Tests.resolveTests

def main : IO UInt32 := do
  let mut total := 0
  let mut bad := 0
  for (name, ok) in tests ++ (← exampleTests) do
    total := total + 1
    if ok then
      pure ()
    else do
      bad := bad + 1
      IO.println s!"FAIL  {name}"
  IO.println s!"{total - bad}/{total} passed"
  pure (if bad == 0 then 0 else 1)
