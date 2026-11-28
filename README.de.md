# ref/ – Verifikation, Referenz-RTL, Timing und Selbsttest zum Paper-Entwurf v0.3

Geprüft werden:

- **TRICH-1:** deine Zelle `rtl/trich/ternary_alu.v`, unverändert aus `github.com/Ri4ards2006/Ternary-trich-`
  (Commit `8b8e737`), plus die daraus gebaute N-Trit-Kette `rtl/trich/tadd_trich.v`
  (das RTL selbst enthält keinen Mehr-Trit-Addierer).
- **Referenz (†):** unabhängige Zellen in Arithmetik- und Tabellenstil (`rtl/tfa.v`, `rtl/tfa_tbl.v`) und Kodierungsvarianten.
- **Neu in v0.3 – Dual-Carry-Chain-Addierer** `rtl/tadd_2cc.v`: ternärer Übertrag auf zwei binäre
  Hardware-Carry-Chains abgebildet (Beweis in `lean/`, Witness-Check, exhaustive Simulation, Silizium-Selbsttest).

Kodierung überall: Trit `t[1:0] = {neg, pos}` → `+1 = 01`, `0 = 00`, `-1 = 10`, `11 = reserviert`
(gleiche Bitmuster wie die Negabit/Posibit-Kodierung bei Parhami & McKeown 2013).

## Inhalt

| Pfad | Inhalt |
|------|--------|
| `lean/` | **Lean-4-Beweise ohne `sorry`** (nur Core, keine Mathlib): Volladdierer, relationaler Ripple-Satz, Dual-Chain-Satz; `lake build`; CI-Workflow; `check/omega_steps_z3.py` prüft die Rechenschritte unabhängig mit z3 |
| `rtl/trich/ternary_alu.v`, `tadd_trich.v` | deine Zelle (unverändert) und die Kette; `-DFORMAL` legt den Carry-Vektor als Witness offen, `-DMISWIRE_DEMO` baut die Negativkontrolle |
| `rtl/tadd_2cc.v` | Dual-Carry-Chain-Addierer (`-DFORMAL`: Witness, `-DMISWIRE_DEMO`: Kontrolle) |
| `rtl/tfa.v`, `tfa_tbl.v`, `tadd.v` | Referenzzellen und Referenzkette |
| `rtl/tfa_oh.v`, `tfa_ob.v`, `tfa_ohc.v` | Kodierungsvergleich: One-Hot, Offset-Binär, One-Hot über 2B1T |
| `rtl/badd.v`, `rtl/bench.v` | Binär-Baselines; Register-zu-Register-Wrapper für Timing |
| `formal/` | Zell-, Ops-, Witness-, Mutanten- und Miswire-Prüfungen (SymbiYosys) |
| `formal/trich_top/` | k-Induktion über dein **gesamtes `top.v`**: nie reservierter Code in Operandenregistern (nach Patch PASS, vorher FAIL) |
| `patches/trich-fixes-F1-F4.patch` | Fix für F1–F4 gegen dein Repo (`git apply`), mit Go-Tests |
| `sim/` | exhaustive 3^19-Simulation (Verilator), Smoke-Tests |
| `synth/lut4_only.v` | Techmap LUT1–3 → LUT4 (Gegenprobe zum nextpnr-Timingfehler) |
| `scripts/sdf_sta.py` | **eigene STA über das von nextpnr geschriebene SDF** (vollständige Pfadabdeckung) |
| `scripts/sweep2.sh`, `timing_table.py` | Skalierung n = 3…18, 7 Varianten, 3 Seeds; Tabellen aus gespeicherten SDFs neu rechnen |
| `scripts/scale_witness.sh`, `scale_z3.sh` | Solverzeit kompositionell bzw. monolithisch |
| `bist/` | **On-Chip-Selbsttest** (alle 3^19 Vektoren am PLL-Takt), 6 fertige Bitstreams in `bist/quickstart/`, Sweep-Skripte → eigenes README |
| `gowin/` | Vendor-STA mit Gowin EDA (Skript, hier nicht ausführbar) |
| `go/` | Go-Tests für F3/F4 |
| `results/` | alle Rohdaten (CSV, Logs, JSON); `results/sta_debug/` = Minimalbeispiele zum nextpnr-Timingfehler |

## Befehle

```bash
# Tools: pip install yowasp-yosys yowasp-nextpnr-himbaechel-gowin z3-solver apycula pyserial
#        apt install verilator iverilog ; Lean: elan (siehe lean/README.md)
# sby erwartet "yosys" und "yosys-smtbmc" im PATH -> bei YoWASP kleine Wrapper-Skripte anlegen

cd lean && lake build && cd ..                        # Beweise (Sekunden)

cd formal
sby -f trich_alu.sby spec                             # PASS: alle 7 Ops deiner Zelle
sby -f trich_alu.sby xor_vs_go                        # FAIL (gewollt, vor Patch): a=+1, b=-1
sby -f w_miswire_2cc.sby                              # FAIL (gewollt): Kontrolle Dual-Chain
cd trich_top && sby -f top_invariant.sby && cd ../..  # PASS nach Patch

./scripts/scale_witness.sh dual_cc 300 "rtl/tadd_2cc.v" 3 6 9 12 18

./scripts/sweep2.sh                                   # ca. 40 min auf 2 Kernen
python3 scripts/timing_table.py results/sweep2        # Tabelle aus den SDFs neu rechnen

python3 scripts/sdf_sta.py design.sdf --clock clk_t routed.json --top 5     # STA für eigenes Design
```

## Timing: wichtigste Lektion dieser Fassung

nextpnr-himbaechel-gowin (0.11.1) hat **keine Timing-Bögen für LUT1/LUT2/LUT3** und für die nach dem
Platzieren eingefügten Durchreich-LUT4s (`create_passthrough_luts`). Pfade über diese Zellen fehlen in
der STA: Die gemeldete Fmax ist zu hoch oder fehlt ganz („No Fmax available“).
`scripts/sdf_sta.py` rechnet über das SDF mit allen Pfaden; für LUT1–3 setzt es den LUT4-Bogen desselben
physischen Pins ein (Varianten `--lutk min|max` als Schranke). Gegenprobe: Auf den 57 kritischen Pfaden,
die nextpnr selbst meldet, liefert es dieselbe Verzögerung (0 ps Abweichung).
Minimalbeispiele: `results/sta_debug/lutk.v` (1 LUT1/2/3 zwischen zwei FFs → keine Fmax) und `mini.v`.
→ Lohnt sich als Issue bei YosysHQ/nextpnr (Minimalbeispiel liegt bei).

## Fallstricke

- YoWASP-Yosys darf nur unterhalb des Arbeitsverzeichnisses schreiben (WASI-Sandbox).
- `gowin_pll` will den Gerätenamen `"GW1NR-9 C6/I5"`, nicht `GW1NR-9C`.
- In `.cst`-Dateien nur ein `IO_LOC` pro Zeile.
- Der Wrapper beeinflusst die Fmax flacher Designs; alle Zahlen im Paper stammen aus `rtl/bench.v`.

## Toolversionen

Yosys 0.71 (YoWASP), nextpnr-himbaechel-gowin 0.11.1.0.post826, SymbiYosys (YoWASP) + z3 5.4.1,
Verilator 5.020, Icarus Verilog 12.0, Go 1.26.3, Lean 4.36.0 (über `lean-toolchain`; hier nicht
installierbar, siehe Paper-Anhang). VM mit 2 Kernen.
