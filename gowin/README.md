# Vendor-STA mit Gowin EDA

```bash
export GW_SH=/opt/gowin/IDE/bin/gw_sh      # Pfad anpassen
./run_gowin_sta.sh                          # alle Varianten, n = 3 6 9 12 18
./run_gowin_sta.sh dual_cc 9                # ein Punkt
```

- Gleicher Register-zu-Register-Wrapper (`rtl/bench.v`) wie im Open-Source-Flow, Breite über `config.v`.
- SDC fordert absichtlich 300 MHz an: Das Timing schlägt fehl, und der Report (`impl/pnr/bench.tr`) zeigt die erreichbare Frequenz.
- `gowin_fmax.csv` enthält die erste Zeile mit „MHz“ aus dem Report; im Zweifel den Abschnitt „Max Frequency Summary“ im `.tr` lesen und den Wert von Hand übernehmen.
- Gowin-Synthese ist nicht Yosys: Die LUT-Zahlen unterscheiden sich; für das Paper beide Spalten getrennt angeben.
