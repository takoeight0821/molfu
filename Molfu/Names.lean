/-
namegen: the mechanical identifiers of `docs/04-names.md`.

The pipeline is: collect the top-level declarations, resolve display names into
a reference graph, condense that graph into strongly connected components, and
hash each component in dependency order. A component's serialization mentions
only its own members (as local indices) and the machine names of the components
it references, so a name depends on a declaration's content and its transitive
callees — never on comments, display names, positions, or declaration order.

`namegen = 1` is part of every serialization (`docs/04-names.md` §4.13).
-/

import Molfu.Syntax
import Molfu.Parser
import Molfu.Pretty
import Molfu.Sha256

namespace Molfu.Names

open Molfu (Expr Ty Item Module Word)

/-- The version of the algorithm. Bumping it renames everything. -/
def version : Nat := 1

/-! ## Serialization primitives

The feature vector is serialized with length prefixes, so no value can contain a
delimiter that another value could mimic (`docs/04-names.md` §4.7). -/

def serStr (s : String) : String := toString s.toUTF8.size ++ ":" ++ s

def serNat (n : Nat) : String := toString n ++ ";"

def serOpt {α : Type} (f : α → String) : Option α → String
  | none => "0"
  | some s => "1" ++ f s

/-- Lexicographic comparison, so canonical orders do not depend on a library. -/
def strLt (a b : String) : Bool :=
  let rec go : List Char → List Char → Bool
    | [], [] => false
    | [], _ :: _ => true
    | _ :: _, [] => false
    | x :: xs, y :: ys => if x == y then go xs ys else x.val < y.val
  go a.toList b.toList

/-- Insertion sort with `strLt`; the lists are small. -/
def sortStrs (xs : List String) : List String :=
  let rec ins (x : String) : List String → List String
    | [] => [x]
    | y :: ys => if strLt x y then x :: y :: ys else y :: ins x ys
  match xs with
  | [] => []
  | x :: rest => ins x (sortStrs rest)

def joinWith (sep : String) : List String → String
  | [] => ""
  | [x] => x
  | x :: rest => x ++ sep ++ joinWith sep rest

/-! ## Declarations -/

/-- The `kind` slot of the feature vector. -/
inductive Kind where
  | data
  | codata
  | function
  | iface
  deriving Repr, DecidableEq

def Kind.tag : Kind → String
  | .data => "D"
  | .codata => "C"
  | .function => "F"
  | .iface => "I"

def Kind.label : Kind → String
  | .data => "data"
  | .codata => "codata"
  | .function => "function"
  | .iface => "interface"

/-- A top-level declaration. The display name is metadata and is never hashed. -/
structure Decl where
  display : String
  params : List String
  ty : Option Ty
  tag : Option String
  body : Expr
  fields : List (Word × Ty)
  kind : Kind
  deriving Repr

def Decl.empty : Decl where
  display := ""
  params := []
  ty := none
  tag := none
  body := .fail
  fields := []
  kind := .function

/-- The kind a body implies (`docs/04-names.md` §4.6). -/
def bodyKind (e : Expr) : Kind :=
  match e with
  | .literal _ => .codata
  | .tuple _ | .int _ => .data
  | _ => .function

/-- The declarations of a module, in source order. A program is an entry point,
not a definition, so it is not named. -/
def collect (m : Module) : Except String (List Decl) := do
  let mut out : List Decl := []
  for item in m.items do
    match item with
    | .defn head params ty tag body =>
        out := out ++ [{ display := head.text, params := params.map (·.text), ty,
                         tag, body, fields := [], kind := bodyKind body }]
    | .iface name fields =>
        out := out ++ [{ display := name.text, params := [], ty := none,
                         tag := none, body := .fail, fields, kind := .iface }]
    | .program _ => pure ()
  let names := out.map (·.display)
  if names.eraseDups.length != names.length then
    throw "two declarations share a display name"
  return out

/-! ## The reference graph -/

/-- The de Bruijn index of a name in a binder stack (nearest binder is 0). -/
def idxOf (locals : List String) (s : String) : Option Nat :=
  let rec go (i : Nat) : List String → Option Nat
    | [] => none
    | y :: ys => if y == s then some i else go (i + 1) ys
  go 0 locals

