"""Cross-check of the two `omega` steps in TernaryProof/Basic.lean with z3.

Products of non-constant terms are atoms for omega (Lean core, Omega/Frontend.lean:
`mkAtomLinearCombo`), so each step is a linear implication over integer atoms.
z3 proves the implication valid by showing its negation is unsatisfiable.
"""
from z3 import Ints, Solver, Implies, And, Not, unsat

def valid(name, hyp, goal):
    s = Solver()
    s.add(Not(Implies(hyp, goal)))
    r = s.check()
    print(f"{name}: {'VALID' if r == unsat else 'NOT VALID: ' + str(s.model())}")
    return r == unsat

# atoms of ripple_rel, succ case
Ws, Wa, Wb, c0 = Ints("wsum_s wsum_a wsum_b c0")
Xs, Xa, Xb, Xc = Ints("p3n_s p3n_a p3n_b p3n_cn")        # pow3 n * f n
Y, Z, P, Q = Ints("p3n_c1 p3n1_c1 p3n_lhs p3n_rhs")      # pow3 n * c(n+1), pow3(n+1)*c(n+1), ...
sn, an, bn, cn, c1 = Ints("s_n a_n b_n c_n c_n1")

ok1 = valid("ripple_rel/succ",
    And(Ws + Xc == Wa + Wb + c0,          # ih'
        sn + 3 * c1 == an + bn + cn,      # hn
        P == Q,                           # e1
        P == Xs + 3 * Y,                  # e2
        Q == Xa + Xb + Xc,                # e3
        Z == 3 * Y),                      # e4
    Ws + Xs + Z == Wa + Xa + (Wb + Xb) + c0)

# ripple_rel, zero case: 0 + 1*c0 = 0 + 0 + c0
ok0 = valid("ripple_rel/zero", True, 0 + 1 * c0 == 0 + 0 + c0)

# dual_chain_local
a, b, s, w, k, kp, k1, k1p = Ints("a b s w k kp k1 k1p")
ok2 = valid("dual_chain_local",
    And((a + 1) + (b + 1) + k == w + 3 * k1, w + kp == s + 3 * k1p),
    s + 3 * (k1 + k1p - 1) == a + b + (k + kp - 1))

raise SystemExit(0 if ok0 and ok1 and ok2 else 1)
