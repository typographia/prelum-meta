# 16 — Compatibility gaps, and the TODO that closes them

This is the compatibility audit against `tex.web`, e-TeX, pdfTeX, XeTeX and
LuaTeX, taken at the union commit that the split repositories carry (the
merge of `master` and the old development line).  Every number below was
measured on 2026-12-05 in `/home/nzinfo/prelum-project`; the commands are
given so each claim can be re-run.

The short answer is **no**: the TeX core is close, the LaTeX kernel and the
pgf corpus are strong, and the XeTeX personality is usable; pdfTeX's PDF
half, LuaTeX, the wider LaTeX ecosystem, images, annotations and the
project's own incrementality goal are not there yet.  Section 1 is the
per-layer verdict, section 3 is the TODO, section 4 is the order to do it
in, and section 5 is the verification harness each item must pass.

---

## 1. Verdict, layer by layer

### 1.1 What is measured today

| measure | value | command / artifact |
|---|---|---|
| workspace tests | **1873 pass, 0 fail** (163 binaries) | `cargo test --manifest-path prelum/Cargo.toml` |
| specifications / obligations | **81 specs, 1354 obligations** | `allium plan spec/*.allium` summed |
| vector gate (DVI vs SVG) | **2355 / 2355 pass, 0 fail, 0 skip**, worst 0.07 sp (two passes: the LuaTeX blocks settle on the second) | `tools/pgf-vectors.py` |
| xetex sweep | **2355 / 2355 compile, 2351 with content**, 1993 s; the four blanks (`dv-stylesheets/001`, `tikz-arrows/004`, `006`, `tikz-pics/018`) are blank under pdftex too | `tools/pgf-sweep.py` |
| pixel gate (ours vs dvisvgm) | **2353 pass, 1 fail, 1 skip**, re-run at this tip; the fail and skip are the known `library-shadings/009` and `library-patterns/001` | `tools/pgf-pixels.py` |
| T3 (xetex vs xelatex) | **44 pass, 0 fail, 2 known, 4 skipped**, 280 s; a stale `latex.fmt` is rebuilt when the engine is newer | `tools/t3-pixels.py` |
| trip complaints agreeing | **72 of 197** (the port records 121 complaints, the reference log 197; the first divergence is still the `\spacefactor` at l.293) | `tools/trip-compare.py` |
| trip trace lines | 1291 of 1980, first 377 identical | `docs/notes/trip.md` |
| primitives: `tex.web` | **322 / 322 by name** | `tools/check-primitives.py` |
| primitives: e-TeX | 67 / 72 by name (5 missing) | same |
| primitives: pdfTeX | 423 / 546 by name (123 missing) | same |
| primitives: LuaTeX | 25 / 173 by name (148 missing; extraction incomplete, see J1) | same + `luatexdir/tex/commands.c` |
| primitives: XeTeX | 489 / 494 by name; 10 answer Unsupported (`docs/14` §5) | same |
| DVI byte gate | 24 `article` documents command-for-command with pdflatex | `crates/prelum-cli/tests/article.rs` |
| plain byte gate | **22 documents command-for-command against pdftex**, including a display with limits, `\lastlinefit`, a hyphenated kerning pair, an `\emergencystretch` paragraph with a forced break, a `\chardef` paragraph start, a reconstituted ligature word, a `\tt` hyphen, `\pdfprimitive`, a mark with `\vadjust`, `\halign`, `\valign` (also after a `\halign` with a nonzero tabskip), an insertion, \cleaders/\xleaders with \vcenter and the math styles, `\span`/`\omit` with a two-row `\valign`, an e-TeX saved page discard and split discard, and an inner `\lastbox`; further tests compare a refused page `\lastbox` (both engines exit 1) and a dumped `\savinghyphcodes` format on both engines | `crates/prelum-cli/tests/plain.rs` |
| PDF output | **absent** (`-T svg`/`dvi`/`xdv` only) | `crates/prelum-cli/src/main.rs` |
| incrementality | **designed, not implemented** (`docs/01`, `docs/08` C2) | no `comemo` in `Cargo.lock` |

All three gates were re-run on the engine that carries the work below
(2026-12-06): vector **2355/2355**, worst **0.07 sp**; pixels **2353
pass / 1 fail / 1 skip** (the same known blocks); T3 **44 pass / 2 known
/ 4 skip** in 335 s.  CI runs the workspace tests and the plain byte gate
in about three minutes.

Since the first audit, the primitive checker covers all five engines and
one batch of e-TeX primitives landed:

