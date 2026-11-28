/-
  TernaryProof.Basic -- balanced ternary, 2B1T encoding and ripple-carry correctness.

  Core Lean 4 only (no Mathlib): every proof is closed by `decide`, `rfl`, `rw` or `omega`.
  Paper references: Definitions 1-4, Lemma 3, Theorems 1-3, Corollary 1 (draft v0.3).
-/
namespace TernaryProof

/-! ## Trits and the 2B1T code -/

inductive Trit where
  | neg | zero | pos
  deriving DecidableEq, Repr

def Trit.val : Trit → Int
  | .neg  => -1
  | .zero => 0
  | .pos  => 1

/-- 2B1T code as (pos rail, neg rail); `(true, true)` is the reserved code. -/
def Trit.enc : Trit → Bool × Bool
  | .neg  => (false, true)
  | .zero => (false, false)
  | .pos  => (true, false)

def Trit.dec : Bool × Bool → Trit
  | (true, false) => .pos
  | (false, true) => .neg
  | _             => .zero

/-- Arithmetic reading of a rail pair: pos - neg (the RTL's `tv`). -/
def tv (r : Bool × Bool) : Int :=
  (if r.1 then 1 else 0) - (if r.2 then 1 else 0)

theorem enc_valid (t : Trit) : t.enc ≠ (true, true) := by
  cases t <;> decide

theorem dec_enc (t : Trit) : Trit.dec t.enc = t := by
  cases t <;> rfl

theorem tv_enc (t : Trit) : tv t.enc = t.val := by
  cases t <;> decide

/-! ## The balanced-ternary full adder (Definition 3, Lemma 3, Theorem 1) -/

/-- The unique `(s, c)` with `s + 3 * c = x` for `x` in `[-3, 3]`. -/
def sc (x : Int) : Trit × Trit :=
  if x = -3 then (.zero, .neg) else
  if x = -2 then (.pos, .neg) else
  if x = -1 then (.neg, .zero) else
  if x = 0 then (.zero, .zero) else
  if x = 1 then (.pos, .zero) else
  if x = 2 then (.neg, .pos) else
  (.zero, .pos)

def fa (a b c : Trit) : Trit × Trit :=
  sc (a.val + b.val + c.val)

/-- Theorem 1: the full adder satisfies `s + 3c' = a + b + c` (27 cases). -/
theorem fa_correct (a b c : Trit) :
    (fa a b c).1.val + 3 * (fa a b c).2.val = a.val + b.val + c.val := by
  cases a <;> cases b <;> cases c <;> decide

/-- Lemma 3 (uniqueness): any `(s, c')` satisfying the cell equation is `fa a b c`. -/
theorem fa_unique (a b c s c' : Trit)
    (h : s.val + 3 * c'.val = a.val + b.val + c.val) : (s, c') = fa a b c := by
  revert h
  cases a <;> cases b <;> cases c <;> cases s <;> cases c' <;> decide

/-! ## Words and the relational ripple-carry theorem (Theorem 2) -/

/-- Powers of three, recursive so that `pow3 (n + 1)` unfolds definitionally. -/
def pow3 : Nat → Int
  | 0     => 1
  | n + 1 => 3 * pow3 n

/-- Weighted sum `Σ_{i<n} 3^i * f i`, least significant digit first. -/
def wsum (f : Nat → Int) : Nat → Int
  | 0     => 0
  | n + 1 => wsum f n + pow3 n * f n

/-- Theorem 2: local cell equations at every position imply the word equation. -/
theorem ripple_rel (a b s c : Nat → Int) (n : Nat)
    (h : ∀ i, i < n → s i + 3 * c (i + 1) = a i + b i + c i) :
    wsum s n + pow3 n * c n = wsum a n + wsum b n + c 0 := by
  induction n with
  | zero =>
    show 0 + 1 * c 0 = 0 + 0 + c 0
    omega
  | succ n ih =>
    have ih' := ih (fun i hi => h i (by omega))
    have hn := h n (by omega)
    -- multiply the cell equation at position n by 3^n and distribute
    have e1 : pow3 n * (s n + 3 * c (n + 1)) = pow3 n * (a n + b n + c n) := by
      rw [hn]
    have e2 : pow3 n * (s n + 3 * c (n + 1)) = pow3 n * s n + 3 * (pow3 n * c (n + 1)) := by
      rw [Int.mul_add, Int.mul_left_comm]
    have e3 : pow3 n * (a n + b n + c n) = pow3 n * a n + pow3 n * b n + pow3 n * c n := by
      rw [Int.mul_add, Int.mul_add]
    have e4 : pow3 (n + 1) * c (n + 1) = 3 * (pow3 n * c (n + 1)) :=
      Int.mul_assoc 3 (pow3 n) (c (n + 1))
    show wsum s n + pow3 n * s n + pow3 (n + 1) * c (n + 1)
        = wsum a n + pow3 n * a n + (wsum b n + pow3 n * b n) + c 0
    -- all products are atoms for omega; the remaining step is linear
    omega

/-! ## Corollary 1: the functional ripple-carry adder is correct for every width -/

def rcarry (a b : Nat → Trit) (cin : Trit) : Nat → Trit
  | 0     => cin
  | i + 1 => (fa (a i) (b i) (rcarry a b cin i)).2

def rsum (a b : Nat → Trit) (cin : Trit) (i : Nat) : Trit :=
  (fa (a i) (b i) (rcarry a b cin i)).1

theorem ripple_correct (a b : Nat → Trit) (cin : Trit) (n : Nat) :
    wsum (fun i => (rsum a b cin i).val) n + pow3 n * (rcarry a b cin n).val
      = wsum (fun i => (a i).val) n + wsum (fun i => (b i).val) n + cin.val :=
  ripple_rel (fun i => (a i).val) (fun i => (b i).val)
    (fun i => (rsum a b cin i).val) (fun i => (rcarry a b cin i).val) n
    (fun i _ => fa_correct (a i) (b i) (rcarry a b cin i))

/-! ## Dual binary carry chains (Theorem 3, Section VI): two binary carries make one ternary carry -/

/-- Per position: unbalanced digit addition (carry `k`) followed by the
    unbalanced-to-balanced conversion (carry `k'`) satisfies the balanced cell
    equation with the ternary carry `k + k' - 1`. -/
theorem dual_chain_local (a b s w k k' k1 k1' : Int)
    (h1 : (a + 1) + (b + 1) + k = w + 3 * k1)
    (h2 : w + k' = s + 3 * k1') :
    s + 3 * (k1 + k1' - 1) = a + b + (k + k' - 1) := by
  omega

theorem dual_chain_correct (a b s w k k' : Nat → Int) (n : Nat)
    (h1 : ∀ i, i < n → (a i + 1) + (b i + 1) + k i = w i + 3 * k (i + 1))
    (h2 : ∀ i, i < n → w i + k' i = s i + 3 * k' (i + 1)) :
    wsum s n + pow3 n * (k n + k' n - 1)
      = wsum a n + wsum b n + (k 0 + k' 0 - 1) :=
  ripple_rel a b s (fun i => k i + k' i - 1) n
    (fun i hi => dual_chain_local (a i) (b i) (s i) (w i) (k i) (k' i)
      (k (i + 1)) (k' (i + 1)) (h1 i hi) (h2 i hi))

end TernaryProof