/-- Every top-level name a type mentions. -/
partial def refsTy : Ty → List String
  | .name w => [w.text]
  | .record fs => fs.flatMap fun (_, t) => refsTy t
  | .tuple ts => ts.flatMap refsTy
  | .arrow d c => refsTy d ++ refsTy c
  | .bottom => []

/-- Every top-level name an expression mentions, not counting bound ones. -/
partial def refsExpr (locals : List String) (e : Expr) : List String :=
  match e with
  | .var w => if (idxOf locals w.text).isSome then [] else [w.text]
  | .int _ | .self | .fail => []
  | .tuple es => es.flatMap (refsExpr locals)
  | .seq a b | .eq a b | .choice a b =>
      refsExpr locals a ++ refsExpr locals b
  | .obs _ args => args.flatMap (refsExpr locals)
  | .lam ps b => refsExpr ((ps.map (fun p => p.text)).reverse ++ locals) b
  | .exists w b => refsExpr (w.text :: locals) b
  | .one e | .all e => refsExpr locals e
  | .annot e ty => refsExpr locals e ++ refsTy ty
  | .literal cs => cs.flatMap fun (l, r) =>
      refsExpr locals l ++ refsExpr locals r

/-! ## Expression serialization

Markers, all serialization-only:

| marker | meaning |
|---|---|
| `@k` | local binder, de Bruijn index |
| `%k` | a member of the same component, canonical position |
| `#<name>` | another component, by machine name |
| `?<name>` | a name that this module does not define |
| `S` | `#`, the object under definition |
-/

/-- How top-level names are serialized in the current component.

`selfRef s` when `s` is a name this component defines, `localRef s = some k`
when it is a member at position `k`, and `globalRef s = some n` when it is a
name this module defines in another component, with machine name `n`. A
component's own name may occur inside the component itself, as in
`surema { kansa: nili, resta: surema }`; that occurrence is written `S`, never
the display name. -/
structure Scope where
  selfRef : String → Bool
  localRef : String → Option Nat
  globalRef : String → Option String

partial def serTy (sc : Scope) : Ty → String
  | .name w =>
      if sc.selfRef w.text then "TS"
      else
        match sc.globalRef w.text with
        | some n => "T" ++ serStr n
        | none => "T?" ++ serStr w.text
  | .record fs =>
      let one (f : Word × Ty) : String := serStr f.1.text ++ serTy sc f.2
      "(r" ++ joinWith "" (sortStrs (fs.map one)) ++ ")"
  | .tuple ts => "(p" ++ joinWith "" (ts.map (serTy sc)) ++ ")"
  | .arrow d c => "(-> " ++ serTy sc d ++ serTy sc c ++ ")"
  | .bottom => "_"

partial def serExpr (locals : List String) (sc : Scope) (e : Expr) : String :=
  match e with
  | .var w =>
      match idxOf locals w.text with
      | some k => "@" ++ serNat k
      | none =>
          match sc.localRef w.text with
          | some k => "%" ++ serNat k
          | none =>
              if sc.selfRef w.text then "S"
              else
                match sc.globalRef w.text with
                | some n => "#" ++ serStr n
                | none => "?" ++ serStr w.text
  | .int n => "i" ++ (if n < 0 then "-" else "+") ++ serNat n.natAbs
  | .self => "S"
  | .tuple es => "(t" ++ joinWith "" (es.map (serExpr locals sc)) ++ ")"
  | .seq a b => "(s" ++ serExpr locals sc a ++ serExpr locals sc b ++ ")"
  | .eq a b => "(=" ++ serExpr locals sc a ++ serExpr locals sc b ++ ")"
  | .choice a b => "(|" ++ serExpr locals sc a ++ serExpr locals sc b ++ ")"
  | .obs acc args =>
      "(o" ++ serStr acc.text
        ++ joinWith "" (args.map (serExpr locals sc)) ++ ")"
  | .lam ps b =>
      "(l" ++ serNat ps.length ++ serExpr ((ps.map (fun p => p.text)).reverse ++ locals) sc b ++ ")"
  | .exists w b => "(e" ++ serExpr (w.text :: locals) sc b ++ ")"
  | .one e => "(1" ++ serExpr locals sc e ++ ")"
  | .all e => "(*" ++ serExpr locals sc e ++ ")"
  | .fail => "F"
  | .annot e ty => "(: " ++ serExpr locals sc e ++ serTy sc ty ++ ")"
  | .literal cs =>
      -- A codata literal is a table, not a sequence: sort the clauses so that
      -- their order in the source does not reach the hash.
      let one (c : Expr × Expr) : String :=
        serExpr locals sc c.1 ++ "=" ++ serExpr locals sc c.2
      "(L" ++ joinWith "" (sortStrs (cs.map one)) ++ ")"

