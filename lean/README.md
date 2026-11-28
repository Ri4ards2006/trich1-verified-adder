# TernaryProof (Lean 4, core only)

```bash
curl https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh -sSf | sh   # einmalig
lake build                       # baut und prüft alle Beweise
grep -rn "sorry" TernaryProof/   # muss leer bleiben
```

| Satz im Paper | Lean |
|---|---|
| Def. 2 (2B1T), Gültigkeit | `enc_valid`, `dec_enc`, `tv_enc` |
| Lemma 3 (Eindeutigkeit) | `fa_unique` |
| Satz 1 (Volladdierer) | `fa_correct` |
| Satz 2 (relational) | `ripple_rel` |
| Korollar 1 (Ripple, jedes n) | `ripple_correct` |
| Satz 3 (Dual-Carry-Chain, Abschn. VI) | `dual_chain_local`, `dual_chain_correct` |

Keine Mathlib nötig: Der Build dauert Sekunden statt Stunden, und die Trusted Base ist nur der Lean-Kernel.
