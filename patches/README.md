# Fix-Patch F1–F4 für Ternary-trich- (Commit 8b8e737)

```bash
cd Ternary-trich-
git apply --check trich-fixes-F1-F4.patch && git apply trich-fixes-F1-F4.patch
cd core && go test -v .          # 3 Tests, alle PASS
```

| Befund | Datei | Änderung | Nachweis |
|---|---|---|---|
| F4 | `core/algerba.go` | `CalculateCarry` aus `s + 3c' = a + b + c` statt Majority-Logik | `TestFullAdderAll27Cases` (alle 27 Fälle; schlägt auf dem alten Code 10× fehl) |
| F3 | `core/gates.go` | `TernaryXOR` = balancierter Rest von \|a−b\| wie `fn_xor` im RTL | `TestXORMatchesHardware` (alle 9 Fälle) |
| F1/F2 | `hw/.../top.v` | `rx_trit`: `2'b11 → 2'b00` an der UART-Grenze; Index-Prüfung `< 9` | k-Induktion (`ref/formal/trich_top`), Gegenbeispiel auf altem Code |

Der gepatchte Entwurf synthetisiert, platziert und packt mit Yosys/nextpnr/gowin_pack wie bisher.
Vollständige STA (sdf_sta.py) des gesamten Designs: 25,98 MHz im `clk_pix`-Takt bei 25,2 MHz Soll –
nur ~3 % Reserve (nextpnr meldet 50,9 MHz, übersieht aber LUT1–3-Pfade).
Nicht geändert: MUL (op 6) ist über die ASCII-Steuerung weiterhin nicht erreichbar (Taste „o“ zählt nur bis 5).
