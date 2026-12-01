/-
SHA-256, written out because namegen may not depend on a library.

Only what `docs/04-names.md` §4.8 needs: hash a byte array, then read the first
eight bytes as a big-endian integer. FIPS 180-4.
-/

namespace Molfu.Sha256

/-- FIPS 180-4 round constants. -/
def k : Array UInt32 := #[
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
  0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
  0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
  0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
  0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
  0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2]

/-- The initial hash value. -/
def init : Array UInt32 := #[
  0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c,
  0x1f83d9ab, 0x5be0cd19]

def rotr (x : UInt32) (n : UInt32) : UInt32 := (x >>> n) ||| (x <<< (32 - n))

/-- Pad the message to a multiple of 64 bytes, FIPS 180-4 §5.1.1. -/
def pad (msg : ByteArray) : ByteArray :=
  let len := msg.size
  let withOne := msg.push 0x80
  let padZeros := (56 - (len + 1) % 64) % 64
  let zeros := ByteArray.mk (Array.replicate padZeros 0)
  -- The bit length is 64-bit big-endian.
  let bits := len * 8
  let lenBytes := ByteArray.mk (Array.ofFn (n := 8) fun (i : Fin 8) =>
    UInt8.ofNat ((bits >>> ((7 - i.val) * 8)) &&& 0xff))
  withOne ++ zeros ++ lenBytes

/-- Read a 4-byte big-endian word. -/
def wordAt (block : ByteArray) (i : Nat) : UInt32 :=
  let b (j : Nat) : UInt32 := (block[i * 4 + j]!).toUInt32
  (b 0 <<< 24) ||| (b 1 <<< 16) ||| (b 2 <<< 8) ||| b 3

/-- Compress one 64-byte block into the state. -/
def compress (h : Array UInt32) (block : ByteArray) : Array UInt32 := Id.run do
  let mut w : Array UInt32 := Array.replicate 64 0
  for i in [0:16] do
    w := w.set! i (wordAt block i)
  for i in [16:64] do
    let x0 := w[i - 15]!
    let x1 := w[i - 2]!
    let s0 := rotr x0 7 ^^^ rotr x0 18 ^^^ (x0 >>> 3)
    let s1 := rotr x1 17 ^^^ rotr x1 19 ^^^ (x1 >>> 10)
    w := w.set! i (w[i - 16]! + s0 + w[i - 7]! + s1)
  let mut a := h[0]!
  let mut b := h[1]!
  let mut c := h[2]!
  let mut d := h[3]!
  let mut e := h[4]!
  let mut f := h[5]!
  let mut g := h[6]!
  let mut hh := h[7]!
  for i in [0:64] do
    let s1 := rotr e 6 ^^^ rotr e 11 ^^^ rotr e 25
    let ch := (e &&& f) ^^^ (~~~e &&& g)
    let t1 := hh + s1 + ch + k[i]! + w[i]!
    let s0 := rotr a 2 ^^^ rotr a 13 ^^^ rotr a 22
    let maj := (a &&& b) ^^^ (a &&& c) ^^^ (b &&& c)
    let t2 := s0 + maj
    hh := g; g := f; f := e
    e := d + t1
    d := c; c := b; b := a
    a := t1 + t2
  return #[h[0]! + a, h[1]! + b, h[2]! + c, h[3]! + d,
           h[4]! + e, h[5]! + f, h[6]! + g, h[7]! + hh]

/-- The digest as eight words, high word first. -/
def digestWords (msg : ByteArray) : Array UInt32 :=
  let padded := pad msg
  let blocks := padded.size / 64
  Id.run do
    let mut h := init
    for i in [0:blocks] do
      h := compress h (padded.extract (i * 64) (i * 64 + 64))
    return h

/-- The digest as 32 bytes, big-endian. -/
def digest (msg : ByteArray) : ByteArray :=
  Id.run do
    let mut out := ByteArray.empty
    for x in digestWords msg do
      for j in [0:4] do
        let sh : UInt32 := UInt32.ofNat ((3 - j) * 8)
        out := out.push (UInt8.ofNat ((x >>> sh).toNat &&& 0xff))
    return out

/-- A digest rendered as lowercase hex, for manifests and messages. -/
def toHex (bytes : ByteArray) : String :=
  let digits := "0123456789abcdef".toList.toArray
  Id.run do
    let mut s := ""
    for b in bytes do
      s := s.push (digits[(b.toNat >>> 4)]!)
      s := s.push (digits[(b.toNat &&& 0xf)]!)
    return s

end Molfu.Sha256