| item | change | evidence |
|---|---|---|
| J1 | the checker reads `xetex.web` and `luatexdir/tex/commands.c`, understands the XeTeX alias table, and groups the baseline by engine; 274 known gaps | `tools/check-primitives.py` |
| A5 (part) | `\parshapedimen`, `\parshapeindent`, `\parshapelength`, `\currentiflevel`, verified against pdftex's transcript | prelum-expand `8299789` |
| A6 (part) | `\gluetomu`, `\mutoglue`, with the unit-mix report | prelum-expand `8299789` |
| A5 (part) | `\clubpenalties`, `\widowpenalties`, `\interlinepenalties`, `\displaywidowpenalties`: stored, read by index, group-restored, and used by the interline penalty insertion | prelum-expand `2d5e1fe` |
| J3 (part) | a plain-TeX byte gate: `plain.fmt` is dumped from the installed `plain.tex` and five documents (hello, paragraph, glue, items, `\vsplit`) match pdftex command for command | prelum-cli `a1dc0a4` |
| A5 (part) | `\showifs` lists the open conditionals with level, command, `\unless`, `\else` and entry line | prelum-expand `03c5deb` |
| A6 (part) | `\suppressfontnotfounderror` (xetex) silences a missing font; `\ignoreprimitiveerror` (pdftex) is stored for `\primitive` | prelum-expand `6bf1c23` |
| A9 | `limit_box` packs a shifted operator body once more, so a displayed sum stands on the axis; the plain math document joins the byte gate | prelum-math `a39ea9c` |
| A5 (part) | `\pdfsetrandomseed`/`\setrandomseed`, `\pdfuniformdeviate`/`\uniformdeviate`, `\pdfnormaldeviate`/`\normaldeviate`: the reference sequences for a pinned seed | prelum-expand `4e27e21` |
| A5 (part) | `\pdfelapsedtime`/`\elapsedtime` and the reset primitives | prelum-expand `8842764` |
| A5 (part) | `\lastlinefit`: the active-node shortfall/glue are carried through the pass, the final line's badness uses `fract`, and the parfillskip is widened by `active_short - active_glue`; the new plain document matches pdftex | prelum-par/prelum-expand (this change) |
| A5 (part) | glue setting rounds as TeX does: `glue_set` is a `real` and `cur_g = round(glue_set*cur_glue)` in double precision, not an exact rational; 90 randomized paragraphs that differed by 1 sp now match `dvitype` command for command | prelum-box (this change) |
| A5 (part) | a hyphen point across an inter-letter kern (cmr10 `n-t`) gets one discretionary placed before the kern, so the break line carries no kern and the kern is pruned from the next line; the `hyphenkern` plain document matches pdftex | prelum-par (this change) |
| A7 (part) | the per-character font integers (`\efcode`, `\lpcode`, ...) join the format dump; layout version 10 added them (11 carries the saved hyphenation codes) | prelum-format (this change) |
| A4 (part) | `\TeXXeTstate` is an integer and `\predisplaydirection` reads 0; `\creationdate` (XeTeX) reports the fixed date | prelum-expand (this change) |
| A6 (part) | `\primitive`/`\pdfprimitive` run the primitive meaning of a name through expansion, execution and the internal-value scanner, so expl3's probes work | prelum-expand/prelum-macros (this change) |
| A8 (part) | `fin_align` hands the enclosing list the last row's depth, so `\prevdepth` after a `\halign` matches pdftex | prelum-expand (this change) |
| A8 (part) | the alignment prototype includes the tabskip before the first column, so a `\valign`'s column height (and its box after a `\halign`) matches pdftex | prelum-expand (this change) |
| A7 (part) | `\leftmarginkern`/`\rightmarginkern` exist for pdfTeX, XeTeX and LuaTeX: 0pt for an hbox until protrusion, pdfTeX's `marginkern` error (and nothing inserted) for a void or non-hbox | prelum-expand (this change) |
| A1 (part) | a hyphenated word is reconstituted from the lig/kern cut the point sits in, so the unbroken word keeps its ligatures (`office` is `o`+`ffi`+`c`+`e`); the hyphen comes from the word's own font; the fuzz corpus falls from 42 to 2 of 100 documents | prelum-par/prelum-expand (this change) |
| A1 (part) | a `\chardef` character at the start of a paragraph starts it, as a character token does (tex.web:21100): `{\ss strasse}` lost its first glyph | prelum-expand (this change) |
| A1 (part) | the breaker's artificial-demerits rule now fires for the last surviving active node, as TeX's dynamic `prev_r=active`/`link(r)=last_active` test does; a final pass with `\emergencystretch` no longer loses a forced break and sets one overfull line | prelum-par (this change) |
| A5 (part) | `\pdffilemoddate`/`\filemoddate` print local time as `D:YYYYMMDDhhmmss+hh'mm'` | prelum-expand `20cc021` |
| A5 (part) | `\pdffiledump`/`\filedump` and `\pdfmdfivesum`/`\mdfivesum`, with the `file` keyword and the offset/length fields | prelum-expand `f5e7842` |
| A5 (part) | `\showtokens`, `\currentiftype`, `\currentifbranch`; pdfTeX's `\ifpdfabsnum`/`\ifpdfabsdim`, LuaTeX's `\ifabsnum`/`\ifabsdim`, `\ifpdfprimitive`/`\ifprimitive`, `\quitvmode` | prelum-expand `aa40e31` |
| A5 (part) | `\savingvdiscards`, `\pagediscards` and `\splitdiscards`: the page builder and `\vsplit` keep the glue, kerns and penalties they remove from the top of a vertical list, and the two unbox commands splice that list and hand it over (cleared when a page is shipped and at each `\vsplit`); two plain documents and the targeted differential cases match pdftex | prelum-expand/prelum-box (this change) |
| A5 (part) | `\savinghyphcodes`: `\patterns` stores the `\lccode` values in force, they travel in the format dump (layout 11), and the paragraph builder uses them instead of the current ones; the dumped-format gate matches pdftex with and without the switch | prelum-hyphen/prelum-expand/prelum-format (this change) |
| A7 (part) | the nine per-character font integers (`\efcode` … `\tagcode`) are stored and read; two `\font` records of one file share them; a group does not restore them | prelum-expand `f56a1c0` |
| A1 (part) | `\lastbox` on the page refuses with TeX's "I usually can't take things from the current page" (tex.web:20970): the boxes in our level-0 list are the page's, which the command used to pop (the box then re-entered a \baselineskip lower); inside a `\vbox` it still takes the tail, and a non-box tail is void | prelum-expand (this change), plain gate `refused-lastbox` |

