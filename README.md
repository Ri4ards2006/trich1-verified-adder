# TRICH-1: verified balanced-ternary addition, from theorem to silicon

[![lean](https://github.com/Ri4ards2006/trich1-verified-adder/actions/workflows/lean.yml/badge.svg)](https://github.com/Ri4ards2006/trich1-verified-adder/actions/workflows/lean.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Artifact for the paper *From Theorem to Silicon: Verified Balanced-Ternary Addition*
(Richard Zuikov, draft v0.4). One adder, checked at every level:

**Lean 4 proof → SymbiYosys → exhaustive simulation (all 3^19 inputs) → on-chip self-test on a Tang Nano 9K (Gowin GW1NR-9)**

Encoding everywhere: trit `t[1:0] = {neg, pos}`, `+1 = 01`, `0 = 00`, `-1 = 10`, `11` reserved.

## Results at a glance

| Level | What is checked | Result | Evidence |
|---|---|---|---|
| Proof | full adder, ripple carry (any n), dual-carry-chain adder | Lean 4, core only, no `sorry`, no Mathlib | `lean/`, CI badge above |
| Formal | cells, per-width witness, k-induction over the TRICH-1 top level | PASS; mutant and miswire controls FAIL as intended | `formal/` |
| Simulation | 9-trit adders, all 3^19 = 1 162 261 467 inputs | 0 mismatches, 0 invalid outputs; mutant control: 1 041 200 646 mismatches | `results/exhaustive_*.txt` |
| Silicon | same 3^19 inputs per run, on-chip, at a PLL test clock | see below | `results/bist_*.csv` |

**Silicon (one board, room temperature, Gowin EDA builds, 2 runs per point, single-cycle mode).**
Highest test clock with 0 errors:

| Design | Error-free up to | First failing clock |
|---|---|---|
| TRICH-1 cell chain | 33.8 MHz | 37.8 MHz |
| Dual-carry-chain adder | 67.5 MHz | 75.0 MHz |
| Table-style reference | 67.5 MHz | 75.0 MHz |

Raw data: `results/bist_silicon_gowin.csv`. Open-toolchain builds (Yosys + nextpnr-himbaechel + Apicula)
of the same self-test **fail on this board even at 12 MHz**, while the same designs built without ALU
primitives (`results/bist_diag_noalu.csv`) or with Gowin EDA (`results/bist_diag_gowin.csv`) pass.
The search for the cause is in `bist/alu_hunt/`, `bist/cin_repro.v` and `results/alu_hunt/`,
`results/cin_repro_silicon.txt`.

Further findings:
- **Four bugs (F1–F4) in the original TRICH-1 code**, one of them a carry function that was wrong in
  10 of 27 cases. Fix: `patches/trich-fixes-F1-F4.patch`, with Go tests in `go/`.
- **nextpnr-himbaechel-gowin has no timing arcs for LUT1–LUT3 and pass-through LUTs**, so its
  reported Fmax is too high or missing. `scripts/sdf_sta.py` redoes STA on the routed SDF with full
  path coverage. Minimal examples: `results/sta_debug/`.

## Quick start

```bash
# proofs (seconds)
cd lean && lake build && cd ..

# formal checks (each .sby file is self-contained; negative controls use "expect fail")
cd formal && sby -f tfa.sby && cd ..

# exhaustive simulation, self-test, timing sweeps: see sim/, bist/README.md, scripts/
```

Load a self-test bitstream into **SRAM only** (nothing is written to flash):

```bash
xz -dk bist/quickstart/dual_cc_single_f67.fs.xz
openFPGALoader -b tangnano9k bist/quickstart/dual_cc_single_f67.fs
# UART report, 115200 8N1; format and LEDs: bist/README.md
```

`bist/quickstart/` holds six Gowin EDA builds that ran error-free on our board (TRICH-1 at 12 and
33.75 MHz, dual-carry-chain and table-style at 27 and 67.5 MHz). `bist/openflow_evidence/` holds the
open-toolchain builds that fail on silicon, kept as evidence. Measured error counts for both:
`bist/README.md`.

## Repository layout

| Path | Contents |
|---|---|
| `lean/` | Lean 4 proofs (`fa_correct`, `ripple_correct`, `dual_chain_correct`, …); `lean/check/` re-checks the `omega` steps with z3 |
| `rtl/` | reference cells, ripple adder, dual-carry-chain adder `tadd_2cc.v`, binary baselines, TRICH-1 cell and chain (`rtl/trich/`) |
| `formal/` | SymbiYosys checks, incl. k-induction over the TRICH-1 top level (`formal/trich_top/`). `tadd.sby prove` is the monolithic baseline; it times out from N=6 (`results/scale_z3.csv`), which motivates the per-cell proof. |
| `sim/` | exhaustive 3^19 simulation (Verilator) and smoke tests |
| `go/`, `patches/` | Go tests and fix for findings F1–F4 against the original TRICH-1 repository |
| `scripts/` | SDF-based STA, timing sweeps, solver-scaling scripts |
| `synth/` | techmap LUT1–3 → LUT4 (cross-check for the nextpnr timing gap) |
| `gowin/` | vendor STA and builds with Gowin EDA (`gw_sh`) |
| `bist/` | on-chip self-test (all 3^19 inputs per run, UART report), build and sweep scripts |
| `results/` | raw logs, CSVs and SDFs behind every table in the paper |

## Tools

Lean 4.36.0 (pinned in `lean/lean-toolchain`), Yosys 0.67–0.71, nextpnr-himbaechel 0.10–0.11,
Apicula, SymbiYosys + z3, Verilator 5.020, Icarus Verilog 12.0, Go 1.26, Gowin EDA V1.9.9.03 Education.

Detailed notes on the self-test (German): `bist/README.md`.

## Citation and license

Cite via [`CITATION.cff`](CITATION.cff). Code under the [MIT License](LICENSE).
