# On-Chip-Selbsttest (BIST): alle 3^19 Eingaben am PLL-Takt

Prüft den 9-Trit-Addierer **auf einem Tang Nano 9K**: Ein Zähler erzeugt jede gültige Eingabe
`(a, b, c0)` genau einmal pro Lauf (3^19 = 1 162 261 467 Vektoren), der Prüfer vergleicht jedes
Ergebnis mit `A + B + C − 3^9` aus binären Schattenzählern. Takt des Prüflings: rPLL (12–148 MHz).
Bericht nach jedem Lauf über die USB-UART (115 200 Bd, 8N1), Läufe wiederholen sich endlos.

```
Zähler (2B1T, 19 Trits) ─► Eingangsreg. ─► DUT ─► Ausgangsreg. ─► Decoder val(s)+3^9·tv(c9) ─┐
     └─ lockstep ─► Schattenzähler A,B,C ─► A+B+C−3^9 (pipelined) ──────────────────► Vergleich ─► Fehlerzähler, First-Fail ─► UART
```

**Ping-Pong-Kontrolle (`-DPINGPONG`):** zwei DUT-Kopien, jede bekommt zwei Taktperioden; Zähler,
Decoder und Prüfer laufen weiter mit vollem Takt. Fällt *single* bei f aus, *ping-pong* bei f aber
nicht, liegt der Fehler im DUT-Pfad – nicht im Prüfer.

## Bericht

```
TB d=2 m=0 f=0186A0 r=0003 v=4546B3DB e=00000000 i=FFFFFFFF s=1 n=9 ##
```

| Feld | Bedeutung |
|---|---|
| `d` | DUT: 1 = TRICH-1-Zellkette, 2 = Dual-Carry-Chain, 3 = Tabellenstil, 7 = Mutant (nur Simulation) |
| `m` | 0 = single, 1 = ping-pong |
| `f` | Testtakt in kHz, hex (`0186A0` = 100 000 kHz) |
| `r` | Laufnummer |
| `v` | geprüfte Vektoren, muss `4546B3DB` = 3^19 sein |
| `e` | Anzahl Fehlvergleiche |
| `i` | erster Fehler `{C[31:30], A[29:15], B[14:0]}` → `a = A−9841`, `b = B−9841`, `c0 = C−1`; `FFFFFFFF` = keiner |
| `s` | 1 = Lauf vollständig und fehlerfrei |

LEDs (aktiv low): 0 PLL-Lock · 1 Testtakt lebt (blinkt) · 2 erster Bericht da · 3 letzter Lauf PASS ·
4 letzter Lauf FAIL · 5 irgendein Lauf seit Konfiguration FAIL.

## Schnellstart (6 fertige Gowin-EDA-Bitstreams, nur SRAM – nichts wird geflasht)

Open-Flow-Builds (Yosys + nextpnr-himbaechel + Apicula), die den Addierer auf ALU-Zellen abbilden,
rechnen auf dem Silizium falsch. Mit `synth_gowin -noalu` (`results/bist_diag_noalu.csv`) oder mit
Gowin EDA gebaut (`results/bist_diag_gowin.csv`) laufen dieselben Designs fehlerfrei.

```bash
cd bist
xz -dk quickstart/*.fs.xz
openFPGALoader -b tangnano9k quickstart/dual_cc_single_f67.fs   # einzeln testen
pip install pyserial
python3 bist_sweep.py --port /dev/ttyUSB1 --bitdir quickstart --runs 2 --room-temp 22C
#   -> ../results/bist_silicon.csv (eine Zeile pro Lauf)
```

Gemessen auf einem Board (`results/bist_silicon_gowin.csv`, Raumtemperatur ca. 20 °C, nicht geregelt, je 2 Läufe à 3^19 = 1 162 261 467 Vektoren).
Gowin-STA-Fmax = Spalte `gowin_fmax_testclk_mhz` in `out_gowin/builds_gowin.csv`.

| Bitstream (`quickstart/`) | DUT | f_test | Gowin-STA-Fmax | Fehler Lauf 1 / 2 | Ergebnis |
|---|---|---|---|---|---|
| `trich_single_f12` | TRICH-1-Kette | 12,000 MHz | 29,777 MHz | 0 / 0 | PASS |
| `trich_single_f34` | TRICH-1-Kette | 33,750 MHz | 28,247 MHz | 0 / 0 | PASS (höchster fehlerfreier Punkt) |
| `dual_cc_single_f27` | Dual-Carry-Chain | 27,000 MHz | 48,250 MHz | 0 / 0 | PASS |
| `dual_cc_single_f67` | Dual-Carry-Chain | 67,500 MHz | 56,305 MHz | 0 / 0 | PASS (höchster fehlerfreier Punkt) |
| `ter_tbl_single_f27` | Tabellenstil | 27,000 MHz | 44,593 MHz | 0 / 0 | PASS |
| `ter_tbl_single_f67` | Tabellenstil | 67,500 MHz | 58,174 MHz | 0 / 0 | PASS (höchster fehlerfreier Punkt) |