The 2 T3 KNOWN blocks are device-space reader limits, not layout errors
(`docs/15` §3): `dv-stylesheets/001` (origin rounding and hinted stems) and
`library-patterns/001` (the readers' AA gamma).  The 4 skips are documents
`xelatex` itself cannot set (graph drawing).

### 1.2 The verdict table

| layer | verdict | evidence | what "compatible" would need |
|---|---|---|---|
| TeX (Knuth) | **close, not certified** | every `tex.web` primitive name; trip runs to the end; DVI byte-identical for 24 article docs; trip complaint sequence only 72/197 | trip 197/197, trip DVI byte-identical, plain.tex byte gate, TeXXeT and the remaining e-TeX rules |
| e-TeX | **partial** | 67/72 names; missing `beginL`/`endL`/`beginR`/`endR` and `\showgroups` | baseline empty; oracle tests against etex/pdftex |
| pdfTeX | **DVI personality strong, PDF absent** | `-T dvi` byte gate; `\pdfsavepos`, `\special`, colour, map/enc; 123 primitives missing, nearly all of them the PDF backend | M8 PDF writer + the `\pdf*` family + images/links/annotations |
| XeTeX | **partial, usable** | T3 44/50; LaTeX loads; `pdf:` specials draw TikZ; 10 `\XeTeX*` unsupported; interchartoks inert; features dropped | full `\XeTeX*` surface, UAX #14 line breaking, bidi, features, MATH variants, images, XDV parity |
| LuaTeX | **minimal** | only `\directlua` + `tex.print`/`sprint`/`write`; no `node`/`token`/`pdf` libraries, no callbacks, no LuaTeX primitives | the Lua library surface, callbacks, resources, LuaTeX primitives, PDF output |
| LaTeX2e | **kernel + article + pgf; ecosystem untested** | `latex.ltx` loads; 24 article documents byte-identical; 2355 pgf blocks | the l3build suite, a package matrix, class coverage, log parity |
| Outputs | **SVG and DVI in production; XDV written; PDF missing** | gates above; no `-T pdf`; XDV not compared with `xetex` | PDF backend; XDV byte/pipeline gate; image inclusion |
| Project goals | **engine compatibility ahead of product goals** | docs/01 Incrementality, docs/08 C2 | content-addressed memoisation, scene diff/patch, wasm build in CI |

---

## 2. How compatibility is judged

The acceptance contract (`docs/02-acceptance.md`) is:

- **T0** `trip.tex` → DVI byte-identical to `pdftex`.
- **T1a/T1b** 1,516 + 2,873 pgf manual blocks → SVG structural equality
  (page count, viewBox 0.01 pt, per-element geometry 0.05 pt).
- **T2/T4** sampled blocks and the pgf libraries → pixel equality
  (≤ 0.05 % differing pixels, ink in the same place).
- **T3** 50 `article`/`beamer` + TikZ documents → pixel equality against
  `xelatex`.
- byte gates: `trip.tex`, `plain.tex`, `latex.ltx` format, `article` → DVI.

A release is blocked by any T2–T4 failure that is not a filed reference
defect.  The T3 KNOWN rule (`docs/02`) is the only exception, and it never
counts as a pass.

Verification assets already in the tree:

| asset | what it proves |
|---|---|
| `tools/check-primitives.py` + `primitives.baseline` | name coverage against tex/etex/pdftex; baseline only shrinks |
| `tools/check-obligations.py` + 81 Allium specs / 1354 obligations | every rule has a test |
| `tools/trip-compare.py` | the complaint sequence against `trip.log` |
| `tools/refgate` | runs `pdftex`, `dvitype`, `tangle` and reads their output |
| `prelum-webmap` | hashes every `tex.web:N` citation |
| `tools/pgf-vectors.py`, `pgf-pixels.py`, `t3-pixels.py` | T1/T2/T4 and T3 |
| `tools/quick-gate.sh` | the fast loop (tests + trip + a chapter of vectors) |
| `crates/prelum-cli/tests/article.rs` | the DVI byte gate |
| `tools/check-layers.py`, `check-refspec.py` | architecture and spec-to-reference links |

**The gaps in the verification itself are items J1–J14 in section 3.**  A
compatibility claim that cannot be re-run is not part of this document.

---

## 3. The TODO

Priorities: **P0** blocks the TeX-compatible claim or the product; **P1**
needed for the named engine's compatibility; **P2** ecosystem and product;
**P3** hardening.  Sizes: S ≤ 1 week, M ≤ 3 weeks, L ≤ 2 months, XL > 2
months, assuming one full-time engineer.

### A. Core TeX and e-TeX

| id | item | pri | size | state / gap | verify |
|---|---|---|---|---|---|
| A1 | **trip transcript parity** | P0 | L | runs to the end, but 72/197 complaints agree; 92 `!` lines vs 182. The frontier is the output-routine order and diagnostic wording (`docs/notes/trip.md` l.298 onward) | `tools/trip-compare.py --expect 197`; every step lands with a note in `docs/notes/trip.md` |
| A2 | **T0 DVI byte gate** | P0 | M | `trip.tex` DVI is not compared with the reference; the format test only compares the transcript, and triptrap ships `trip.log` but not `trip.dvi` | run the pinned TeX Live `tex` on `triptrap/trip.tex` per `triptrap/README`, then compare the DVI with the differences `tripman.tex` allows (`y*`/`down*` and glue ratios), or compare via `dvitype`; add to `quick-gate.sh` |
| A3 | **plain.tex and format gates** | P0 | S–M | acceptance lists `plain.tex` → DVI byte-identical and `latex.ltx` `\show` output identical; no test found | `crates/prelum-cli/tests/plain.rs`; format `\show` dump diff |
| A4 | **TeX-XeT / bidi primitives** | P1 | L | `\TeXXeTstate` stores the switch and `\predisplaydirection` reads 0 (left to right) (2026-12-06); `beginL`, `endL`, `beginR`, `endR` still missing: they insert direction nodes whose shipping is the layout half of XeTeX's bidi | extended `check-primitives.py`; RTL/`bidi` package corpus against xelatex |
| A5 | **e-TeX penalty and tracing extras** | P1 | M | `\showgroups` is the only remaining name; `\savinghyphcodes` (with the saved-code trie in the format dump, layout version 11), `\savingvdiscards`, `\pagediscards`/`\splitdiscards`, `\parshape*`, `\currentiflevel`/`type`/`branch`, `\showtokens`, `\lastlinefit` and the four penalty arrays are done (2026-12-05/06).  The display-widow array is stored but every line takes the text widow array: the line record does not flag a display-ending line yet. | name baseline empty; targeted tests against etex/pdftex (`\showifs` transcripts) |
| A9 | **display math limits** | P1 | L | **done 2026-12-05**: the limits construct must clean the operator's shifted box a second time (tex.web:14192-14195); the plain `$$\sum$$` and `$$\sum_{i=1}^n i = {n(n+1)\over2}$$` documents are command-identical to pdftex | `a_display_with_limits_sets_the_same_page_as_pdftex` (no longer ignored) |
| A10 | **hyphenation reconstitution with ligatures and kerns** | P1 | M | **done 2026-12-06**: the breaker splits a word into the lig/kern cuts of `reconstitute` and builds each discretionary with pre/post/replace from the cut, so an unbroken ligature word is unchanged and a break drops exactly the cut and the kern across the point; the hyphen is the word font's.  The fuzz corpus falls from 42 to 2 of 100 documents; the two left are tracked under A11. | `tools/paragraph-fuzz.py`; the `reconstitute`, `chardef` and `tthyph` plain documents |
| A11 | **artificial-demerits bookkeeping** | P2 | M | seeds 5–11 of `tools/paragraph-fuzz.py` leave a few documents where the final pass's artificial demerits keep a different active node than pdftex, so an earlier break differs.  Three minimal cases: `\hsize=105pt \hyphenpenalty=10000` + `omicron supercalifragilistic` (pdftex records only the par break, `b=* t=0 -> @@0`); `\hsize=165pt \parindent=0pt \leftskip=1em` + `eight sigma the pi epsilon eta difficult five {\it italic} dog eight \kern1pt pi epsilon {\tt typewriter}\break` (the forced break with leftskip; without either the `\break` or the leftskip it matches); and `\hsize=75pt \parindent=1em \pretolerance=-1 lazy two \kern1pt supercalifragilistic iota alpha four zeta phi brown\par`, where pdftex rejects every break in the second pass (tolerance 200) and ships two overfull lines (52.6pt and 7.5pt) while the port finds a hyphenated three-line solution -- without the `\kern1pt` the document matches, so the feasibility test around an explicit kern differs.  Both need TeX's dynamic `prev_r=active`/`link(r)=last_active` test over the line-number-ordered active list, not a per-breakpoint approximation | `tools/paragraph-fuzz.py 5 100` (2), `9 80` (3), `11 80` (1), and seeds 12–16, 80 each: 6, 1, 2, 3, 3 — the same three families (parshape/hangindent, forced `\break`, `\tt`/`\ss` with `\xspaceskip`) |
| A12 | **`\valign` after `\halign`** | P2 | S | **done 2026-12-06**: two causes.  `fin_align` now hands the enclosing list the last row's depth (tex.web:15992), so `\showthe\prevdepth` matches pdftex; and the alignment prototype now includes the tabskip before the first column (tex.web:15814), which the `\valign` column height measures against -- without it every column was one tabskip short.  The combined `\tabskip=1em \halign{...}\vskip3pt\valign{...}` document is command-identical | the plain gate's `valign-tabskip` document; `dvitype` on the combined document |
| A13 | **`\looseness`** | P2 | M | the parameter is stored and reset at `\par` (`interp.rs`), but the breaker ignores it: `\hsize=120pt \tolerance=10000 \looseness=2` over a 20-line word list differs from pdftex at the first line, while 0 and negative values happen to agree.  TeX keys the active nodes by line number when `\looseness<>0` (`easy_line:=max_halfword`, tex.web:16717) and then picks the node whose line count is closest to the requested looseness in its direction, ties by demerits (tex.web:17222); our search keeps one state per break and fitness, so the alternative line counts are gone.  A faithful fix widens the DP to (break, line, fitness) states and ports the selection | `dvitype` on the repro; the paragraph fuzz does not set `\looseness` yet |
| A14 | **`\parshape` and line-number classes** | P1 | M | the search keeps one state per (break, fitness) and uses the **minimum** line number of the paths that reach it; with `\parshape` a break must be reachable through paths with different line counts and widths, as TeX's line-number classes allow (`easy_line`, tex.web:16717).  Repro: seed 9 document 77 of `tools/paragraph-fuzz.py` (`\hsize=90pt \parindent=-1em \leftskip=0pt plus 1em \parshape=2 1em 40pt 10pt 80pt`): both engines' earlier lines agree, then ours keeps `office` whole where pdftex hyphenates `of-fice`; the same text without the `\parshape` matches.  A prototype line-class DP (states keyed by break and line, separate passive history and active set, TeX's looseness selection) was written and **reverted**: it removed the crash on shaped documents but kept the wrong `office` choice, so the cause is in the active-node bookkeeping (deactivation/artificial with several classes), not only the width.  The same machinery is what `\looseness` needs (A13) | `tools/paragraph-fuzz.py 9 80` (3 documents); the text without `\parshape` is command-identical |

`\showgroups` is deferred rather than merely unimplemented.  The context
inside the parentheses is not the lexer's input line: `show_save_groups`
(etex.ch:3519) calls `print_group(true)` and then `@<Show the box context@>`
(etex.ch:3614), which renders the group's `saved(-4)` box context
(`\setbox<n>=`, `\global`, the shift), `saved(-3)/saved(-2)` pack spec and
amount (`to`/`spread`) and `saved(-1)` line number.  Our `Group::Box`
already keeps the `BoxTarget` (register, append with shift, insert,
vadjust), the spec and the kind, so this is not an architectural flaw and
needs no token-provenance layer.  What is missing is (a) the line recorded
when a group is pushed, and (b) TeX's exact save-stack quirks for the
adjusted hbox, align entry, insert and math groups (pdftex prints
`(\insert0{)` for a `\vadjust` body, for instance).  A faithful patch is a
save-stack bookkeeping job around `push_group`, independent of A1's error
context.  `\showifs` does not have that problem and is done.

A9's smallest case was `$$\sum$$` in plain TeX: the reference emitted
`down3 786432`, `right4 14919615`, `down3 -622596`, `setchar88`, while the
port emits `down3 786432`, `right4 14297019`, `setchar88`.  The two
622596-sp differences are the operator's `shift_amount`
(`half(height-depth) - axis_height`, tex.web:14679): cmex10's display
`\sum` is 1.0 pt high and 15.0 pt deep, the axis is 2.5 pt, so the shift is
-9.5 pt.  The port placed the shifted box straight into the limits vlist,
where a shift moves horizontally; `limit_box` now packs a shifted body once
more, which applies the shift inside the box and clears the field, as
`clean_box` does in the reference.  Fixed in prelum-math `a39ea9c`.
| A6 | **e-TeX unit and primitive bridges** | P1 | S–M | **done 2026-12-06**: `\primitive` (XeTeX/LuaTeX) and `\pdfprimitive` (pdfTeX) install the primitive meaning on the next token, and the expander, executor and the internal-value scanner all honour it (TeX's `frozen_primitive`, pdftex web line 6872): an expandable target in `\message`, `A\pdfprimitive\hskip 1em B`, `\count0=\pdfprimitive\year`, a `\let` copy, and a name with no primitive.  The article gate (expl3 probes) stays green; the plain byte gate has a `\pdfprimitive` document.  `\gluetomu`/`\mutoglue` and the primitive tests (`\ifpdfprimitive`, `\ifprimitive`) are done (2026-12-05); `\ignoreprimitiveerror` is stored | `crates/prelum-expand/tests/primitive.rs`; the article gate |
| A7 | **microtype hooks (e-TeX side)** | P2 | M | the nine font integers are stored and read (2026-12-05), and the format dump now carries them (2026-12-06); the protrusion/expansion *behaviour*, `\leftmarginkern`/`\rightmarginkern` now answer 0pt for an hbox (no protrusion exists yet) and report pdfTeX's error for a void or non-hbox register; `\letterspacefont` is missing | microtype package corpus; kerns and protrusion against pdflatex |
| A8 | **diagnostic parity** | P1 | M | wording, order and recovery differ from TeX in the trip transcript; `\showbox` depth/glue forms need the trip oracle | trip 197/197 is the gate; each fix cites `tex.web` |

### B. pdfTeX and PDF (M8)

| id | item | pri | size | state / gap | verify |
|---|---|---|---|---|---|
| B1 | **PDF object layer and page tree** | P0 | L | no `-T pdf`; scene has no PDF writer (`docs/13` sizes it at ~1,050 lines) | new `prelum-pdf` crate; PDF structural gate (J7); the article corpus rasterised in a viewer |
| B2 | **PDF fonts** | P0 | L | Type 1 outlines exist; no PDF embedding/subsetting/ToUnicode; OpenType/CFF emission for the xetex personality | `pdffonts`/`qpdf` on the corpus; glyph coverage and text extraction (`pdftotext`) |
| B3 | **`\pdf*` core primitives** | P0 | L | 127 pdf-named primitives missing: `\pdfximage` family, `\pdfliteral`, `\pdfobj`/`\pdfxform`, destinations/links, outlines, `\pdfinfo`/catalog/page attrs, colour stacks, `\pdfsavepos` exists | extend `check-primitives.py` baseline; per-primitive tests vs pdflatex; qpdf object inspection |
| B4 | **images** | P0 | M | only dvips `PSfile=` reaches the scene (`docs/15` §1.3); no PNG/JPEG/PDF inclusion, no `\includegraphics` under pdftex/xetex | image corpus (J11): raster/vector inclusion compared pixel-for-pixel with pdflatex/xelatex |
| B5 | **annotations, links, outlines, metadata** | P0 | M | no annotation op in the scene (`docs/08` G4); no link/dest/outline primitives | qpdf JSON: /Annots, /Dest, /Outlines, /Info equal to pdflatex's on a test set |
| B6 | **transparency groups and images in `pdf:`** | P1 | M | `/Group` ignored, `/SMask` and `pdf:image` unread, `btrans`/`etrans` untracked (`docs/15` §1.3) | hand-written `\special` tests + TikZ transparency corpus |
| B7 | **compression, versioning, map files** | P2 | S–M | `\pdfcompresslevel`, `\pdfobjcompresslevel`, `\pdfminorversion`/`majorversion`, `\pdfmapfile`/`\pdfmapline`, `\pdftexbanner` missing | qpdf object-stream tests; map-file selection tests |
| B8 | **functional shading parity** | P2 | M | `/ShadingType 1` + `/FunctionType 4` done; `/FunctionType 0` (sampled by PostScript at print time) paints nothing (`docs/15` §1.1) | add a reference for `base-shadings` function-type 0; pixel gate |
| B9 | **`library-shadings/009` placement** | P2 | S–M | picture sits ~11.4 bp off (`docs/15` §1.5), every reader refuses the page | independent reader or a geometry probe; remove the FAIL |

### C. XeTeX

| id | item | pri | size | state / gap | verify |
|---|---|---|---|---|---|
| C1 | **the missing `\XeTeX*` primitives** | P1 | M | six extension ones (`picfile`, `pdffile`, `glyph`, `linebreaklocale`, `inputencoding`, `defaultencoding`) + four math ones answer `Unsupported` (`docs/14` §5) | full primitive matrix under the xetex personality; `\XeTeXglyph`/image tests |
| C2 | **interchartoks and UAX #14** | P1 | L | `\XeTeXinterchartoks` stores the table and inserts nothing; `\XeTeXlinebreaklocale`/`skip`/`penalty` unsupported | Thai/Japanese line-breaking corpus vs xelatex; interchar class tests |
| C3 | **bidi** | P1 | L | depends on A4; no RTL layout tests | `bidi` package documents; visual order with `\beginR`/`\endR` |
| C4 | **font features and variations** | P1 | L | `:mapping=tex-text`, `:script=`, `:language=`, stylistic sets parsed and dropped; the shaper runs default lookups | HarfBuzz parity harness (J12); `fontspec` documents with features |
| C5 | **MATH completeness** | P1 | M | variants and glyph assemblies unread; top-accent and math-kern parsed and unused; family index > 15 reports `Lost::Family` | `unicode-math` corpus; MATH table cases vs xelatex |
| C6 | **native images (XDV)** | P1 | M | no `\XeTeXpicfile`/`\XeTeXpdffile`, no XDV image opcode | image corpus (J11) under xetex; dvipdfmx pipeline (J10) |
| C7 | **XDV parity and the dvipdfmx pipeline** | P1 | S–M | the XDV writer exists and `prelum-dvi` already has `xdv_success_xdvipdfmx_accepts_the_file`; what is missing is parity with `xetex -no-pdf` (glyph ids, offsets, opcodes) and a corpus-level pipeline gate | DVI/XDV comparison with `xetex`'s output; `-T xdv` → dvipdfmx → PDF rasterised |
| C8 | **expanded T3** | P2 | M | 50 documents, article only, 2 known + 4 skip; `beamer` and packages are in `docs/02` but not in the harness | T3 corpus generated from more chapters/classes; known rule stays explicit |

### D. LuaTeX

| id | item | pri | size | state / gap | verify |
|---|---|---|---|---|---|
| D1 | **Lua library surface** | P2 | L | only `tex.print`/`sprint`/`write`; no `node`, `token`, `pdf`, `tex` beyond printing | lualatex corpus using `node`/`token` (J9); output equality |
| D2 | **callbacks** | P2 | L | no engine hooks (`pre_linebreak_filter`, `hpack_filter`, `shipout_filter`, …) | callback corpus; a document that changes a line break from Lua |
| D3 | **LuaTeX primitives** | P2 | XL | 173 primitives in `luatexdir/tex/commands.c`, ~164 missing by name: `\latelua`, `\saveboxresource`/`\useboxresource`, `\attribute`/`\attributedef`, direction, `\cramped*style`, `\automatichyphen*`, … | baseline per engine; oracle tests against luatex |
| D4 | **resources, fontloader, FFI, formats** | P3 | L | none | resource round-trip tests; `luaotfload` subset; format with Lua state |
| D5 | **LuaTeX output** | P3 | XL | depends on B1; no `luatex` personality or PDF target | see B1's gate under a LuaLaTeX corpus |

### E. LaTeX ecosystem

| id | item | pri | size | state / gap | verify |
|---|---|---|---|---|---|
| E1 | **kernel test suite** | P1 | L | `latex.ltx` loads, but the 893 `.lvt` tests in `refs/macros/latex2e/base` are not run | l3build harness (J8), start with `testfiles-1run`, `ltcmd`, `lthooks`, `ltmarks`; compare `.tlg` |
| E2 | **package matrix** | P2 | XL | no systematic coverage.  Dependencies: `graphicx` → B4/C6, `hyperref` → B5, `fontspec`/`unicode-math` → C4/C5, `babel`/`polyglossia` → C2/C3, `microtype` → A7/B? | one document per package, structural/pixel compare to pdflatex/xelatex; grow the matrix in CI |
| E3 | **classes** | P2 | L | `article` and plain only; `book`/`report`/`memoir`/`beamer` untested | class corpus; T3 extension (C8) |
| E4 | **log and warning parity** | P1 | M | trip is the model; LaTeX box/overfull warnings and package diagnostics are not compared | `.log` diff against pdflatex for the article corpus, normalised for paths/dates |
| E5 | **format variants and portability** | P2 | M | engine-keyed formats; portability is an open decision (`docs/08` F10) | format round-trip across engines/versions; explicit failure message |

### F. Outputs and typography

| id | item | pri | size | state / gap | verify |
|---|---|---|---|---|---|
| F1 | **PDF writer** | P0 | — | same as B1; tracked there to keep one gate | — |
| F2 | **DVI byte gate coverage** | P1 | S | 24 article documents (including amsmath and array); no trip/plain (A2/A3), no class/package matrix | extend `article.rs` to the class/package corpus |
| F3 | **font shaping parity** | P1 | M | rustybuzz runs default lookups; no HarfBuzz differential | J12: same glyph ids/positions/advances on a font corpus |
| F4 | **PDF font subsetting/ToUnicode** | P0 | M | part of B2 | `pdffonts`, `pdftotext` round-trip |

### G. Product goals: incrementality, wasm, performance

| id | item | pri | size | state / gap | verify |
|---|---|---|---|---|---|
| G1 | **content-addressed memoisation** | P1 | XL | decided (`docs/08` C2, comemo); no dependency, no API | edit-replay harness (J13): changed paragraph → same output as a full run; work ratio |
| G2 | **scene diff/patch API** | P1 | L | none; the scene is recomputed wholesale | patch application equals a full scene; consumer test (svg/web) |
| G3 | **wasm build and assets** | P2 | M | dependencies are wasm-clean by rule; `prelum-lua` has a stub; CI does not check | `cargo check --target wasm32-unknown-unknown` in CI; a `wasm-bindgen` demo |
| G4 | **performance benchmarks** | P2 | M | no comparison with pdftex/xelatex/luatex | per-block time/memory on the corpus; incremental speedup |
| G5 | **multi-instance / no globals** | P2 | S–M | design claim; no test | two engines in one process/threads; fuzz shared state |

### H. Law, security, robustness

| id | item | pri | size | state / gap | verify |
|---|---|---|---|---|---|
| H1 | **shell escape** | P2 | S | `\shellescape`/`\pdfshellescape` report 0 and never execute (deliberate) | policy test; document the decision |
| H2 | **fuzzing** | P2 | M | none | fuzz lexer, DVI writer/reader, `pdf:` content streams, TFM/OTF readers |
| H3 | **resource limits** | P2 | S–M | the gates cap memory; the library has no limit API | API + tests; a runaway document |
| H4 | **determinism** | P3 | S | clock and random seeds are fixed for the corpus | run twice, byte-compare outputs across the corpus |

### I. Verification infrastructure (do these first; they gate everything else)

| id | item | pri | size | state / gap | verify |
|---|---|---|---|---|---|
| J1 | **primitive checker for all engines** | P0 | M | **done 2026-12-05**: `xetex.web` and `luatexdir/tex/commands.c` are read, the XeTeX alias table counts, the baseline is grouped by engine | `tools/check-primitives.py` |
| J2 | **trip DVI gate** | P0 | M | trip DVI not compared; triptrap ships the log and source but not the DVI (`trap` is MetaFont/MetaPost and not in the checkout) | build the reference DVI with the system `tex` per `triptrap/README`; compare with the `tripman.tex` allowances (or via `dvitype`) |
| J3 | **plain and format gates** | P0 | S | **plain done (2026-12-05)**; trip DVI still open (A2), `latex.ltx` `\show` output open | see A2/A3 |
| J4 | **CI coverage** | P1 | M | **done for the tests (2026-12-05)**: CI installs TeX Live and runs `cargo test --workspace`, including the plain byte gate, in about three minutes; the full vector/pixel gates and T3 run locally.  A four-chapter vector sample was tried and removed: with the runner's older TeX Live it ran over an hour | a T3 job on a TeX Live container; nightly full vectors/pixels/T3 |
| J5 | **xetex sweep tool** | P1 | S | **done 2026-12-06**: `tools/pgf-sweep.py` builds the xetex `latex.fmt`, links the manual's `plots/`/`images/` beside each block, retries a pgf-Lua block with `--lua`, and writes an SVG per block.  Full run at this tip: 2355/2355 compile, 2351 with content, 1993 s; the four blanks are blank under pdftex too | `prelum/tools/pgf-sweep.py` |
| J6 | **T3 harness growth** | P2 | M | 50 article docs | more classes/packages; keep KNOWN ceilings explicit |
| J7 | **PDF oracle** | P0 | M | none | qpdf/poppler/mutool normalisation; object, text and pixel comparison |
| J8 | **LaTeX l3build harness** | P1 | M | none | run selected `.lvt` groups; `.tlg` diffs normalised |
| J9 | **LuaTeX corpus** | P2 | M | none | documents with `node`/callbacks, compared with lualatex |
| J10 | **XDV/dvipdfmx gate** | P1 | S–M | one acceptance test exists; no corpus gate | `xetex -no-pdf` vs ours on the corpus; both through `dvipdfmx` |
| J11 | **image corpus** | P0 | M | none | PNG/JPEG/PDF/SVG images in graphicx/TikZ, pixel compare |
| J12 | **shaping parity** | P1 | M | none | HarfBuzz reference run on a font corpus |
| J13 | **incremental edit-replay** | P1 | M | none | edit one paragraph; compare to a full run; measure work |
| J14 | **fuzz targets** | P2 | M | none | cargo-fuzz, crash-free over a fixed budget |

---

## 4. The order

### M8 — PDF (B1–B5, J7, J11)

Exit: the article corpus (F2) written as PDF; a standard viewer accepts it;
the pixel gate passes against our own SVG rasterisation; annotations, links
and outlines equal pdflatex's on the test set; `\pdf` primitives cover
B3–B5; `\includegraphics` works for PNG/JPEG/PDF.

### M9 — core parity (A1–A6, J1–J3, H4)

Exit: `tools/trip-compare.py --expect 197`; trip and plain DVI byte
gates green; the e-TeX/TeX-XeT baseline is empty; plain and `latex.ltx`
gates green; determinism test green.

### M10 — XeTeX completeness (C1–C7, J5, J10, J12)

Exit: the full 2355-block sweep under `xetex` matches `xelatex`/`dvipdfmx`
on structural/pixel criteria; the `\XeTeX*` matrix is complete; UAX #14 and
bidi corpora pass; XDV → dvipdfmx parity; T3 keeps its 2 KNOWN and 4 skip
ceilings (no new knowns).

### M11 — LuaTeX (D1–D3, J9)

Exit: a lualatex corpus using `node`, `token` and the common callbacks
produces the same output as lualatex; LuaTeX's primitive baseline is
recorded (not necessarily empty); `\directlua` remains the only part a
pdfTeX run must not see.

### M12 — LaTeX ecosystem (E1–E5, J8)

Exit: selected l3build groups green; the package matrix (E2) runs in CI;
class corpus (E3) green; log parity (E4) on the article corpus.

### M13 — product goals (G1–G5, J13)

Exit: incremental edit-replay equals full output and moves work
proportionally to the edit; wasm check in CI; benchmarks reported against
the reference engines.

---

## 5. What is deliberately out of scope

- **Shell escape execution.**  `\shellescape`/`\pdfshellescape` report 0 and
  never run a command (H1); a build that needs it must fail loudly.
- **A general PDF reader.**  `micro-gs` reads the content streams the
  `pdf:` specials carry; it is not a document reader and is not becoming
  one (`docs/13`).
- **Byte-identical SVG against an external writer.**  No reference emits
  our SVG; the structural normalisation in `docs/02` is the contract.
- **TeX Live's whole package set.**  The matrix (E2) is curated and grown
  by user-facing failures, not an aspiration to ship every `.sty`.

## 6. Reproducing this audit

```sh
cd /home/nzinfo/prelum-project
cargo test --manifest-path prelum/Cargo.toml            # 1873 pass
cargo build --release --manifest-path prelum/Cargo.toml -p prelum-cli --features lua  # the corpus gates run Lua blocks with --lua
tools/check-refs.sh                                    # refs 15/15
prelum/tools/check-primitives.py                       # tex 322/322, etex 67/72, pdftex 423/546, xetex 489/494, luatex 25/173
prelum/tools/trip-compare.py                           # agree 72 (frontier)
prelum/tools/pgf-vectors.py "$PWD/.tmp/corpus" --work "$PWD/prelum/target/gate"
prelum/tools/paragraph-fuzz.py 5 100
prelum/tools/pgf-sweep.py
prelum/tools/pgf-pixels.py  "$PWD/.tmp/corpus" --work "$PWD/prelum/target/gate"
prelum/tools/t3-pixels.py                              # 44 pass / 2 known / 4 skip
```

The corpus is regenerated with
`prelum/tools/pgf-corpus.py --out .tmp/corpus --manual-prelude`
(2355 documents from the pinned manual).