/-- One declaration's content, with the component's local indices fixed by `sc`. -/
def serDecl (sc : Scope) (d : Decl) : String :=
  match d.kind with
  | .iface =>
      let one (f : Word × Ty) : String := serStr f.1.text ++ serTy sc f.2
      "(M I0" ++ joinWith "" (sortStrs (d.fields.map one)) ++ ")"
  | k =>
      "(M " ++ k.tag ++ serOpt (fun t => serTy sc t) d.ty
        ++ serOpt (serStr ·) d.tag
        ++ serExpr d.params.reverse sc d.body ++ ")"

/-! ## Strongly connected components -/

/-- The transitive closure of the reference graph (`Warshall`). -/
def closure (n : Nat) (edges : List (List Nat)) : List (List Bool) := Id.run do
  let idx := (List.range n).toArray
  let mut m : Array (Array Bool) :=
    idx.map fun i => idx.map fun j => (edges.getD i []).contains j
  for k in [0:n] do
    for i in [0:n] do
      for j in [0:n] do
        if m[i]![k]! && m[k]![j]! then
          m := m.set! i ((m[i]!).set! j true)
  return m.toList.map (·.toList)

/-- The component of each node; the id is the least member. -/
def sccIds (n : Nat) (reach : List (List Bool)) : List Nat :=
  let get (i j : Nat) : Bool := (reach.getD i []).getD j false
  (List.range n).map fun i =>
    match (List.range n).find? fun j => get i j && get j i with
    | some j => j
    | none => i

/-- Group node indices by component id, keeping index order inside a group. -/
partial def groupByScc (n : Nat) (ids : List Nat) : List (List Nat) :=
  let rec go : List Nat → List (List Nat)
    | [] => []
    | rest =>
        let id := rest.headD 0
        let members := (List.range n).filter fun j => ids.getD j 0 == id
        members :: go (rest.filter (· != id))
  go ids.eraseDups

/-- Every order of a small list; used to canonicalize an SCC's local indices. -/
partial def permutations : List Nat → List (List Nat)
  | [] => [[]]
  | xs => xs.flatMap fun x =>
      (permutations (xs.filter (· != x))).map (fun rest => x :: rest)

/-- Components larger than this keep their index order instead of being
permuted. A component this large has no realistic canonical form to search for. -/
def permuteLimit : Nat := 6

/-! ## The name -/

/-- The alphabet, in the order of `docs/01-words.md`. -/
def consonants : Array Char :=
  #['p', 'b', 't', 'd', 'k', 'g', 'f', 'v', 's', 'z', 'c', 'j', 'x', 'm', 'n', 'l', 'r']

def vowels : Array Char := #['a', 'e', 'i', 'o', 'u']

/-- 85 syllables, then a final consonant. -/
def nameSpace : Nat := 85 ^ 6 * 17

/-- Six open syllables plus a final consonant: a term-shaped word, ~42.5 bits. -/
def wordOfDigest (bytes : ByteArray) : String := Id.run do
  let be (i : Nat) : Nat :=
    (bytes[i * 4]!.toNat <<< 24) + (bytes[i * 4 + 1]!.toNat <<< 16)
      + (bytes[i * 4 + 2]!.toNat <<< 8) + bytes[i * 4 + 3]!.toNat
  let n := (be 0 <<< 32) + be 1
  let mut rest := n % nameSpace
  let mut s := ""
  for _ in [0:6] do
    let i := rest % 85
    rest := rest / 85
    s := s.push (consonants[i / 5]!)
    s := s.push (vowels[i % 5]!)
  return s.push (consonants[rest % 17]!)

