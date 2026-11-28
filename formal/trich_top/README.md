# Formale Invariante für TRICH-1 `top.v` (Befunde F1/F2)

Nach `git apply trich-fixes-F1-F4.patch` enthält `top.v` einen `ifdef FORMAL`-Block:
Nach einem Reset hält kein ALU-Operandenregister und kein Trit von `reg_trits` jemals den
reservierten Code `2'b11`, egal welche Bytes über die UART kommen.

```bash
mkdir -p formal && cp -r trich_top formal/      # im Wurzelverzeichnis von Ternary-trich-
cd formal/trich_top && sby -f top_invariant.sby  # erwartet: PASS (basecase + induction)
```

- `stubs_formal.v`: `uart_rx`, `video_gen`, `tmds_encoder`, `dvi_transmitter` mit freien Ausgängen (`$anyseq`) – die UART darf also *jedes* Byte liefern.
- `gowin_rpll_formal.v`: PLL als Draht (Pixeltakt = Eingangstakt, immer gelockt).
- Gegenprobe: Derselbe Block an das *ungepatchte* `top.v` gehängt → `mode bmc` findet in wenigen Schritten ein Gegenbeispiel.