Nächster Sweep-Punkt mit Fehlern (single): TRICH-1 bei 37,8 MHz, Dual-Carry-Chain und Tabellenstil bei 75,0 MHz.

Die Spalte `room_temp` in den CSVs ist ein geschätzter, kein gemessener Wert.

### `openflow_evidence/` – Belege für den Open-Flow-Fehler

Open-Flow-Builds (`synth_gowin -nodsp`, mit ALU-Zellen), gemessen in `results/bist_silicon.csv`
(Raumtemperatur nicht gemessen, je 2 Läufe). STA = `scripts/sdf_sta.py` auf dem gerouteten SDF
(Max-Corner), Spalte `sta_fmax_testclk_mhz` in `out/builds.csv`.

| Bitstream (`openflow_evidence/`) | f_test | STA-Fmax (SDF) | Vektoren | Fehler Lauf 1 / 2 | Ergebnis |
|---|---|---|---|---|---|
| `trich_single_f12` | 12,000 MHz | 16,48 MHz | 1 162 261 467 | 1 033 121 304 / 1 033 121 304 | FAIL |
| `trich_single_f27` | 27,000 MHz | 16,72 MHz | 1 162 261 467 | 1 033 635 295 / 1 033 633 218 | FAIL |
| `dual_cc_single_f54` | 54,000 MHz | 65,14 MHz | 1 162 261 467 | 774 840 978 / 774 840 978 | FAIL |
| `dual_cc_single_f100` | 100,286 MHz | 63,03 MHz | 1 162 261 467 | 851 856 190 / 852 034 935 | FAIL |
| `dual_cc_pingpong_f100` | 100,286 MHz | 61,22 MHz | 1 162 261 467 | 776 096 428 / 775 898 693 | FAIL |
| `dual_cc_single_f148` | 148,500 MHz | 59,08 MHz | 1 162 261 468 | 1 162 232 230 / 1 162 232 290 | FAIL |

nextpnr meldet für dieselben Bitstreams 101–141 MHz (Spalte `nextpnr_fmax_testclk` in `out/builds.csv`),
weil es Pfade über LUT1–LUT3 und Durchreich-LUTs nicht sieht (Paper, Abschn. „Timing analysis“).

Laufzeit pro Lauf = 3^19 / f: 96,9 s bei 12 MHz · 43,0 s bei 27 MHz · 21,5 s bei 54 MHz ·
11,6 s bei 100 MHz · 7,8 s bei 148,5 MHz.

## Voller Sweep (21 Frequenzen × 3 DUTs × single/ping-pong = 126 Bitstreams)

```bash
pip install apycula                     # gowin_pll, gowin_pack
YOSYS=yosys NEXTPNR=nextpnr-himbaechel PACK=gowin_pack ./sweep_build.sh   # 2–4 h
python3 bist_sweep.py --port /dev/ttyUSB1 --bitdir out --runs 3 --room-temp 22C
```

Auswertung: Fehler pro Lauf über f, je DUT und Modus. Die Fehler-Einsatzfrequenz von *single*
ist die Silizium-Fmax dieses einen Chips; ihr Verhältnis zur STA-Fmax ist die Reserve des Modells.

## Grenzen des Prüfers

- STA des Prüfers (`checker_f100`, DUT durch Register ersetzt, `-DNO_BIST_DUT`): 107,5 MHz, begrenzt
  durch den Restart-Pfad `rst → ffi/SET` (wirkt nur zwischen Läufen); ohne ihn 114,9 MHz.
  Ergebnisse über ~107 MHz nur zusammen mit der Ping-Pong-Kontrolle bei derselben Frequenz deuten.
- `checker_f100` ist **nur** für die STA gebaut; auf dem Board meldet er Fehler (Durchreichen statt Addieren).
- Ein Board, Raumtemperatur ohne Regelung: Ergebnis gilt für diesen Chip, nicht für die Serie.

## Verifikation des Selbsttests (Verilator, volle 3^19-Läufe)

| DUT | Bericht | Laufzeit Sim. |
|---|---|---|
| TRICH-1-Kette, single | `v=4546B3DB e=00000000 s=1` | 173 s |
| Dual-Carry-Chain, single | `v=4546B3DB e=00000000 s=1` | 229 s |
| Dual-Carry-Chain, ping-pong | `v=4546B3DB e=00000000 s=1` | 410 s |
| Mutant (1 falscher Tabelleneintrag) | `e=3E0F7606` = 1 041 200 646 Fehler, `s=0` | 239 s |

Die Mutanten-Fehlerzahl ist **identisch** mit der unabhängigen exhaustiven Simulation
(`results/exhaustive_mutant_n9.txt`): Zähler, Decoder und Vergleich zählen jeden Fehler genau einmal.
Rohdaten: `results/bist_sim_*.txt`.

```bash
# Simulation selbst wiederholen (Beispiel Dual-Carry-Chain)
verilator --cc --exe --build -O3 -Wno-fatal -DSIM -DDUT_ID=2 --top-module bist_top -Mdir obj \
  bist_top.v uart_tx.v ../rtl/tadd_2cc.v tb_bist.cpp && ./obj/Vbist_top
```