/-- The machine name of a serialized component. -/
def nameOf (serial : String) : String :=
  wordOfDigest (Sha256.digest serial.toUTF8)

/-! ## The module -/

/-- One strongly connected component, after naming. -/
structure Group where
  /-- Machine name. -/
  name : String
  /-- Display names, metadata only. -/
  display : List String
  kind : Kind
  ty : Option String
  serial : String
  digest : String
  deriving Repr

namespace Group

/-- A placeholder group, used only where a total lookup is needed. -/
def empty : Group :=
  { name := "", display := [], kind := .function, ty := none, serial := "", digest := "" }

end Group

structure Result where
  /-- Display name to machine name. -/
  byDisplay : List (String × String)
  groups : List Group
  /-- `molfu.names.json`, in `docs/04-names.md` §4.12. -/
  manifest : String
  deriving Repr

structure Ctx where
  decls : List Decl
  groups : List (List Nat)
  edges : List (List Nat)

/-- The index of a declaration, by display name. -/
def Ctx.declOf (ctx : Ctx) (s : String) : Option Nat :=
  (List.range ctx.decls.length).find? fun i => (ctx.decls.getD i Decl.empty).display == s

/-- The component containing a declaration. -/
def Ctx.groupOf (ctx : Ctx) (i : Nat) : Option Nat :=
  ctx.groups.findIdx? (·.contains i)

/-- The components that a component references, other than itself. -/
def Ctx.depsOf (ctx : Ctx) (k : Nat) (g : List Nat) : List Nat :=
  let refs := g.flatMap fun i => ctx.edges.getD i []
  (List.range ctx.groups.length).filter fun j =>
    j != k && (ctx.groups.getD j []).any (fun t => refs.contains t)

/-- Serialize a component, trying every order of its members so that the local
indices do not depend on the order they were written in. -/
def serialOf (ctx : Ctx) (named : List (Nat × String)) (k : Nat) (g : List Nat) :
    Except String String := do
  let nameOfGroup (j : Nat) : Option String :=
    (named.find? (fun p => p.1 == j)).map (·.2)
  -- Every dependency must be named already.
  for j in ctx.depsOf k g do
    if (nameOfGroup j).isNone then
      throw "namegen: a component was named before its dependency"
  let scOf (ord : List Nat) : Scope := {
    selfRef := fun s => g.any fun i =>
      (ctx.decls.getD i Decl.empty).display == s
    localRef := fun s => ord.findIdx? fun i =>
      (ctx.decls.getD i Decl.empty).display == s
    globalRef := fun s =>
      match ctx.declOf s with
      | none => none
      | some i =>
          match ctx.groupOf i with
          | none => none
          | some j => if j == k then none else nameOfGroup j }
  let serOf (ord : List Nat) : String :=
    let sc := scOf ord
    let serials := ord.map fun i => serDecl sc (ctx.decls.getD i Decl.empty)
    "(G" ++ serNat version ++ joinWith "" (sortStrs serials) ++ ")"
  let orders := if g.length ≤ permuteLimit then permutations g else [g]
  let versions := orders.map serOf
  match versions with
  | [] => throw "namegen: an empty component"
  | v :: rest => return rest.foldl (fun best w => if strLt w best then w else best) v

/-- Assign a name to every component, dependencies first. -/
partial def nameAll (ctx : Ctx) (pending : List Nat) (named : List (Nat × String))
    (fuel : Nat) : Except String (List (Nat × String)) := do
  match pending with
  | [] => return named
  | _ =>
      match fuel with
      | 0 => throw "namegen: could not order the components"
      | f + 1 =>
          let ready := pending.find? fun k =>
            (ctx.depsOf k (ctx.groups.getD k [])).all fun j =>
              (named.find? (fun p => p.1 == j)).isSome
          match ready with
          | none => throw "namegen: the condensation is not acyclic"
          | some k =>
              let g := ctx.groups.getD k []
              let serial ← serialOf ctx named k g
              let name := nameOf serial
              nameAll ctx (pending.filter (· != k))
                (named ++ [(k, name)]) f

/-- Escape a string for JSON. -/
def jsonStr (s : String) : String :=
  let rec go : List Char → String
    | [] => ""
    | c :: cs =>
        (match c with
         | '"' => "\\\""
         | '\\' => "\\\\"
         | '\n' => "\\n"
         | c => c.toString) ++ go cs
  "\"" ++ go s.toList ++ "\""

/-- Run namegen on a parsed module. -/
def run (m : Module) : Except String Result := do
  let decls ← collect m
  let n := decls.length
  let names := decls.map (·.display)
  let refsOf (d : Decl) : List String :=
    (if d.kind == .iface then [] else refsExpr d.params.reverse d.body)
      ++ (match d.ty with | some t => refsTy t | none => [])
      ++ refsTy (.record d.fields)
  let edges : List (List Nat) := decls.map fun d =>
    (refsOf d).filterMap fun r => names.findIdx? (· == r)
  let reach := closure n edges
  let groups := groupByScc n (sccIds n reach)
  let ctx : Ctx := { decls, groups, edges }
  let named ← nameAll ctx (List.range groups.length) [] (n + 2)
  -- Every name must be a distinct serialization.
  let mut groupsOut : List Group := []
  for k in List.range groups.length do
    let g := groups.getD k []
    let name := (named.find? (fun p => p.1 == k)).map (·.2) |>.getD ""
    let serial ← serialOf ctx named k g
    -- The serial must reproduce the name that `nameAll` has already assigned;
    -- otherwise the manifest would carry a digest that disagrees with it.
    if nameOf serial != name then
      throw s!"namegen: {name} was assigned a serial that hashes elsewhere"
    let display := sortStrs (g.map fun i => (decls.getD i Decl.empty).display)
    let kind := (decls.getD (g.headD 0) Decl.empty).kind
    let ty := (decls.getD (g.headD 0) Decl.empty).ty.map Ty.render
    let entry : Group :=
      { name := name, display := display, kind := kind, ty := ty, serial := serial,
        digest := Sha256.toHex (Sha256.digest serial.toUTF8) }
    groupsOut := groupsOut ++ [entry]
  -- Components with the same serialization are the same definition: one name,
  -- one entry, every display name (docs/04-names.md §4.9).
  let merge (acc : List Group) (g : Group) : List Group :=
    match acc.findIdx? (fun e => e.serial == g.serial) with
    | some i => acc.set i { (acc.getD i g) with display := sortStrs ((acc.getD i g).display ++ g.display) }
    | none => acc ++ [g]
  let merged := groupsOut.foldl merge []
  -- Truncation collisions are errors (docs/04-names.md §4.9).
  for (g, other) in merged.zip merged do
    if g.name == other.name && g.serial != other.serial then
      throw s!"namegen: truncation collision at {g.name} between {g.display} and {other.display}"
  let entries := sortStrs (merged.map fun g =>
    jsonStr g.name ++ ": {\"kind\": " ++ jsonStr (Kind.label g.kind)
      ++ ", \"type\": " ++ jsonStr (g.ty.getD "⊥")
      ++ ", \"display\": [" ++ joinWith ", " (g.display.map jsonStr) ++ "]"
      ++ ", \"source\": []"
      ++ ", \"digest\": " ++ jsonStr g.digest ++ "}")
  let manifest := "{\n  \"namegen\": " ++ toString version
    ++ ",\n  \"names\": {\n    " ++ joinWith ",\n    " entries ++ "\n  }\n}"
  let byDisplay := merged.flatMap fun g => g.display.map (fun d => (d, g.name))
  return { byDisplay, groups := merged, manifest }

/-- Run namegen on source text. -/
def runSource (src : String) : Except String Result := do
  let m ← Molfu.parse src
  run m

end Molfu.Names
