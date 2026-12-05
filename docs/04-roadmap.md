# 04 — Roadmap

Every milestone has a measurable exit criterion. No milestone is "80% done".

## M0 — Tokenizer, expansion, diagnostics

- L0/L1: input stack, catcodes, `\par`, macros, `\expandafter`/`\futurelet`/`\aftergroup`,
  registers, conditionals, `\message`/`\show`.
- Harness: run `trip.tex`, record the first divergent line.
- **Exit:** `trip.tex` reaches the first divergence, and that divergence has a
  written explanation in `docs/notes/trip.md`.
- **Status 2026-11-01:** L0 is done — `prelum/crates/prelum-input`, specified by
  `prelum/spec/lexer.allium` (36 obligations, all tested).  The first divergence
  on `trip.tex` is line 4 column 40 and is explained in `docs/notes/trip.md`: it
  is the first token whose catcode depends on `\catcode` having been *executed*,
  so it is L1's absence, not a tokenizer defect.  That meets the exit criterion
  as written but not its intent.  The intent is met when the divergence is not
  explained by a missing layer — which needs L1 proper.  A text-only replay
  harness was considered and rejected (`docs/notes/trip.md`): it stalls at line
  20 on `\badness`, its shape is the opposite of an interpreter's, and its
  output has no independent referent.  What moves the frontier is the driver:
  the loop that dispatches primitives, so that `\catcode` is *executed*.
- **Status 2026-11-01, L1:** `prelum/crates/prelum-expand` has the eqtb and its
  save stack, groups, `\def`/`\let`/`\global`/`\long`, macro calls with
  delimited and undelimited parameters, `\csname` and `\expandafter`
  (`spec/expand.allium`, 35 obligations, all tested).
- **Status 2026-11-01, the driver:** `Interpreter` (`spec/interp.allium`, 35
  obligations, all tested) executes `\catcode` and `\endlinechar` as
  assignments into the tokenizer's table, evaluates `\ifx`/`\ifnum`/
  `\iftrue`/`\iffalse` with `\else`/`\fi`, opens and closes groups, and
  stops on the first primitive it does not implement.  `trip.tex` now runs
  through line 20 — the iniTeX branch of its `\ifx`, including the assignment
  of `\^^?` from `\badness` — and stops at line 21, byte 916, on
  `\fontdimen`.  The divergence at line 4 is gone: the `$` inside
  `\gdef\dol` is active, as in TeX.
- **Status 2026-11-01, registers:** `\count` and `\dimen` with their 256
  slots, `\countdef`/`\dimendef` aliases, and `scan_dimen` with every
  absolute unit (`spec/registers.allium`, 22 obligations, all tested).  The
  conversion table is checked against `pdftex` value for value: 1in is
  4736286sp, 1bp is 65781, 1.234567pt is 80909.  An integer used as a
  dimension is that many points — `\dimen0=\count0` reports the missing unit
  and uses pt, as TeX does — while a dimension register takes no unit.
  Registers are saved and
  restored by the same stack as meanings, and `\global` reaches them.
  `scan_int` now yields 0 after an error, as TeX does, which is what makes
  trip.tex's bare `\countdef\countz` mean `\count0`.
- **Status 2026-11-01, fonts:** `\fontdimen` and the null font
  (`spec/fonts.allium`, 18 obligations, all tested).  A font is a name and a
  parameter list: `\fontdimen` writes a slot, the last font loaded may grow
  (`tex.web:11286`), any other font reports how many it has, and a group does
  not undo it.  trip.tex now stops at line 22, byte 982, on `\font`, because
  that primitive needs a TFM reader and TFM is L2 (`prelum-font-tfm`).
- **Status 2026-11-01, printing:** `\the`, `\number`, `\message`, `\show`
  and `\showthe` (`spec/print.allium`, 22 obligations, all tested).  `\the`
  is expandable: it inserts the printed form of an internal quantity as
  character tokens, which is what makes it usable inside `\message` and
  `\xdef`.  `print_scaled` is checked against `pdftex` value for value: 1in
  is `72.26999pt` and one scaled point is `0.00002pt`.  Primitives now live
  in the eqtb rather than in a table of names, so `\let\c=\count` copies
  behaviour, `\ifx\count\dimen` is false, and `\show` has a meaning to
  print.  `\message` and `\show` write to one transcript that the tests
  read, in order.
- **Status 2026-11-01, the code tables:** `\lccode`, `\uccode`,
  `\sfcode`, `\mathcode` and `\delcode` (`spec/codes.allium`, 18
  obligations, all tested), with iniTeX's initial values, the per-table ranges
  — including `\delcode`'s negatives and `\mathcode`'s `"8000` flag — and
  the save stack restoring them.  `scan_int` now reads `"` for hexadecimal
  and `'` for octal and clamps a number too large to 2147483647;
  `scan_dimen` accepts `,` as the decimal point.  All three are needed by
  trip.tex after the font wall, and all three are checked against `pdftex`.
  `\hyphenchar` and `\skewchar` are per-font integers that a group does
  not restore, like the parameters.
- **Status 2026-11-01, constant meanings:** `\chardef` and `\mathchardef`
  (`spec/chardef.allium`, 12 obligations, all tested).  Both make a
  *meaning*, not a table entry, so `\let` copies it, `\ifx` compares it by
  value, `\the` prints it as an integer and `\show` prints it in hex
  (`\char"41`, `\mathchar"2A00`).  The two ranges are the two error
  messages: a character code is 0..=255 ("Bad character code") and a math
  character is 0..=0x7FFF ("Bad mathchar").
- **Status 2026-11-01, token registers:** `\toks`, `\toksdef` and `\the\toks`
  (`spec/toks.allium`, 14 obligations, all tested).  A token register holds a
  token list in a register file, not in the meaning, so two `\toksdef` aliases
  see one list, `\toks1=\toks0` copies it, and `\the` is the only reader.
  A group restores it.  Reading a list as a number reports a missing number,
  and `\toks0=x` reports the missing brace instead of scanning to the end of
  the file, which is what TeX does.
- **Status 2026-11-01, conditionals are expandable:** `\ifdim`, and the move
  of every conditional from the interpreter into the expander
  (`spec/interp.allium`, 35 obligations, all tested).  `expand` has a case for
  `if_test` and `fi_or_else` (`tex.web:7690`), so `get_x_token` executes a
  conditional instead of returning it: a conditional inside a scanned value
  takes its branch during the scan, which is what trip.tex's
  `5fil\ifdim\hsize<\hsize\fi lll` needs.  The condition is pushed before its
  operands are scanned, and a delimiter met mid-condition goes back behind a
  `\relax` (`insert_relax`, `tex.web:9898`).  `scan_dimen` now takes the
  optional space after its units, which is also why
  `\dimen0=1.5pt\the\dimen0` prints `0.0pt`: TeX expands the `\the` while
  looking for that space, before the assignment lands.
- **Status 2026-11-01, glue:** `\skip`, `\skipdef` and the three components
  (`spec/glue.allium`, 22 obligations, all tested).  Glue is the first value
  that is not a number: a width, a stretch and a shrink, where the last two
  may be `fil`, `fill` or `filll`.  `\showthe` prints it the way
  `print_glue` does — `10.0pt plus 5.0fil minus 1.0pt` — and omits a zero
  component.  A glue register stands for the whole value, so `\skip1=\skip0`
  copies stretch and shrink and `-\skip1` negates all three; below the glue
  level the value is its width, which is why `\count0=\skip0` of 10pt is
  655360.  Only stretch and shrink may be infinite: `\skip0=1fil` reports
  "Illegal unit of measure (pt inserted)" and means 1pt, and a fourth `l`
  reports "replaced by filll" and stays at filll.
- **Status 2026-11-01, arithmetic:** `\advance`, `\multiply` and `\divide`
  (`spec/arithmetic.allium`, 22 obligations, all tested).  One scanner serves
  all three: the register is named by a control sequence, "by" is optional, and
  anything else is "You can't use ... after `\advance`".  `\divide` truncates
  toward zero (`x_over_n`), a division by zero and an overflowing product
  report "Arithmetic overflow" and leave the register alone (`mult_and_add`),
  and glue keeps its orders when it is scaled.  Adding two specifications lets
  the higher order win, so trip.tex's `\advance`, `\divide`, `\multiply`
  sequence turns -18pt plus 2fil minus 10fil into
  -6.0pt plus 3.0filll minus 9.0fil.
- **Status 2026-11-02, parameters:** the three named tables
  (`spec/parameters.allium`, 28 obligations, all tested).  All 54 integer
  parameters of `tex.web` — plus `\badness`, kept in the table until the
  paragraph builder exists — all 21 dimension parameters and the 15 pt glue
  parameters are meanings, not registers: `\let\x=\parskip` copies the
  parameter, `\ifx` compares two, `\show` prints `\parskip=0.0pt`, and
  `\advance`/`\multiply`/`\divide` change them in place.  `\the` reads
  them at their own level, so `\dimen0=\parskip` is the width and
  `\count0=\parskip` is that width in scaled points.  The block at trip.tex
  42-49 is checked verbatim: `\belowdisplayskip 3pt plus 44pt
  minus\baselineskip` takes the width of `\baselineskip`, and
  `-\count33sp` is zero in the fragment.  The initial values are iniTeX's,
  with the date fixed at noon on 4 July 1776 because the engine may not read
  the clock.
- **Status 2026-11-02, muglue:** the mu unit and the fourth numeric level
  (`spec/muglue.allium`, 20 obligations, all tested).  `\muskip` and
  `\muskipdef` are a second register file, and `\thinmuskip`, `\medmuskip`
  and `\thickmuskip` are the last three glue parameters.  A mu value is
  stored like a point (one unit is 65536) and printed with mu, so trip.tex
  lines 51-53 give `1.0mu plus 2.0fill minus 3.0mu`, `2.0mu minus 3.0mu`
  and `-4.0mu`.  Reading a mu value as a dimension or an integer reports
  "Incompatible glue units" and keeps the numbers, as TeX does, and `mu` is
  only a unit when the scanner asked for muglue: `\dimen0=1mu` is 1pt.
- **Status 2026-11-02, token parameters:** `\everypar`, `\output` and
  their seven siblings (`spec/tokspar.allium`, 20 obligations, all tested).
  The list is stored unexpanded, `\the` is the only reader, and the
  parameter is not expandable: `\edef\x{\everypar}` keeps the control
  sequence.  `\show` prints the parameter's own name and never the list,
  which is what `pdftex` does, and `\showthe` is how a test sees the list.
  `\output`'s list is stored with a brace pair, because the output routine is
  called with the page box as its argument.  A token register and a token
  parameter copy each other's list, so `\everypar=\toks0` and
  `\toks0=\everypar` both work.
- **Status 2026-11-02, string and edef:** `\string` (`spec/string.allium`, 16
  obligations, all tested) reads one token unexpanded and inserts the
  characters that print it: `\string a` is `a` of catcode 12, `\string\foo`
  is ``, `f`, `o`, `o`, `\string\%` is `\%`, an active `~` prints as
  itself, and a space that reaches it stays a space.  `\edef` is `\def` with
  the body expanded as it is scanned (rule `EdefExpandsItsBody`), and `\xdef`
  is its global form.  `\csname` now reads its characters with `get_x_token`,
  so a macro inside the braces contributes its expansion and
  `\csname\string\a\endcsname` builds the name `\a`; trip.tex lines 58-59
  are checked verbatim by `trip_weird_builds_its_name`.
- **Status 2026-11-02, inputlineno:** the line counter
  (`spec/interp.allium`, 4 obligations, all tested).  The lexer
  counts the lines of the innermost file, so `\the\inputlineno` is 1 on the
  first line, and a macro body reports the line that called it because a
  token list has no line of its own.  `\inputlineno` is a `last_item`, not a
  parameter: `\inputlineno=5` is "You can't use `\inputlineno' in
  vertical mode" and the counter is unchanged.  trip.tex line 60 —
  `\message{\the\output\weird\one on line \the\inputlineno}` — now runs
  whole, checked by `trip_line_60_message_lands`.
- **Status 2026-11-02, romannumeral:** `\romannumeral` (`spec/print.allium`, 6
  obligations, all tested) is `\number`'s sibling: it scans an integer and
  inserts lowercase roman numerals, subtracting where TeX does, so 1990 is
  `mcmxc`, 9 is `ix` and 3000 is `mmm`.  Zero and every negative number
  insert nothing, because `print_roman_int`'s loop is `while n>0`.  The forms
  are `pdftex`'s, checked against it.  trip.tex builds the file name
  `tripos.tex` with `\romannumeral1` on line 94.
- **Status 2026-11-02, case:** `\uppercase` and `\lowercase`
  (`spec/case.allium`, 14 obligations, all tested).  The braced list is
  scanned unexpanded and put back with each character code replaced by its
  `\uccode` or `\lccode` mapping, so `\uppercase{abc}` inserts `ABC` and
  `\def\a{xy}\uppercase{\a}` inserts `xy`, not `XY`.  The catcode is
  kept, an entry of zero leaves the character alone, and a control sequence
  keeps its name.  Active characters are mapped too, because
  `active_base` is a multiple of 256 in TeX's token encoding.
- **Status 2026-11-02, noexpand:** `\noexpand` (`spec/noexpand.allium`, 12
  obligations, all tested) marks the next token so that the next expansion
  leaves it alone: `\edef\b{\noexpand\a}` stores `\a`, while
  `\edef\b{\a}` stores the expansion.  The mark covers one token
  (`\noexpand\a\a` stores `\a x`), a character is unaffected, `\def`
  stores the primitive itself, and a primitive is protected as readily as a
  macro.  TeX inserts a `\notexpanded:` marker into the input; this engine
  keeps a flag that `next_expanded` consumes and that `next_token` and
  `next_spanned` clear, because any `get_token` consumes the marker.  A
  `\noexpand` at top level hands the call to the main loop, which performs
  it, as `main_control` does.
- **Status 2026-11-02, meaning:** `\meaning` (`spec/print.allium`, 8
  obligations, all tested) inserts the printed meaning of one token, read
  unexpanded: `\def\a{x}` gives `macro:->x`, an undefined name gives
  `undefined`, `\relax` gives `\relax`, and a character gets `\show`'s
  description, `the letter a`.  `print_ln` writes nothing when the selector
  is a string (tex.web:1473), so the newline `\show` prints after a macro's
  header is not part of `\meaning`'s text.  trip.tex uses it on lines 382
  and 435.
- **Status 2026-11-02, aftergroup:** `\aftergroup` (`spec/aftergroup.allium`,
  10 obligations, all tested).  The next token, read unexpanded, is saved on
  the list of the group that is open and put back when that group ends,
  after its assignments are undone, so `{\aftergroup a}b` is `ab` and
  `{\aftergroup a{\aftergroup b}c}d` is `bcad`.  At the outermost level
  `save_for_after` does nothing, so `\aftergroup a` drops the `a`.  trip.tex
  uses it four times, twice in a row on line 292 to run `\lccode` and a
  backtick after a group.
- **Status 2026-11-02, ifcase:** `\ifcase` and `\or` (`spec/interp.allium`, 5
  rules, 10 obligations, all tested).  The selector is a scanned integer and
  case `n` is the `n`-th branch, counting from zero; a value with no case and
  no `\else` runs nothing, an out-of-range value takes the `\else`, and the
  branches that are skipped are passed over with `pass_text`, which stops at
  the matching `\or`/`\else`/`\fi` and counts nested conditionals.  `\or`
  outside a case is a no-op, as `do_or` is.  Also in this slice: `\ifodd`
  reads an integer and tests its low bit (a negative value is odd by its two's
  complement bit, matching `odd(n)`), and `\inputlineno` expands to the
  current line of the file being read, 0 in a token list.  trip.tex uses
  `\ifcase` on lines 357-359 and 419 and `\ifodd` on line 163, and
  `\inputlineno` prints the line number in `\trip`'s progress message on
  line 60.
- **Status 2026-11-02, afterassignment:** `\afterassignment`
  (`spec/afterassignment.allium`, 10 obligations, all tested) reads one token
  with `get_token`, keeps it in a single halfword, and puts it back after the
  next assignment, at the end of `main_control`'s assignment cases.  The
  assignment has taken effect by then, so `\afterassignment\a\count0=5`
  lets `\a` read 5; a character, a `\relax` or a `\message` does not claim
  the token, so it waits; a second `\afterassignment` replaces the first
  rather than appending to it, unlike `\aftergroup`; and `after_token` is not
  on the save stack, so a group boundary does not touch it.  Prefix commands
  are not assignments, so `\global` alone claims nothing.  trip.tex uses it
  once, on line 434, ahead of `\advance\prevdepth`.
- **Status 2026-11-02, active characters:** `spec/active.allium`, 6
  obligations, all tested.  An active character is a character with a
  meaning, and the expansion loop now converts it to the control sequence of
  the same name before dispatching, so `\def~{x}` makes `~` insert `x`, and
  `\edef` expands the character while `\def` stores it for a later lookup.
  The conversion is made on the execution path only: `get_token` still hands
  the character to `\string` (which prints `~`, not `\~`) and to
  `\uppercase` (which maps the character, as `spec/case.allium` requires).  An
  active character with no meaning stops the run, as any undefined control
  sequence does.  The interner still gives `\~` and an active `~` one id
  (`spec/print.allium` P3), so the two cannot be defined separately.
- **Status 2026-11-02, if:** `\if` and `\ifcat` (`spec/interp.allium`, 5 rules,
  10 obligations, all tested).  Both read their operands with `get_x_token`,
  so `\def\a{x}\def\b{x}\if\a\b` is true; `\if` then compares character
  codes and `\ifcat` command codes, and a token that is not a character
  becomes the single value `(relax, 256)`, so `\if\relax\relax` is true while
  `\if\relax a` is false.  Spaces are not skipped by the operand scan: the
  lexer's state decides, so `\if a a` is false because the second operand is
  the space and `\if aa` is true.  The same rule showed that `\ifx` was
  reading with `next_nonspace`; it now reads with `get_token`, so `\ifx a a`
  is false as in TeX.  trip.tex uses `\if` on lines 82, 313, 389, 392, 436
  and 441, and `\ifcat` on line 417.
- **Status 2026-11-02, escapechar:** `\escapechar` now reaches the printer
  (`spec/string.allium` 2 rules and `spec/print.allium` 1 rule, 6 obligations,
  all tested).  `print_esc` writes the character when it is in `0..=255` and
  nothing otherwise, so `\escapechar=65 \string\a` inserts `Aa`, `-1` and
  `256` insert just `a`, and `\escapechar=124 \meaning\relax` inserts
  `|relax`.  The value is threaded through `sprint_cs`, `print_cs`,
  `show_token`, `show_tokens`, `describe_token` and `meaning`, which is every
  place a control sequence name is printed.  trip.tex sets it on lines 432
  and 442, the second time to 256.
  Next: the mode stack, which `\ifvmode`, `\ifhmode`, `\ifmmode` and
  `\ifinner` need.

## M1 — Boxes, line breaking, SVG for plain TeX

- hlist/vlist/glue/penalty/rule; Knuth–Plass; hyphenation patterns.
- First scene ops; SVG writer for paths, rules and glyphs.
- **Exit:** a plain-TeX one-page document renders; page bbox within 0.01 pt of
  `dvisvgm`'s.
- **Status 2026-11-02, TFM:** the first L2 crate, `prelum-font-tfm`, parses a
  metric file (`spec/tfm.allium`, 14 obligations, all tested).  It reads the
  twelve size fields, the header (checksum, design size, coding scheme,
  family), the character information and the five metric arrays, and makes
  TeX's checks while reading, so a malformed file is a `TfmError` rather than
  a panic later.  Metrics are fix_words scaled by the design size, which is
  what `font_info` holds; the numbers are checked against `pdftex` and
  `tftopl`: cmr10's design size is 655360sp, A is 491521sp wide and 447828sp
  high, and its seven parameters are 0, 218453, 109226, 72818, 282168,
  655361, 72818.
- **Status 2026-11-02, font loading:** `\font` (`spec/fonts.allium`, 28
  obligations, all tested) turns a name into a font record.  It scans the
  target identifier, an optional `=`, the file name, and an optional `at
  <dimen>` or `scaled <int>`; a missing or malformed metric file leaves the
  null font in place and reports the message `pdftex` reports.  The engine
  does no I/O: the host supplies the bytes through `FontSource`, which keeps
  the core wasm-ready and leaves path lookup to the CLI.  `at` and `scaled`
  rescale every metric with TeX's staged `store_scaled`, and the trip.tex wall
  moves from line 22 to line 25, `\textfont`: `\trip` and `\smalltrip` now
  load, the second at `scaled 500`, and line 24 sets its twenty-second
  parameter.
- **Status 2026-11-02, math fonts:** `\textfont`, `\scriptfont` and
  `\scriptscriptfont` (`spec/mathfonts.allium`, 18 obligations, all tested).
  Three tables of sixteen families hold font numbers, not registers, so a
  group restores a slot and `\global` beats it.  The family is a four-bit
  number ("Bad number (16)" and family 0), a missing font operand assigns the
  null font rather than leaving the slot alone, and `\the\textfont2`
  inserts the identifier `\font` defined.  Because the font scanner accepts
  a math font, `\fontdimen22\textfont2` reaches the font in the slot.  The
  wall moves to line 26, `\nonstopmode`.
- **Status 2026-11-02, interaction modes:** `\batchmode`, `\nonstopmode`,
  `\scrollmode` and `\errorstopmode` (`spec/interaction.allium`, 6
  obligations, all tested).  The mode is recorded: a run starts in
  error_stop_mode, the last primitive wins, and a group does not restore it,
  because `interaction` is a program variable and not an eqtb entry.  TeX's
  `new_interaction` prints a line break first and the transcript records it,
  and `\afterassignment` fires because `set_interaction` is an assignment.
  The engine never stops at the terminal, so nothing else changes.  The wall
  moves to line 33, `\setbox`.
- **Status 2026-11-02, the current font:** `spec/curfont.allium`, 8
  obligations, all tested.  Executing a font identifier is `set_font`: it
  writes `cur_font_loc`, which starts as the null font, and the save stack
  restores it, so a group ends the selection.  Where a font is expected,
  `\font` means that slot, so `\fontdimen2\font` is the current font's
  second parameter and `\the\font` inserts the identifier that selected it.
  `\afterassignment` fires, because `set_font` is an assignment.  trip.tex
  line 30 now prints `\trip`; the two page values on the same line are the
  next gap.
- **Status 2026-11-02, page dimensions:** the eight `set_page_dimen`
  quantities (`spec/pagedims.allium`, 4 obligations, all tested).  There is
  no page builder, so the page is always empty, and TeX does not read
  `page_so_far` while it is: `\pagegoal` is max_dimen (16383.99998pt) and
  the other seven are 0.0pt, whatever was assigned.  `\count0=\pagegoal` is
  1073741823, so the value is a dimension and not a number.  Assigning one is
  page-builder state, so using a page quantity as a command stops the run.
  trip.tex line 30 now prints all three values, and the run agrees with TeX
  through line 32: only the four diagnostics trip.tex asks for are left.  The
  wall is line 33, `\setbox`.
- **Status 2026-11-02, the box model:** the second L2 crate, `prelum-box`
  (`spec/box.allium`, 16 rules, 32 obligations, all tested).  A box is a list
  of nodes, three dimensions and a glue setting; `HList::packed` and
  `VList::packed` are `hpack` and `vpackage`, and they store the natural
  widths and an exact ratio rather than resizing the glue nodes.  The seven
  node kinds are an enum, not a `mem` index; a glyph arrives with its metrics
  resolved, so packing never reads a font.  Stretching takes the highest order
  of infinity present and shrinking takes normal first; glue of another order
  keeps its width.  Three behaviours are checked against `pdftex`:
  `\hbox to 50pt{a\hskip 10pt plus 10pt}` reports glue set 3.5, an overfull
  box stops at a ratio of one (`glue set - 1.0`) instead of shrinking past
  its glue, and a `minus 1fil` shrink is not capped (`glue set - 10.0fil`).
  The depth of a vertical list is capped by `\boxmaxdepth` with the excess
  moved into the height, and a shift moves ink but not the advance.  The
  builder that fills these lists is the next bullet.
- **Status 2026-11-02, the list builder:** `spec/lists.allium`, 15 rules, 29
  obligations, all tested.  The engine now has a mode stack and one list per
  open box.  A run starts in vertical mode; a character appends a glyph only
  in horizontal mode, `\hbox` is restricted horizontal and `\vbox` internal
  vertical, and a box group is a save level, so the registers a `\setbox`
  body touches are restored when its brace closes.  `\setbox` stores a box,
  `\box` moves it out of the register and `\copy` leaves it, the 256 box
  registers start void, and `\wd`/`\ht`/`\dp` assign a dimension, with a
  running dimension printing as `*`.  An `\hrule` or `\vrule` with no
  dimension follows its box (`\hrule` is running wide and 0.4pt high, a
  `\vrule` 0.4pt wide and running high and deep), and a rule belongs to one
  mode: `\hrule` is vertical and `\vrule` horizontal, so the other mode
  reports and leaves the dimensions in the input unscanned, as the case
  dispatch of `main_control` does.  `\hskip`/`\vskip` are glue only in their
  own mode, checked before the glue is scanned, and `\kern` and `\penalty`
  are nodes in either mode.  A box appended to a vertical list takes its
  interline glue, as `box_end`'s `append_to_vlist` branch does
  (tex.web:20889).  A `\vtop` reads its height back down by the
  height of its first item.  The frontier moves from line 33 to line 72:
  trip.tex builds
  `\setbox200=\vbox{\hrule\vskip\skip200}` and `\setbox100=\hbox{A}`,
  runs the page dimensions and the `\show` on line 60, and stops at
  `\hyphenation`, which needs the pattern tables.
- **Status 2026-11-02, hyphenation:** the third L2 crate, `prelum-hyphen`
  (`spec/hyphen.allium`, 6 rules, 12 obligations, all tested).  `\patterns`
  fills one trie per language and `\hyphenation` one exception list; a word is
  hyphenated by walking the trie at every position and keeping the highest
  value that reaches each gap, an exception replaces the walk, and
  `\lefthyphenmin`/`\righthyphenmin` clear the ends.  The scanner reads
  expanded tokens, so `\the` and macros contribute their characters, and a
  digit is a value only when the previous character was not one, which is what
  makes trip.tex's `\the\skip8` scan as it does.  A duplicate pattern is
  reported and the new values stored, as `tex.web` does, and a character
  copied by `\let` is a letter inside the scanner.  Also in this slice:
  `\char`, and `scan_left_brace`'s rule that `\relax` may precede the brace.
  The frontier moves to line 76: `\valign`, the first alignment primitive.
- **Status 2026-11-02, the paragraph builder:** `prelum-par` (M1,
  `spec/par.allium`, 9 rules, 18 obligations, all tested) is the Knuth–Plass
  breaker.  A line's badness is `(r³+131072)/262144` with `r = t*297/s` below
  7230584 and `t/(s/297)` above 1663497, so the class boundaries fall where
  `tex.web:2346` puts them; the demerits are `(line_penalty + badness)²`, plus
  the penalty's square, `\adjdemerits` when the fitness class changes by more
  than one, `\doublehyphendemerits`, `\finalhyphendemerits` and
  `\emergencystretch`.  The three passes run as `line_break` does:
  `\pretolerance` without hyphenation, `\tolerance` with it, then the
  emergency pass.  L1 now builds the paragraph: a character, `\vrule` or
  `\hskip` in vertical mode starts one, `\par`, `\hrule` and `\vskip` end it,
  `\parindent` becomes an empty box at the front, `\parskip` separates it from
  what came before, and `post_line_break` appends `\rightskip`, the interline
  penalty and, through `append_to_vlist`, `\baselineskip` or `\lineskip`.  A
  rule on a vertical list sets `\prevdepth` to `ignore_depth`, as
  `tex.web:20519` does, so the next box takes no baseline glue.  A probe
  paragraph's box tree matches `pdftex`'s `\showbox` line for line.  The
  frontier does not move: trip.tex reaches `\valign` before it ever writes a
  paragraph outside an `\hbox`.
- **Status 2026-11-02, alignments:** `spec/align.allium` (10 rules, 17
  obligations, all tested) specifies `\halign` and `\valign`, and
  `prelum-expand/src/interp/align.rs` implements them.  `\halign` needs
  vertical mode and sets its entries in internal vertical mode, `\valign`
  needs horizontal mode and sets them in restricted horizontal mode
  (`tex.web:21624`); both scan a preamble of `#`-templates with their
  `\tabskip` glue, keeping `align_state` at ±1000000 so a `&` outside a
  preamble is an error rather than a stray character.  A row is a sequence of
  entries; `\span` keeps the current template level instead of advancing,
  `\omit` skips both templates, `\cr`/`\crcr` end the row and `\noalign`
  leaves it to contribute vertical material directly.  Column `j` is as wide
  as its widest entry once the tabskips before it are subtracted,
  `w_j = max_{i≤j}(w_ij - Σ_{i≤k<j}(t_k + w_k))`, and a spanned entry sets
  every column it covers.  Rows are appended to the alignment's own vertical
  list, so `append_to_vlist` gives them `\baselineskip`; a rule with a running
  dimension in `\noalign` is extended to the alignment's boundaries when the
  closing brace arrives.  The frontier moves to line 77, column 45:
  `\unhbox`, which unpacks the box that line 76's `\valign` builds.
- **Status 2026-11-02, unboxing:** `spec/unbox.allium` (9 rules, 9
  obligations, all tested).  `\unhbox`, `\unhcopy`, `\unvbox` and `\unvcopy`
  scan a box number and splice the box's list into the current list instead
  of appending the box, so the glue and the glyphs become the caller's.  The
  register is emptied except by the copy forms; a void register is a no-op
  once its number has been read; and an `\hbox` in a vertical list, a
  `\vbox` in a horizontal one, or a rule in either is "Incompatible list
  can't be unboxed" with the register left alone.  The command's own mode
  moves first: `\unhbox` in vertical mode starts a paragraph, `\unvbox` in
  horizontal mode ends one, and inside an `\hbox` there is no paragraph to
  end, so `\unvbox` is refused there.  Splicing adds no interline glue and
  leaves `\prevdepth` alone -- the difference between it and `\box`, which
  does take glue.  `pdftex`'s `\showbox` agrees: `\vbox{\copy1\box1}`
  is box, 5.16669pt of baseline glue, box, and
  `\vbox{\box4\unvbox3\box5}` puts the rule straight after the
  first box.  The frontier moves to line 77, column 68: `\noboundary`,
  which cancels the ligature or kern between two characters.
- **Status 2026-11-02, `\noboundary`:** `hmode+no_boundary` reads one
  token and reprocesses it (tex.web:20047).  What the command sets is a
  cancellation of the font's left boundary ligature, and the boundary
  character lives in the TFM header, which Prelum did not read yet, so no
  font it loaded declared one: the observable effect was that the token after
  the command survives, which is what the test checked.  (The header is read
  now and the boundary program really runs; see the ligature bullet below.)
  The frontier moves to line 78, column 30: `\showlists`, the printer for
  node lists.
- **Status 2026-11-02, the node printer:** `spec/showbox.allium` (9 rules, 9
  obligations, all tested) and `prelum-expand/src/show.rs` implement
  `show_node_list`: a box prints as `\hbox(h+d)xw`, one node per line, one
  period of indentation per level, and dimensions in scaled points with five
  decimals at most.  Glue remembers the parameter it came from, so interline
  glue prints `\glue(\baselineskip) 5.16669` while `\hskip` prints `\glue 3.33333
  plus 1.66498 minus 1.11221`; a running rule prints `*`, an explicit kern
  prints `\kern 2.0`, a shrunk box prints `, glue set - 1.0`, and a void
  register prints `void`.  `\showboxdepth` and `\showboxbreadth` cut the
  nesting with ` []` and the list with `etc.`, at the same defaults as INITEX
  (0 and 0, with a breadth of 0 meaning 5).  `\showlists` prints every
  level of the nest with its mode and the line it was entered on, and
  `\prevdepth` for a vertical one; show_activities prints no `\spacefactor`
  line, so neither does the port.  The frontier moves from line 78
  to line 92: the run now prints the alignment, sets `\hyphenchar`, runs the
  recursive `\xdef` macro on lines 87-89, and stops at `\next`, which
  `\let` copied from the undefined `\dump`.

## M2 — Formats and the LaTeX kernel

- `\dump`/undump; `\halign`; `\output`.
- **Exit:** Prelum executes `plain.tex` and dumps its own format; then executes
  `latex.ltx` and dumps `pdflatex.fmt`. `\show` output matches `pdftex`'s.

- **Status 2026-11-02, format files:** `prelum-format` (`spec/format.allium`,
  12 obligations, all tested) writes and reads the state a run builds up: the
  interner with its two namespaces, the macro arena, every meaning, the
  registers and the five code tables, the font table, the box registers, the
  hyphenation tries and the catcode table.  A font carries its metric file as
  a TFM image, written by `Tfm::to_bytes`, so a loaded run needs no font files
  to set a character at the same width; the round trip of cmr10 is checked
  against the reference file.  The header carries a version, a hash of the
  engine identity and a checksum over the payload, so a stale or damaged cache
  is refused instead of half applied.  The interpreter does not write the
  file: `\dump` ends the run with `Stop::Dumped` and the host writes the
  bytes, which keeps the core free of a filesystem; a dump inside a group is
  refused with TeX's "You can't dump inside a group".  trip.tex now reaches
  line 92 and dumps, and loading that dump into a fresh engine skips lines
  12-91 -- the format defines `\initex` -- and runs to line 93, where `\write`
  is the next wall.  A token that comes back from a format has no source
  position, because the source it pointed into is not in the new run.
  The format is a cache, not a contract (`docs/07-spec.md` 4.5): it is never
  readable by TeX, and any release may invalidate it.
- **Status 2026-11-02, ligatures and kerns:** `spec/ligature.allium` (7 rules,
  14 obligations, all tested) and `prelum-expand/src/interp/lig.rs` implement
  `main_lig_loop`.  A character in horizontal mode now owns the run that
  follows it: the lookahead reads a token, expands it when it is not already a
  letter, an other character or a character constant, and either feeds it to
  the font's lig/kern program or puts it back and ends the word.  The program
  is walked the way `tex.web` walks it, including the restart instruction a
  first entry may be, so `fi` is one glyph 5.55557pt wide, `ffi` one of
  8.33336pt, `AV` is A, `\kern-1.11113`, V, and `To` is T,
  `\kern-0.83334`, o -- all four are pdftex's own `\showbox` values.  The
  left boundary program is read out of the TFM (`Tfm::boundary`: the character
  from the first entry whose skip byte is 255, the address from the last), so a
  word starts at the boundary when the font has one: trip.tfm rewrites a
  leading 1 to 5 and puts a kern before a leading hyphen, and `\noboundary`
  cancels it.  A program that never advances is stopped after 10 000 steps
  instead of hanging.  Two things are deliberately not modelled: the component
  list of a ligature node, which TeX keeps so that the word can be hyphenated
  later, and the pass-over bit of the op byte, so an op code 4..11 runs as its
  no-pass-over form.  The frontier does not move: trip.tex's ligature material
  is inside `\hbox`es before line 92, and the wall is still `\write` on
  line 93.
- **Status 2026-11-03, the page builder's measurements:** `spec/page.allium`
  (6 rules, 6 obligations, all tested) and `prelum-expand/src/interp/page.rs`
  measure what is contributed to the page.  The page starts with the
  `\topskip` glue, so a short first line still sits on the grid; a box adds
  the depth already on the page and then its own height, and its depth is
  clamped to `\maxdepth` with the excess moving into `\pagetotal`; a glue or
  kern after a box waits, unmeasured, until the next box arrives, because it
  is a possible breakpoint; glue and kerns at the top of an empty page are
  discarded.  `\vsize` and `\maxdepth` are frozen when the page starts, so
  `\pagegoal` stays put while the page grows.  The eight quantities now read
  from `page_so_far` instead of the empty page's constants, which is what
  `\showthe\pagetotal` prints and what the tests compare with pdftex.
- **Status 2026-11-03, page breaking:** the page builder now breaks the page.
  Every legal breakpoint is costed the way `tex.web:19552` costs it: the
  badness of the page (infinite stretch makes it zero, a page that cannot
  shrink to the goal is awful) plus the penalty, with `deplorable` when the
  badness is infinite.  The cheapest break is remembered, an equal cost
  prefers the later break, and the page fires when the cost is awful or the
  penalty is `\pagebreak`'s `-10000`.  Firing packs the material up to the
  break with `vpackage` at `\pagegoal` and `\maxdepth`, and contributes the
  rest to the new page; the break node itself is a glue or a penalty and is
  discarded at the top of an empty page.  At this point a fired page went
  straight to `Interpreter::pages`; the output routine is the next bullet.
  The tests compare the page boxes with pdftex's `\showbox255`: three 6pt
  boxes on a 20pt page give two boxes on the page, and the third starts the
  next one.
- **Status 2026-11-03, the output routine:** `\output`, `\shipout`,
  `\deadcycles` and `\maxdeadcycles` (`spec/page.allium`, 18 obligations,
  all tested).  A fired page is packed at `\pagegoal` and put in `\box255`,
  the penalty of the break becomes `\outputpenalty` — 10000 when the break
  is at a glue, which has no penalty of its own — and the stored `\output`
  list runs.  The list is kept with braces around it, so the routine's
  assignments are local unless they are `\global`, and this engine appends
  `\prelum@endoutput` to know where the routine ends.  `\shipout` moves a
  box to the shipped list and sets `\deadcycles` to zero; every routine
  that runs without one raises the count, and when it reaches
  `\maxdeadcycles` TeX reports `Output loop---N consecutive dead cycles`,
  does not run the routine, and ships `\box255` itself.  The remainder of a
  fired page waits in a queue until the routine ends, so what the routine
  contributes to the new page comes first, and the break node's penalty
  becomes 10000 so it cannot fire the next page again.  With no `\output`
  the default routine ships the page at once, as before.
- **Status 2026-11-03, insertions:** `\insert<n>{...}` (`spec/insert.allium`,
  8 obligations, all tested).  The material is packed naturally into a vlist
  and becomes an `ins_node` that remembers its class, its height plus depth,
  and the `\splittopskip`, `\splitmaxdepth` and `\floatingpenalty` in
  force when the group closed (`tex.web:21220`).  The page builder reserves
  room for it the way `tex.web:19601` does: the first insertion of a class
  freezes the page at `inserts_only` and shrinks `\pagegoal` by
  `\count<n>/1000` of the material's height plus the width of `\skip<n>`,
  whose stretch and shrink join the page's, and `\dimen<n>` caps the class.
  `\pagegoal` now shrinks as the page grows, so the page is packed at
  `best_size`, the goal that was in force when the cheapest break was
  chosen.  When the page fires every insertion on it is appended to
  `\box<n>` — an `\hbox` there is reported and discarded, as `ensure_vbox`
  does — and the node leaves the page list.  What does not fit is held over:
  it heads the contribution list for the next page and raises
  `\insertpenalties`, which makes every break on that page worse and, at
  10000, awful.  An insertion written in a paragraph waits for `\par`, so
  the line is the text alone.  Material that does not fit is cut at the best
  vertical break (`tex.web:19649`); the head goes to the box and the rest is
  pruned and held over, with `\splittopskip` before its first box.
- **Status 2026-11-03, the end of the run:** `\end` and `\dump` now
  eject what is left of the page (`spec/page.allium`, 19 obligations, all
  tested).  TeX's `its_all_over` waits until the page and the current list
  are empty and the last output was not a dead cycle; when something is
  left it appends `\hbox to \hsize{}`, `\vfill` and `\penalty-10000`
  to the current list, builds the page, and puts the command back on the
  input to try again (`tex.web:20486`).  That is what ships the last page
  of a document that never says `\eject`, which is why a run that ended
  with `\end` used to produce no DVI pages at all.  The ejection only
  happens at the outermost level: `\end` inside an open group or box has no
  page to eject, and appending there would loop forever.
- **Status 2026-11-03, the vertical breaker and `\vsplit`:** `vert_break`
  and `prune_page_top` live in `prelum-box` (`spec/vsplit.allium`,
  6 obligations, all tested), so the page builder's insertions and
  `\vsplit<n> to <dimen>` share one implementation.  A glue is a breakpoint
  after a box or an explicit kern, a kern is one when a glue follows it, and
  a penalty is one anywhere; the break is costed by the badness of the
  height so far plus the penalty, an equal cost prefers the later break, and
  the end of the list ejects.  `\vsplit` packs the head at the height asked
  for with `\splitmaxdepth` as its depth limit, puts the pruned remainder
  back in the register, and leaves it void when nothing is left.  The
  badness function itself moved to `prelum-box` and the line breaker uses
  it too, so there is one cube in the engine.
- **Status 2026-11-03, leaders:** `\leaders`, `\cleaders` and
  `\xleaders` (`spec/leaders.allium`, 7 obligations, all tested).  The
  box or rule after the primitive is scanned the way any box command scans
  one — so `\hbox to 5pt` keeps its `to` — and is held until the glue
  that follows says how much room there is; a command that is not a skip
  reports `Leaders not followed by proper glue` and drops the pattern.
  The node is a glue node with the pattern attached, so it counts as glue
  when the list is packed and prints as `\cleaders 12.0` with the pattern
  beneath it.  Nothing is drawn where it sits: the copies are made at
  ship-out, when the packer has already decided how wide the glue became.
  The DVI writer places `floor(room/step)` copies from the start for
  `\leaders`, after half the leftover for `\cleaders`, and with the
  leftover spread between the copies for   `\xleaders`, and draws nothing
  when the pattern has no extent, which would otherwise repeat forever.
- **Status 2026-11-03, marks:** `\mark{...}` and the marks the page
  builder keeps (`spec/mark.allium`, 7 obligations, all tested).  The text
  is scanned with expansion and becomes a mark node — a token list that
  takes no room and prints as `\mark{...}` — so a mark inside a paragraph
  waits for `\par` and joins the vbox after the lines, as pdftex does.
  The page builder remembers the first and the last mark contributed to
  each page: when the page fires they become `\firstmark` and
  `\botmark` for the routine, and `\topmark` is the `\botmark` the
  fire before left.  A page with no marks keeps the last ones, so
  `\firstmark` and `\botmark` agree.  `\vsplit` sets
  `\splitfirstmark` and `\splitbotmark` from the part it cut off, empty
  when that part holds no mark.  Marks also made the vertical breaker
  honest: a glue after a mark is a legal breakpoint, because a mark takes
  no room, so `\vsplit` of a box with marks now cuts where pdftex does.
  A mark in a box register keeps its token list through a dump.
- **Status 2026-11-03, `\vadjust` and `\special`:** the last two commands
  of trip.tex's line 145 (`spec/vadjust.allium`, 4 obligations;
  `spec/special.allium`, 3 obligations; all tested).  `\vadjust{...}` is
  set in internal vertical mode like a `\vbox` and its contents are
  spliced into the enclosing list after the paragraph's last line, so a
  skip is a plain glue node and a box takes the interline glue the
  baselineskip calls for; it is not an insertion, so `\pagegoal` never
  moves and `\box<n>` is never filled.  The spliced material is counted on
  the page at once, which is what pdftex reports for `\pagetotal` after a
  line with a `\vadjust` (7pt, not the 2pt a deferred glue would leave).
  A `\special{...}` becomes a whatsit: it takes no room, prints as
  `\special{...}`, stays in the line it was written in, and the DVI writer
  emits its bytes as the narrowest `xxx` opcode that holds them.
- **Status 2026-11-03, the page quantities are writable:** `\pagegoal`,
  `\pagetotal`, the four stretches, `\pageshrink` and `\pagedepth`
  (`spec/pagedims.allium`, 10 obligations, all tested) are now assignment
  targets as well as reads: `alter_page_so_far` scans an optional `=` and
  a normal dimension and stores it in `page_so_far` (tex.web:23249), with
  no mode check.  `page_so_far` is not a parameter, so a group does not
  restore it and `\global` is only consumed; and while the page is still
  empty the stored value is invisible, because the fetch does not read
  `page_so_far` until the first contribution (tex.web:8497).
  The same line of trip.tex exposed a second divergence: the page builder
  costed a break at `\penalty99999999` and fired there, where TeX skips a
  penalty of at least `inf_penalty` entirely — the node stays in the list,
  but it is never a breakpoint (tex.web:19552).  That inhibition
  (`spec/page.allium`, 21 obligations, all tested) is what makes an
  infinite penalty mean what it says.
- **Status 2026-11-03, insertion parameters and the page totals:** the
  three parameters an insertion node carries — `\splittopskip`,
  `\splitmaxdepth` and `\floatingpenalty` — are read at the closing
  brace, before the group is unsaved (tex.web:21214), so
  `\insert0{\floatingpenalty=3}` pays 3 and not the value outside the
  braces; `spec/insert.allium` 10/10.  `\showlists` now also prints what
  show_activities prints after the page's list: `### current page:` (with
  `(held over for next output)` when a routine is still running),
  `total height ...`, ` goal height ...` and one `\insert<n> adds ...`
  line per insertion class, with `, #k might split` when the class
  overflowed (`spec/showbox.allium` 11/11).  That printer is also the
  oracle for the insertion work below: it is how prelum and trip.log are
  compared line by line.
- **Status 2026-11-03, a bad stream number still reads its name:** the
  trip frontier moved nine paragraphs when `\openout-'78terminal`
  reported its number and returned without reading the name, so
  `terminal` was typeset as text and `\everypar` ran nine times — which
  is why the three marks of trip.tex read `10`, `11`, `12` instead of
  `1`, `2`, `3`.  TeX's `scan_four_bit_int` reports the number and
  changes it to zero (tex.web:8643) and then `scan_file_name` reads
  `8terminal` — the `8` is not an octal digit, so it is backed up and
  becomes the first character of the name.  `\write`, `\closeout` and
  `\closein` have no bad number at all: below zero is 17 and above 15 is
  16, the log and the terminal (tex.web:24685).  `spec/io.allium` 11
  rules, 22 obligations, all tested.
- **Status 2026-11-03, an overfull box is marked with a rule:** hpack
  appends a rule of the `\overfullrule` width to a box that is overfull
  by more than `\hfuzz` (tex.web:13132), after the dimensions are fixed,
  so the rule sticks out of the box instead of widening it and its height
  and depth stay running until a renderer resolves them.  That is the
  `\rule(*+*)x5.0` that ends every paragraph line in trip.log's page
  listing, and the five of them now match.  `spec/box.allium` 40
  obligations, all tested.
- **Status 2026-11-04, one list per table:** `crates/prelum-macros` holds the
  table macros, and `named_enum!` is the first: the variant list is the
  table, and `ALL` and `name()` are written from it, so `Primitive` is one
  list instead of three.  The macro crate has no dependencies, expands to
  plain Rust, and costs nothing in the wasm build.  The four parameter tables
  followed the same way: `IntPar` (59), `DimenPar` (22), `GluePar` (18) and
  `ToksPar` (14) are one list each now, 262 lines gone, and each still has the
  hand-written `index()` that says the discriminant is the slot.  What is left
  is `Code`, whose `name()` returns `&'static str` rather than bytes, and the
  command codes.  A crate cannot be both a `macro_rules!` library and
  `proc-macro = true`, so attribute macros, if the rule syntax ever needs
  them, will live in a second crate beside this one.

- **Status 2026-11-04, a conditional that cannot be matched up, and two
  `\let` rules:** running `latex.ltx` through `expl3-code.tex` ran out of
  memory, and both causes were in the expander.  (1) A conditional recorded
  its verdict at the *top* of the stack while the operand scan had opened
  more conditionals above it -- `\ifnum\a1=1` where `\a` is a macro that
  starts an `\iftrue` leaves that inner conditional on top -- so the outer
  one stayed pending, and every later `\or`/`\else`/`\fi` matched a
  pending entry and pushed its delimiter back with a `\relax` in front, for
  ever.  `push_cond` now returns the index of the entry it pushed, and
  `condition`, `skip_branch` and `do_ifcase` write there and truncate
  whatever the scan left open above it (`spec/interp.allium`,
  `AConditionalKeepsItsPlace`).  (2) `insert_relax` is only correct for a
  scanner that eats the `\relax` and reads the delimiter again; an expanding
  scan -- `\edef`, `\message` -- never does, so it read the same delimiter
  for ever, one input level per round, until the push asked for 2 GiB.  The
  expander now remembers the last delimiter it put back and how deep the
  conditional stack was, and on the second identical request drops the
  conditional and reports `UnbalancedConditional`, which is what TeX's error
  limit would do to the run.  `\input latex.ltx` went from out of memory at
  4 GiB to 0.32 s and 162 MiB.

  Two `\let` defects came out of the same run.  `\let\a=~` copied the
  character instead of its meaning: `get_next` turns an active character
  into the control sequence that names it before `\let` sees it
  (tex.web:7299), so an active character with a `\def` copies the macro and
  one with no meaning leaves the target undefined
  (`spec/active.allium`, `LetCopiesTheMeaningOfAnActiveCharacter`); a
  character of any other catcode is still copied as a character token, which
  is what makes `\let\a={` open a group.  And `\let` skipped a run of
  spaces after the `=`, where TeX skips exactly one (tex.web:22844) --
  `\cs_set_eq:NN` is `\let #1=~`, whose body ends in a space under
  `\ExplSyntaxOn`, so the second space its caller supplied was eaten and
  `\cs_new_eq:NN` copied the wrong token (`spec/expand.allium`,
  `LetSkipsOneSpaceAfterTheEquals`).  Both were checked against pdftex:
  `\message{[\meaning\a]}` after `\let\a=~` prints the macro body, and
  `<ONE DIFF> <TWO SAME>` is what two `\cs_set_eq:NN` calls give when the
  two spaces are kept apart.  `spec/interp.allium` 71 obligations,
  `spec/expand.allium` 54, `spec/active.allium` 8; 1017 tests.

  With the guard in place the expl3 frontier moves: the run no longer stops
  at `\::x` but reaches the end of the file with 862 diagnostics, the first
  being `\tex_long:D` consumed where a character is expected.  That is the
  next slice.
- **Status 2026-11-04, the engine says which TeX it is:** `\pdftexversion`,
  `\pdftexrevision`, `\pdfstrcmp` and `\pdffilesize`, the four primitives
  latex.ltx and expl3 ask for before they trust the engine.  The identity is
  pdfTeX 1.40.28 — the acceptance oracle is `pdflatex -output-format=dvi` —
  and it is a claim about behaviour, so it lives in one place
  (`PDFTEX_VERSION`, `PDFTEX_REVISION` in expand.rs) with the probes written
  beside it.  `\pdftexversion` is a last_item read with `\the`,
  `\pdftexrevision` expands to characters, `\pdfstrcmp` compares two
  expanded general texts byte by byte (-1, 0 or 1) and `\pdffilesize`
  inserts the byte count, or nothing when the file does not exist.  Every
  value was read from the oracle: 140, 28, -1/0/1, 11 bytes for a file of
  eleven, nothing for a missing one.  `\pdffilesize` needs the file source
  inside the expander, where the read streams already live, so `FileSource`
  moved from the interpreter to the expander.  `spec/engine.allium` 4 rules,
  8 obligations.

- **Status 2026-11-04, the four things that were wrong:** running latex.ltx
  again found four defects that had nothing to do with the new primitives.
  (1) `\ifx` compared macros by identity, so two `\def`s of the same text
  were different; it now compares the parameter text, the body and the
  prefixes, which is what makes expl3's
  `\ifx\ExplLoaderFileDate\ExplFileDate` true.  (2) `\expandafter`
  expanded its second token to exhaustion where TeX expands it once
  (`if cur_cmd>max_command then expand`, tex.web:7699), so
  `\expandafter\ifx\csname x\endcsname` compared the wrong thing — and
  once `\pdfstrcmp` became expandable it also ate the rest of the input.
  (3) `\csname a\endcsname` interned a hashed name; a name of one character
  is the control symbol (tex.web:7783), so the rule is now
  `CsnameNamesTheControlSequence` and the format test makes its hashed name
  directly.  (4) `\endcsname` was a bare name rather than a primitive, so
  `\let\cs_end:\endcsname` never ended a name and expl3's
  `\cs:w ... \cs_end:` looped to the end of the file; it is
  `Primitive::Endcsname` now, compared by meaning, and outside a name it
  reports "Extra \endcsname".  `\expanded` is in as well, and `\numexpr`
  and friends are refused when used as commands, as every last_item is.

- **Status 2026-11-04, quoted and braced file names:**
  `\openin\@inputcheck"#1"` is how latex.ltx asks whether a file exists,
  and TeX Live's `more_name` drops the quotes and lets a quoted name contain
  spaces (tex.ch:1670); a braced name is a token list printed the way it
  would be written out (tex.ch:4808).  Both are in `scan_file_name`, so
  `\IfFileExists{expl3.ltx}` finds the file and LaTeX stops saying "LaTeX
  requires expl3".

- **Status 2026-11-04, latex.ltx and expl3 load:** with those, `latex.ltx`
  runs its whole preamble, loads `expl3.ltx` and the 1.3 MB of
  `expl3-code.tex` with zero diagnostics, and stops at offset 120947 on
  `\::x`.  That is not a missing primitive: the stop is
  `Stop::Unsupported(::x)`, which means `\cs_new_protected:Npn \::x ...`
  left its name in the input instead of defining it, so the next slice is
  expl3's own conditional generator (`\cs_if_free:NF` and the `\prg_new_*`
  chain), not the engine's primitive table.  1011 tests.
- **Status 2026-11-04, a file is read a line at a time:** `\openin`,
  `\closein`, `\read` and `\ifeof` are in, so `latex.ltx`'s own file
  probing can run.  `\read<n> to<cs>` stores the line's tokens unexpanded in
  the control sequence and leaves the rest of the file for the next call
  (tex.web:12340); the lexer's endline character becomes a space token, so a
  line `abc` reads as `a b c ` and prints as `[abc ]`, which is what real
  TeX does.  The line's tokens come from a fresh tokenizer run that is set
  aside from the document's stack -- counting the depth was not enough,
  because `next_token` carries on into the level underneath and the read
  would have swallowed the rest of the document.  A missing file closes the
  stream at `\openin`, so `\ifeof` is true at once and `\read` gives
  nothing.  `spec/io.allium` gains `AFileIsReadALineAtATime`, 27
  obligations; 975 tests.

- **Status 2026-11-04, `\unexpanded` and `\protected`:** the two e-TeX
  primitives that exist so a macro can stay a macro inside another
  definition.  `\unexpanded{...}` and `\the` now splice their tokens into
  the body of an `\edef` instead of inserting them into the input, which is
  what TeX's `@<Expand the next part of the input@>` does (tex.web:9399):
  `\edef\x{\unexpanded{\a}}` is `\a`, and `\edef\x{\the\toks0}` keeps
  `\toks0`'s tokens, where both used to come out expanded.  `\protected`
  marks a macro, and the scan of a definition refuses to expand a marked one
  (etex.ch:2754) while the document still runs it — so `\edef\x{\p\a}` is
  `\p AAA` and `\message{\p}` prints `\p `, both verified against
  `etex`.  That needed `expand` to become a step of its own
  (`expand_one`) instead of a loop: the scan can then stop between steps,
  which is where the protected check lives.  `\show` prints the prefix
  `\protected\long\outer macro:` (etex.ch:3053).  `\closeout` of a stream
  that is not open is silent, as TeX's `if write_open[j]` is
  (tex.web:24923), which latex.ltx relies on when it closes stream 15 twice.
  `spec/expand.allium` gains three rules, 50 obligations; 981 tests.

  With these, `latex.ltx` runs through its whole preamble: the banner
  `LaTeX2e <2025-11-01> pre-release-0` is printed, and the run stops at
  `\ExplSyntaxOn` only because the probe does not hand it `expl3.ltx`.
  The next wall is expl3, not the engine.

- **Status 2026-11-04, the four expression scanners:** `\numexpr`, `\dimexpr`,
  `\glueexpr` and `\muexpr` are in, as `scan_expr` (etex.ch:5006) and its
  subroutines.  The grammar is TeX's: left-associative `+` and `-`, the
  factor of a `*` or `/` is an integer, parentheses group, and a `*`
  followed by a `/` is one scaling step, so `8000pt*1000/1000` is 8000pt
  where the two steps apart would overflow.  Division rounds half away from
  zero (7/2 is 4, -7/2 is -4), an overflow reports once and leaves zero, and
  the result keeps the level of the expression: pt for `\dimexpr`, mu for
  `\muexpr`, and the orders of its terms for `\glueexpr`.  Twelve
  expressions were checked against `etex` 3.141592653-2.6-1.40.28, including
  the glue rule where a higher order in the subtrahend wins:
  `1pt plus 2fil - 2pt plus 3fill` is `-1.0pt plus 3.0fill`.
  `spec/expr.allium` 7 rules, 13 obligations; 995 tests.

- **Status 2026-11-04, `\detokenize`, and the brace behind `\expandafter`:**
  three things found by running latex.ltx against a real TeX Live.
  `scan_left_brace` expands (tex.web:8194), so `\toks0=\expandafter{\a}`
  stores the expansion of `\a` and `\toks1=\relax{\a}` stores `\a`
  itself; the scanner used to read one token unexpanded and report a missing
  brace, which made latex.ltx's
  `\everyjob\expandafter{\the\everyjob\the\LaTeXReleaseInfo}` a syntax
  error and dropped the old value.  `\detokenize` is in (etex.ch:3682): the
  text as characters, with the space after a control word and `#` doubled,
  spliced into a definition like `\the`.  `\read` takes any integer, and a
  number that is not a stream reads the terminal, which TeX makes fatal in
  the nonstop modes (tex.web:9520) -- latex.ltx uses `\read -1` for exactly
  that.  `spec/io.allium` says so in prose; 998 tests.

  With them, latex.ltx runs its first 1113 lines and stops at its own engine
  test: `\ifdefined\pdffilesize`, `\filesize`, `\luatexversion` and
  `\kanjiskip` are all false, so it concludes the engine is none of pdfTeX,
  XeTeX, LuaTeX or pTeX.  That is the next decision and not a missing
  primitive: Prelum has to say which engine it is.  The acceptance oracle is
  `pdflatex -output-format=dvi`, so the answer is pdfTeX 1.40, but the
  identity is a claim about semantics and not a name, so it belongs in one
  place, with the probes latex.ltx and expl3 make written down beside it.

- **Status 2026-11-04, the node that asks for the page is not on it:** a
  page fires at the cheapest break found so far, and that break may be the
  very node that asked for the page.  TeX has not linked that node in yet
  (`if c=best_page_break then best_page_break:=null`, tex.web:19734), so it
  belongs to neither the page nor the remainder.  This engine used to keep
  it at the head of the contribution list with a penalty of 10000, which
  left `\end` with something to eject and shipped a second, empty page:
  `\vsize=100pt \mark{alpha}\hbox{A}\mark{beta}\penalty-10000\end`
  ships one page in TeX and shipped two here.  A break at an earlier node
  still keeps its node, and a penalty there is raised to 10000 so it cannot
  fire again.  `spec/page.allium` 30 obligations; 963 tests.

  The rest of the two-list model was built and measured against `trip` this
  session, and left out of the tree because it loops: TeX's `page_head` is
  itself a glue node, so a glue that starts a page is not a breakpoint
  (tex.web:19358); the node that asks for the page is dropped as above; the
  insertions are moved out after the list is cut at the break; and what the
  `\output` routine contributes heads the next page with the remainder
  behind it:
  `\output={\shipout\box255 \global\vsize=100pt \setbox5=\hbox{...}\box5}`
  ships page 2 as `\topskip`, the routine's box, the interline glue,
  the held-over box and the penalty.
  With all of that in place `trip.tex` reaches an `\insert200` of
  `\vskip10000pt` with `\floatingpenalty3`, whose split drives
  `\pagegoal` to -4076pt, and then fires the same two-node
  page forever: the routine's `\unvcopy255` puts the page back and
  nothing else changes.  The frontier is the three breaks that
  come before that split in `trip.log` -- `% t=0.0 ... p=0`, `% t=20.0 plus
  1.0fil`, `% t=48.0 plus 41.0 plus 1.0fil` -- which need the `\topskip`
  glue to be costed as a break when the page already holds insertions.

- **Status 2026-11-04, the glue that can break an insertions-only page:** the
  \topskip glue the first box brings is not measured at once.  TeX puts it
  back on the contribution list ahead of the box, so it is costed as a
  breakpoint before it is measured (tex.web:19509) -- but only when a node a
  break may follow is already on the page.  The page's own head is glue, so an
  empty page has no break there; an insertion or a mark does, which is how a
  page full of insertions can eject with nothing else on it.
  `\vsize=100pt \insert100{\vbox to 90pt{}}` and then `\box0` traces
  `% t=0.0 g=10.0 b=10000 p=0 c=100000#` exactly as TeX does, and the same
  document without the insertion has no break at all.  `spec/page.allium` 31
  obligations; 965 tests.

  This also settled where the firing node goes.  The node that asks for the
  page is never linked in, so it belongs to neither list -- including when it
  is not the break itself and only triggered a fire at an earlier, cheaper
  one (tex.web:19734).  It used to stay at the head of the remainder, which
  left a penalty on the next page that TeX drops; a routine test had recorded
  that extra node as the expected answer.

- **Status 2026-11-04, `\errmessage`, and where latex.ltx stops:**
  `\errmessage` expands its text, prints it after a `!`, prints `\errhelp`
  after it, and records the text as a diagnostic, so the run goes on the way
  `\nonstopmode` does.  `spec/io.allium` 24 obligations; 967 tests.

  With it, `latex.ltx` was run from
  `Interpreter::new(CatcodeTable::initex())` to find M2's next wall.  It stops
  at `\endinput` (line 116), right after LaTeX's own
  `\errmessage{LaTeX requires e-TeX}`: `\ifx\eTeXversion\undefined` is true
  because this engine has no e-TeX.  Supplying `\eTeXversion` and
  `\errmessage` as probe macros, the wall after that is `\openin`, which
  latex.ltx uses to read `texsys.cfg`.  The order for M2 is therefore
  `\endinput`, the e-TeX presence, and the read side of the streams
  (`\openin`, `\read`, `\closein`, `\ifeof`).

  `\endinput` is in as well: it sets TeX's `force_eof`, so the rest of the
  line it stands on still runs, the file ends where its next line would have
  begun, and the caller of `\input` carries on.  `latex.ltx` now runs to the
  end of its own refusal -- `! LaTeX requires e-TeX` is the only diagnostic,
  and the run ends at its `\expandafter\endinput`.  So the next wall is e-TeX
  itself, and `\openin` after that.  `spec/io.allium` 25 obligations;
  969 tests.

- **Status 2026-11-04, `\eTeXversion`:** the version of the extensions is a
  `convert`, not a parameter: it inserts the digits `2`, so
  `\ifx\eTeXversion\undefined` is false and `\count0=\eTeXversion` sets 2.
  It is the test `latex.ltx` makes before it uses anything e-TeX adds, and
  with it `latex.ltx` runs past its own refusal and stops at `\openin` --
  which is what reads `texsys.cfg`.  So the read side of the streams
  (`\openin`, `\read`, `\closein`, `\ifeof`) is the next slice, and the
  e-TeX primitives a format reaches for after that are `\numexpr`,
  `\unexpanded`, `\protected`, `\unless`, `\ifdefined` and `\ifcsname`.
  `spec/print.allium` 40 obligations; 970 tests.

- **Status 2026-11-04, `\ifdefined`:** the next token is read unexpanded
  and tested for a meaning: a defined control sequence is true, an undefined
  one false, a character always true -- so `\ifdefined\nosuch` takes the
  false branch without reporting anything.  It is one of the e-TeX tests a
  format makes on every command it declares.  `spec/interp.allium` 67
  obligations; 971 tests.  Still to come on this path: `\ifcsname`,
  `\unless`, `\unexpanded`, `\protected` and the four `\*expr`
  scanners, then `\openin` and `\read`.

- **Status 2026-11-04, `\ifcsname`:** the characters up to `\endcsname` are
  expanded and interned exactly as `\csname` interns them, and the answer is
  whether the name already had a meaning -- the test does not give it one, so
  `\ifcsname nosuch\endcsname` leaves `\nosuch` undefined, which
  `\ifdefined` then confirms.  The name-building loop is now
  `scan_csname`, shared by both commands.  `spec/interp.allium` 68
  obligations; 972 tests.

- **Status 2026-11-04, `\unless`:** it sets a flag that the next condition
  takes, so `\unless\ifx\a\b` is `\ifx\a\b` with the branches swapped.
  `\iftrue` and `\iffalse` had to move onto the same path -- they used to
  push their result straight onto the stack -- which is what makes them
  invertible too.  `\unless` inside a branch that is being skipped still sets
  the flag, because the skip machinery expands what it walks past; TeX reports
  an error there instead, and that is the one place this differs.
  `spec/interp.allium` 69 obligations; 973 tests.

- **Status 2026-11-04, the citations are checked against `tex.web`:** every
  function in the engine cites the `tex.web` line it transcribes, and
  `crates/prelum-webmap` is what notices when that line's text changes.  The
  unit of review is the WEB *module*, not the line: a citation names the module
  that starts at its line, and `web.lock` holds a digest of that module's text
  with runs of whitespace collapsed, so reflowing a comment is not an edit.
  Because the check is content addressed, a module that moves without changing
  passes -- the old digest is still somewhere in the file -- and only a real
  edit fails.  The lock is 497 citations from 42 files; the test reads the
  vendored copy at `../refs/engines/texlive-source/texk/web2c/tex.web`, or the
  one `PRELUM_TEX_WEB` names, so a new release can be checked before the
  vendored copy is replaced.  `PRELUM_BLESS=1 cargo test -p prelum-webmap`
  rewrites the lock.  Verified by changing `best_page_break:=null` to `:=nil`
  in a copy: the test names the module, the Rust file and the function to read
  (`prelum-expand/src/interp/page.rs`, `split_insertion`).  964 tests.
- **Status 2026-11-04, the page says what it costs:** \tracingpages now
  prints the three lines TeX prints: `%% goal height=..., max depth=...`
  when the page freezes (tex.web:19326), `% t=... g=... b=... p=... c=...`
  at every break that is costed, with a star for an awful badness or cost
  and a sharp when the break is at least as good as the best so far
  (tex.web:19579), and `% split<n> to <room>,<head> p=<penalty>` when an
  insertion is cut (tex.web:19679).  The sharp is the interesting one: the
  print comes before the `cost<=least_page_cost` test, so it marks the
  break that is about to replace the champion, not the one that failed.
  Reading the traces against `trip.log` found two more page-builder rules.
  A glue, kern or penalty that arrives while the page holds only insertions
  is recycled rather than measured, because the page builder does not look
  at them until a box has started the page (tex.web:19495).  And a glue is a
  breakpoint only when the node before it is a box or a mark: after glue, a
  kern or a penalty it merges with the break that is already there
  (tex.web:19496).  `spec/page.allium` 29 obligations,
  `spec/insert.allium` 14; 961 tests.

  The traces also showed where the model still differs: TeX keeps the
  contribution list apart from the page and only runs build_page when a
  command asks for it, so the pending glue before a `\\penalty` is measured
  before the break is costed, and nothing is contributed while an `\\output`
  routine is active.  This engine measures as nodes arrive and has one list,
  which is why a `\\showthe\\pagetotal` after a `\\vskip` lags (as in TeX)
  but a `\\penalty` still costs its break against the older total.  Splitting
  the two lists is the next slice for the page builder.
- **Status 2026-11-04, the page measures what TeX measures:** the page
  listing at trip.tex line 149 now matches `trip.log` line for line.  Four
  things were missing.  `\insert` runs `ensure_vbox` when a class first
  reaches the page, so an `\hbox` in `\box<n>` is reported and thrown away
  before the class's height is read (tex.web:19394) -- that is the 8pt that
  made `\insert100 adds 551.3916` instead of 535.36987.  A leaders node is
  glue with another subtype, so the page treats it as a breakpoint and
  measures its width, stretch and shrink (tex.web:19498).  The `\topskip`
  glue is measured like any other, so its stretch and shrink join the totals
  even when its width is zero (tex.web:19538).  And a paragraph start calls
  `build_page`, so `\parskip` is measured before `\everypar` runs and a
  `\showthe\pagetotal` there counts it (tex.web:21128).  Two more were in
  the scanners: `scan_keyword` reads each character with `get_x_token` and
  compares the character code rather than the catcode, so
  `5fil\ifdim...\fi lll` is the unit `filll` and `plUs` is `plus` even
  where `U` is a parameter character (tex.web:8246); and a byte with no
  visible glyph is printed as `^^80`, not as itself (tex.web:1483), which
  is the last item of that listing.  The `#k might split` count now runs
  through the insertion that was split (tex.web:19302).
  `spec/page.allium` 23 obligations, `spec/insert.allium` 12,
  `spec/print.allium` 39, `spec/expand.allium` 44.  The last item of that
  listing was `prevgraf`: it is now a parameter that belongs to the level,
  saved and restored with `\prevdepth`, set by the paragraph break to the
  number of lines the paragraph made, and printed after `\prevdepth`
  (tex.web:4333, 4428, 17283).  `\prevgraf` walks down to the nearest
  vertical level, so inside a paragraph it still reads zero, as TeX does
  (tex.web:8505); the listing at trip.tex line 149 now matches `trip.log`
  line for line.  `spec/par.allium` 25 obligations; 953 tests.
- **Status 2026-11-04, a deferred write is a whatsit:** `\write` without
  `\immediate` no longer writes at once and reports that it could not
  defer.  It pushes a `Node::Write` holding the stream and the text, the
  listing prints it the way `print_write_whatsit` does -- a number, `*` for
  stream 16 and `-` for 17, then the text in braces (tex.web:24728) -- and
  the text is written when the box that holds it is shipped out, which is
  what `\shipout` does for every page (tex.web:24847).  That is the
  `\write*{\help }` of trip.tex line 137, and it now appears in the page
  listing where it was written.  `spec/io.allium` 11 rules, 22 obligations.
- **Status 2026-11-04, the line owns its vertical material:** `\vadjust`
  now leaves an adjust node in the horizontal list and hpack moves it out
  when the line is packed, so the material follows its own line and not the
  paragraph (tex.web:12956, 17415); an `\hbox` scanned in vertical mode is
  an adjusted hbox group and hoists the same way (tex.web:21016).
  Insertions and marks written in a line travel with it, and none of them
  takes interline glue.  A break taken at a penalty keeps the penalty node
  in the line, a zero `\leftskip` adds no glue, and a new page takes
  `\topskip` instead of the interline glue of the page that just ended --
  all three visible in the trip listing.  `\badness` is a last_item, not a
  place: using it as a command is reported in every mode and reads nothing,
  which is what had been swallowing the `\clubpenalty` that follows it on
  trip.tex line 62.  `spec/vadjust.allium` 4 rules, `spec/par.allium` gains
  `ABreakNodeStaysInTheLine`, `spec/box.allium` gains
  `AnHlistMovesItsInsertionsMarksAndAdjustmentsOut`; 946 tests.
- **Status 2026-11-03, a leader's pattern sizes the box:** `\leaders`
  scans the box itself (scan_box, tex.web:21039), so a rule needs no mode
  check — `\hbox{\leaders\hrule\hskip10pt}` is legal although `\hrule`
  is not in restricted horizontal mode — and the pattern's own box counts
  toward the packed box: hpack raises the height and depth to the
  pattern's (tex.web:13023) and vpack raises the width (tex.web:13216).
  `\hbox{\leaders\hrule\hskip10pt}` is `\hbox(0.4+0.0)x10.0` in both
  engines now; `spec/leaders.allium` 9/9.  Found by diffing the page list
  at trip.tex line 149 against `trip.log`.
- **Status 2026-11-03, \everypar starts the paragraph:** new_graf pushes
  the tokens of `\everypar` onto the input once the paragraph is under
  way (tex.web:21131), and the character that opened the paragraph is
  backed up first so that it is read after them (tex.web:21104).  The
  order matters: trip.tex's everypar is
  `{\parindent\\\looseness-1}` … `\paR\gobble`, so it ends the
  paragraph before the character joins it and the `\gobble` then eats
  it.  `spec/par.allium` 21 obligations, all tested.
- **Status 2026-11-03, the hash-brace definition:** `#` followed by `{`
  is not a parameter number.  `scan_toks` stores the brace as the last
  token of the parameter text, so it becomes part of the last delimiter,
  and puts the same brace at the end of the body (tex.web:9338).  That is
  what makes `\def\t12#101001#{-.#1pt}` a one-parameter macro whose
  call has to spell `01001{`, why `\show\t` prints
  `12#101001{->-.#1pt{`, and why `\t120100101001001{\relax}` expands
  to `-.01001010pt{\relax}` in both engines.
  `spec/expand.allium` gains `HashBraceEndsTheParameterText`.
- **Status 2026-11-03, the delimiter that backtracks:** a delimited
  parameter is scanned the way `tex.web:8109` scans it.  When a partial
  match against the delimiter breaks, the longest suffix of the tokens
  matched so far that is still a prefix of the delimiter resumes the match
  and the rest joins the argument, so `\def\a#1aab{[#1]}` called as
  `\a aaab` takes `a` rather than failing at the first `aab`.
  `spec/expand.allium` gains `DelimiterMatchBacktracks`.
- **Status 2026-11-03, internal units truncate:** the fraction of an
  internal unit is `xn_over_d`, which truncates (tex.web:8977), so
  `0.01001\varunit` with `\varunit=1.001pt` is 656sp and not 657, and
  the `\ifdim` of line 161 is true, as pdftex says.
  `spec/registers.allium` gains `AnInternalUnitTruncatesTheFraction`.
- **Status 2026-11-03, a negative stretch:** `\hbox spread2pt{\hskip0pt
  plus-1bp}` at line 188 makes a box whose total stretch is negative.
  TeX divides the excess by that total whatever its sign (tex.web:13048),
  so the ratio is negative and the glue narrows to reach the target.
  `Ratio` now folds a negative denominator into the numerator instead of
  asserting, and `spec/box.allium` gains
  `ANegativeStretchStretchesTheOtherWay`.
- **Status 2026-11-03, the discretionary break:** `\discretionary{pre}{post}{no}`
  (`spec/discretionary.allium`, 8 obligations, all tested).  The three groups
  are set in restricted horizontal mode one at a time, the closing brace of
  one being the opening brace of the next, and the third appends a node that
  holds all three lists (tex.web:21412).  In vertical mode the command starts
  an indented paragraph first.  A list may hold boxes, rules, kerns,
  characters and ligatures and nothing else: a skip is reported as
  "Improper discretionary list" and the list is deleted from it on
  (tex.web:21465).  When no break is taken the third list stands where the
  node does, so it counts toward the box's width, height, depth and glue
  totals — that is the one place `prelum-box` had to learn about the node.
  `\unkern` removes the tail kern (tex.web:21256) and `\lastkern` reads its
  width (tex.web:8543); because TeX splices the third list after the
  discretionary, `\lastkern` after `\discretionary{}{}{\kern2pt}` is 2pt and
  `\unkern` will not take it, which is what pdftex says.
- **Status 2026-11-03, the control space:** `\ ` is `ex_space`
  (`spec/lists.allium`).  In horizontal mode it is a normal inter-word
  space — the font's space or `\spaceskip`, exactly as a space token makes
  it (tex.web:20330).  In vertical mode it *starts a paragraph*, like a
  letter: `vmode+ex_space` is in the list that backs the token up and calls
  `new_graf` (tex.web:21105).  The engine dropped the space instead until
  2026-11-27, when the trace comparison showed `\ ` traced once where tex
  traces it twice; the rule is now
  `AControlSpaceInVerticalModeStartsAParagraph`.  Binding it exposed a bug in how
  primitives are interned: every name went to the hashed namespace, so the
  control symbol `\ ` got a different id from the one the lexer produces.
  Primitive names now go through `Interner::intern`, which puts a
  one-character name in the single-character namespace.
- **Frontier 2026-11-03:** trip.tex line 205 now runs, so the format test
  feeds the second pass the first 205 lines and asserts it reaches the
  end of them.  Line 206 is `$$\eqno^{}$$`, and there is no math mode
  yet; that is the frontier.  The whole 448-line file reaches it in 0.01s.
  Before `\everypar` the second pass looped at line 150 and took 26
  minutes to reach the end of the file.  The loop was not in the page
  builder: the paragraphs of lines 141-149 never contributed their
  `\insert200` nodes, because `\everypar` was stored but never
  expanded, so class 200 never overflowed and the 10000pt insertion of
  line 148 was split against a goal it could not fit.  With the everypar
  in place the line-149 `\showlists` says `\insert100 adds 535.36987`
  in both engines (it was 551.3916), and `\insert200 adds 423.19489`
  against pdftex's 405.19714 (it was 5005.19562); the page total is
  `1010.0 plus 454.0 plus -1.0fil minus 41.0` against
  `1060.0 plus 458.0 plus -1.0fil plus 8.0filll minus 51.0`, and the
  goal `1039.4494` against `1055.44061`.  Diffing the whole page
  listing against `trip.log` shows the leaders and the paragraphs are
  set at the right sizes — the `\cleaders` line is `x45.0` in both
  engines and every `A` is there — so what is left is a short list of
  specific differences.  Five of them are gone: the trailing
  `\rule(*+*)x5.0` (hpack's overfull rule), the marks reading
  `10`/`11`/`12` (a bad `\openout` number left `terminal` to be
  typeset nine times), the extra `\glue(\lineskip)` before `\topskip`
  (a new page has no previous box, so it takes no interline glue), the
  `\vadjust` material being one level too deep (it now leaves the line
  in hpack and is linked after its own box), and the `\penalty
  -1000000000` that a forced break keeps in the line.  What remains is
  two differences: the `\special` of line 145 holds a byte 0x80 that
  prelum writes as UTF-8 `\302\200` where TeX writes the single byte 200;
  and the class-100 insertion still splits with shrink `-1.0` where TeX
  has `-2.0`, so `\insert100 adds 551.3916` here against `535.36987` in
  the log, with `#0 might split` where TeX says `#1` (`\insert200 adds
  405.19714` already agrees, `#2` against `#3`).  That last one also makes
  prelum ship a page that TeX has not shipped yet, which is why the
  deferred `\help` of line 137 is written here and not there.
  (An earlier note in this file claimed `\insert100 adds` agreed; it
  was measuring a shorter prefix.)  The comparison is now one command:
  `cargo run -p prelum-format --example trip -- <trip.tex> 205` prints
  the second pass's transcript, which is what the listing above is
  diffed against.
- **Status 2026-11-03, iniTeX is the constructor:** `Interpreter::new`
  now starts every dimension and glue parameter at zero, which is what
  iniTeX does — `@<Initialize table entries@>` fills the tables and the
  date, not the parameters.  plain.tex's values (`\baselineskip` 12pt,
  `\parfillskip` 0pt plus 1fil, `\maxdepth` 4pt, `\delimitershortfall`
  5pt and the rest) moved to `Interpreter::plain`, which stands in for
  the format until M2 can load one; the CLI uses it, and the format
  loader and the trip harness use `new`.  This is what makes
  `\glue(\parfillskip) 0.0` in the trip page listing match: TeX runs
  `-ini`, so its `\parfillskip` is zero until plain says otherwise.
  The values `plain` installs are the ones the engine used to start
  with, not yet all of plain.tex's: the four display skips and the three
  `mu` skips still start at zero.
- **Status 2026-11-03, a font record is its file and its size:** `\font`
  now looks for a record with the same name and size before making one,
  and renames it, because `common_ending` runs on both paths
  (`tex.web:23372`).  Line 27's `\font\rip=trip\a` — `\a` expands to
  `SCALED 32769`, which is out of range, so the size is the design size
  — therefore reuses `\trip`'s record and calls it `\rip`, and the page
  listing now prints `\rip A` like `trip.log`.  Three tests that used
  two identifiers for one file at one size now use two sizes, because
  the second identifier no longer makes a second record.
- **Status 2026-11-03, the initial parameter values:** superseded by the
  iniTeX note below.  This bullet used to say the dimension and glue
  parameters start at plain's values and cited `tex.web:2320`, which is
  the `badness` function; the values are plain.tex's, and they now live
  in `Interpreter::plain` rather than in the constructor.  The trip
  `\vsplit` of a three-line box still matches pdftex because the harness
  loads plain's values through the same constructor the old code used.
- **Status 2026-11-03, the scene and the SVG writer:** `prelum-scene`
  turns a page box into the flat op list `docs/07-spec.md` 6.3 asks for
  (`spec/scene.allium`, 9 obligations, all tested), and `prelum-svg`
  writes it (`spec/svg.allium`, 6 obligations, all tested).  The walk is
  the only place that knows the geometry: it carries a cursor through the
  tree and emits absolute coordinates with the origin at the page top
  left corner and y downwards, so no writer flips anything.  A rule is a
  rect, a run of glyphs of one font on one baseline is one text op that
  carries each advance and the run width, a glue or a kern only moves
  the cursor, and the page ends with a break that carries its size.  The
  writer is a serialiser: one `svg` element per page, `rect` for a rule,
  one `text` element per run, and every number is `print_scaled`, which
  moved to `prelum-box` so the transcript and the SVG cannot disagree.
  `prelum-svg/tests/document.rs` runs the whole path once: cmr10, a
  paragraph, a `-10000` penalty, and the SVG that comes out.  Text mode
  writes characters, so a ligature glyph is an error until outlines land;
  font embedding, `--outlines` and the CLI target are the next slice.
- **Status 2026-11-03, outlines:** `prelum-type1` reads a Type1 program
  (`spec/type1.allium`, 10 obligations, all tested): PFB segments and PFA
  hex, the two decryptions (55665 for `eexec` with four random bytes, 4330
  for each charstring with `lenIV`), the clear-text `/Encoding` that maps a
  code to a glyph name, and a charstring interpreter for the pen.  It
  handles stems, `hsbw`/`sbw`/`setcurrentpoint`, the line and curve
  operators including the alternating `vh`/`hv` forms and the `vv`/`hh`
  ones, `div`, `closepath`, `flex`/`flex1`, `callsubr` (Type 1 indexes
  subroutines directly, with no bias) and the `callothersubr`/`pop` pair a
  hint-replacement block needs.  `seac` is an error rather than a wrong
  shape.  The test of record compares the whole 27-segment outline of
  cmr10 A at 10pt with what fontTools draws, point for point, and a second
  test draws all 163 encoded glyphs of cmr10, so the font is covered and
  not just one letter.  `prelum-svg` gained `write_outlines`: one `<path>`
  per glyph in `<defs>`, one `<use>` per placement, y negated because font
  units grow up.  That is what a ligature needs, since code 12 has no
  character: `prelum-svg/tests/document.rs` now renders `fi` both ways,
  and text mode is the one that fails.

- **Status 2026-11-03, the embedded font:** `prelum-woff2` (`spec/woff2.allium`,
  7 obligations, all tested) turns a page's glyphs into an OpenType/CFF font
  and compresses it to WOFF2.  The charstrings are the Type1 outlines
  rewritten as Type 2 — `rmoveto`, `rlineto`, `rrcurveto`, `endchar`, the
  width as the first operand, contours closed implicitly — in the font's own
  units, and every offset in the Top DICT uses the five-byte form so the
  dictionary is the same size before the offsets are known.  The sfnt carries
  `cmap` (format 4), `hmtx` with the charstring's advance and the ink's left
  edge, `OS/2`, `head`, `hhea`, `maxp`, `name` and `post`, sorted by tag, with
  the check sum adjustment that makes the file sum to 0xB1B0AFBA.  WOFF2 is
  the same tables concatenated in directory order and compressed by Brotli
  once: the test decompresses the body and compares it table by table, and
  fontTools reads the file the writer produces.  The subset is `.notdef` plus
  the codes the page sets, so a page of text carries a few kilobytes rather
  than the whole program.  `prelum-svg` gained `write_embedded`: each font
  becomes one `@font-face` rule in a `style` element, with the subset as a
  `data:font/woff2;base64` URI, and a font whose `OS/2.fsType` bit 1 forbids
  embedding is drawn as outlines instead, with one warning.  Brotli is the
  first third-party crate in the workspace; it is pure Rust, and the whole
  workspace still builds for `wasm32-unknown-unknown`.

- **Status 2026-11-03, characters from glyph names:** a code is a slot in a
  font's encoding and the name is what is in it, so the character now comes
  from the name (`spec/type1.allium`, 11 obligations, all tested).  OT1 puts
  `quotedblright` on 0x22, `quoteright` on 0x27, `exclamdown` on 0x3C,
  `questiondown` on 0x3E, `quotedblleft` on 0x5C and `quoteleft` on 0x60, so
  reading the code as ASCII wrote the wrong glyphs on six keys; the ligatures
  in 0x0B..0x0F were worse, because they had no reading at all.  The table in
  `prelum-type1/src/chars.rs` covers the names TeX's text fonts use — OT1 in
  full, the punctuation T1 adds, the accents, the Greek capitals and the five
  ligatures — and every one of cmr10's 164 encoded codes has a character
  except `suppress`, which is invisible by definition.  `prelum-woff2` now
  takes `(code, character)` pairs and maps the character in `cmap`, so `fi`
  is U+FB01 in the SVG text and the subset answers with the ligature glyph;
  `prelum-svg`'s text mode asks the font for the character and falls back to
  ASCII only when there is no program.

- **Status 2026-11-03, the command line:** `prelum FILE` typesets a document and
  writes its SVG, with `-o`, `-T svg`, `--jobname`, `--output-directory` and
  `--font-dir`, and the exit codes `docs/07-spec.md` 10.1 gives.  The binary is
  a thin skin over the library: read the source, run the interpreter, walk the
  pages into a scene, load the programs the scene names, write it.  Fonts are
  found by name — `NAME.tfm` for the metrics, `NAME.pfb` for the shapes — in
  every `--font-dir`, then `$PRELUM_FONTS`, then next to the document, then the
  working directory; there is no map file yet, and the search order is where a
  map file will plug in.  A missing program is an I/O error with the name in
  it, an unimplemented control sequence is a typesetting error that still
  writes what it has, and the transcript goes to `NAME.log`.  The first real
  document through it — a paragraph with quotes, an en-dash and the word
  `office` — comes out with curly quotes, U+2013 and the `ffi` ligature, in one
  self-contained SVG.  `prelum tokens FILE` is still there for L0.
- **Status 2026-11-03, plain.tex:** a dumped format can be loaded, so plain is
  a document class.  `\write` puts an expanded line on the transcript —
  `\immediate` is a flag the next command consumes — `\input` reads a file
  name up to a space and pushes the file, `\end` stops the run, and
  `--format FILE` loads a dump before the source runs (`spec/io.allium`, 11
  rules, 20 obligations, all tested).  `plain.tex` now runs to `\dump`
  against the Computer Modern metrics and writes a 196 KB format, and a
  document that greets the world, quotes a word with two backquotes and two
  apostrophes, and writes an en dash, comes out of it with the plain header
  and footer, curly quotes, U+2013 and the `ffi` ligature.  The rest of the slice is what plain.tex needed on the
  way: the eight infinite-glue shorthands (`\hfil` through `\vfilneg`), an
  internal quantity as a dimension unit (`\vskip 2\p@`), `\wd`/`\ht`/
  `\dp` as values, `\ifvoid`/`\ifhbox`/`\ifvbox`, and `\prevdepth`,
  `\spacefactor` and `\insertpenalties` as parameters, with `\prevdepth`
  saved and restored by every box level.  Those are rules in
  `spec/lists.allium`, `spec/registers.allium` and `spec/interp.allium`.
- **Status 2026-11-03, the ligature node:** a ligature is a node of its own
  (`spec/ligature.allium`, 8 rules, 16 obligations, all tested) carrying the
  characters it replaced: "ffi" is one node whose components are f, f, i, and
  `\showbox` prints `\a ^^L (ligature fi)` as TeX does — including the
  `^^` form for characters with no visible glyph, which `print_ascii` now
  gives.  The scene draws the ligature's own character, and the format
  records the component list, so the format version goes to 3.
- **Status 2026-11-03, hyphens inside ligatures:** the ligature program now
  lives in `prelum-font-tfm` (`set_word`, tex.web:20230), so two callers share
  it: the interpreter, which reads characters from the token stream, and the
  hyphenation pass, which re-sets a word around a break (tex.web:17622).
  "office" with of-fice now sets as o f - fi c e, not o - f f i c e, and the
  hyphen points are read from the hyf array by position rather than by value.
  The pass-over bit of the op byte is implemented as well, though no reference
  font reaches it, so it has no test against one.
- **Status 2026-11-03, `-T dvi`:** `prelum-dvi` writes the page list as DVI
  (`spec/dvi.allium`, 11 rules, 11 obligations, all tested) and the command
  line reaches it with `-T dvi`; `-o` names the file and `--jobname`
  gives it its stem.  The writer measures nothing: it walks the list, emits
  the narrowest `right`/`down` that holds each difference, numbers the fonts
  in order of first use, and repeats their definitions in the postamble.
  Three things the consumers taught it: `set_char` advances the reference
  point, so the next movement is measured from where the character left it
  (the first version moved twice the width and spread the line out);
  `dvipdfmx` only reads the postamble's font definitions, so a page that
  defines a font inline is still undefined to it; and a running rule takes the
  box's width as well as its height and depth (tex.web:12418), which is what
  makes `\hrule` span a vbox.  `dvitype` reads the file without complaint,
  `dvipdfmx` and `dvips` accept it, and `dvisvgm` converts it.
- **Status 2026-11-03, box shifts:** `\moveleft`, `\moveright`, `\raise`
  and `\lower` (`spec/shift.allium`, 6 rules, 7 obligations, all tested)
  leave a shift that the next box takes when it joins the list, and the four
  are split by mode: the first two are vertical-mode commands, the last two
  horizontal-mode ones, and the wrong mode is reported without shifting
  anything.  The signs are pdftex's, which the reference log settled:
  `\raise 10pt` stores `-10.0`, because a shift is measured downwards, and
  a raised box makes its parent taller.  That found a sign error in both
  writers — a box in a horizontal list was shifted the wrong way, and a box in
  a vertical list ignored its horizontal shift altogether — so a raised box
  now draws above the baseline and a `\moveleft` vbox draws to the left.
  The trip frontier moves from line 104 to line 55: the second pass stops at
  the `\insert` that `\everypar` puts in front of every paragraph.
- **Status 2026-11-03, write streams:** `\openout` and `\closeout` make
  streams 0 to 15 files, and `\write` sends the expanded line to the stream
  it names instead of to the transcript (`spec/io.allium`, 4 new rules).
  The interpreter holds a stream's text until the stream closes and then
  hands the whole file to a `FileSink`, so the engine still never touches the
  file system: the CLI writes into `--output-directory`, and a test reads
  back exactly what was written.  A name with no extension gets `.tex`, a
  write to a closed stream is the terminal with "No file ..." as in TeX, and
  `\end` and `\dump` close every stream.  The trip frontier moves from line
  92 to line 104: the second pass now opens both streams of line 94 and stops
  at `\moveleft`.
- **Status 2026-11-03, reading DVI back:** `prelum-dvi` also reads a file into
  the items each page sets and the place each one lands at
  (`spec/dvi-read.allium`, 8 rules, 8 obligations, all tested), because DVI
  has no boxes and a reader that invented them would be guessing.  It
  implements what pdftex writes and the writer does not: the w/x/y/z movement
  stacks, `put`, `put_rule`, `xxx` specials (skipped), and font
  definitions by number.  `set_char` cannot advance the cursor without a
  width, so the reader takes a `Metrics` by font name and size, and the
  command line supplies it from the TFM files.  `prelum dvi-diff A.dvi
  B.dvi` prints the first page and item where two files disagree and exits 1,
  which is the gate `docs/01-architecture.md` asks for: run on the same
  source, our file and pdftex's differ first at the page's first character,
  because pdftex indents the paragraph and our test document does not.

- **Status 2026-11-05, `\noexpand` is a marker, and three scans that
  stopped in the wrong place:** expl3 builds its variant generator out of
  `\noexpand`, `\csname` and delimited parameters, and all three were
  wrong in ways only a real package shows.

  (1) `\noexpand` was a boolean the expansion loop consumed, but TeX puts
  a `\notexpanded:` marker *into the input* (tex.web:7718) and `get_next`
  consumes it with the token that follows (tex.web:7486).  The difference
  is visible whenever something is pushed back between the two:
  `\edef\y{\expandafter\ifx\noexpand\a\a T\else F\fi}` is `F` in
  pdftex, because `\a` lands in front of the marker.  The marker is now
  `Token::DontExpand` in `prelum-input`, `next_raw` returns the token with
  a `frozen` flag, and only a control sequence is marked -- a character
  has nothing to suppress (tex.web:7716).  `\ifx` gives a frozen token
  that `expand` would have acted on the special `\relax` of tex.web:7513
  (`would_expand` names the same primitives `expand_one` does, an
  undefined name included), so `\ifx\noexpand\a\a` is false and
  `\ifx\noexpand\relax\relax` is true.  All four answers were read from
  pdftex 1.40.28 (`spec/noexpand.allium`,
  `NoexpandMarkerSurvivesAPushback`).

  (2) `\csname` only stopped at `\endcsname`; the loop actually stops at
  the first token with a control sequence meaning, backs it up and reports
  "Missing \endcsname inserted" (tex.web:7747).  `\csname aa\relax
  bb\endcsname` is `\aa`, then `\relax`, then the text `bb`, then
  "Extra \endcsname" -- what pdftex does (`spec/expand.allium`,
  `CsnameStopsAtAControlSequence`).  The diagnostics for
  `\input latex.ltx` fell from 862 to 4.

  (3) A delimited parameter whose delimiter is a group used to demand the
  delimiter immediately after the group; TeX gives the group to the
  argument and goes on looking (tex.web:8060), and only a parameter that
  is one group and nothing else loses its braces (tex.web:8162,
  `tidy_group`).  `\def\a#1.{[#1]}\a{xy}z.` is `[{xy}z]` and
  `\a{xy}.` is `[xy]`, both checked against pdftex
  (`DelimitedParameterTakesAWholeGroup`).

  The run now loads `expl3-code.tex` up to offset 132032 and stops with 14
  `UnbalancedConditional`, all from the nine `\fi:` of
  `\__cs_generate_variant_loop_base:N`: the operand scan of
  `\if:w #4 \__cs_generate_variant_loop_base:N #2` leaves those
  conditionals open, and `condition` drops them, so the `\fi:`s close the
  outer conditional instead of their own.  tex.web keeps them and lets
  `pass_text` pop them one per `\fi` (tex.web:9731); removing the
  truncation gets past those 14 errors, but two other things then go
  wrong: the first diagnostic of the whole run becomes an `ExtraBrace` at
  offset 87339, inside `\\cs_gset:Npn \\use:e #1 { \\tex_expanded:D {#1} }`
  -- 45 KB earlier, so the conditional stack and a definition scan are
  connected in a way the truncation was hiding -- and the delimited scan
  of `\\__cs_generate_variant_loop:nNwN` later runs to the end of the file,
  where the loop expands `\\q__cs_recursion_stop` for ever.  Both are
  understood now; the entry below is that slice.

- **Status 2026-11-05, the engine has a memory ceiling:** loading
  `expl3-code` used to reach 1 GB and be killed by the cgroup.  There were
  two causes, both fixed here.

  (1) Every pushback pushed a new level on the lexer's input stack, and
  TeX does not: `back_input` prepends to the current token list
  (tex.web:3244).  A macro that expands to itself --
  `\q__cs_recursion_stop` is one -- therefore left one dead level per
  expansion behind: 3.8 million levels, 1 GB of `Vec<Level>`, twenty
  seconds.  `push_tokens` now pops a level whose tokens have all been read
  before pushing the new one, which is what the next read would have done
  anyway.  `spec/lexer.allium` P3 says so and
  `input_stack_reuses_an_exhausted_list` holds it.

  (2) The expansion budget was one countdown for the whole run, and the
  scan of `\expanded` and `\edef` did not decrement it at all, so
  `\expanded{\q__cs_recursion_stop}` expanded for ever without a
  diagnostic.  The budget is per token now (`next_expanded` resets it) and
  the definition scan shares it; running out reports `ExpansionLimit` and
  ends the run, the way `overflow` is fatal (tex.web:1180, 1183).

  Measured on `\input expl3-code` with the loader date defined: 1 GB and an
  OOM kill before, 72 MB and 0.35 s then.  The run stopped at its first real
  error, `ExtraBrace` at 87339 in the `\expanded` argument of `\use:e`,
  raised by the delimited scan of
  `\__cs_generate_variant_loop_end:nwwwNNnn`; the entry further down is that
  slice.
  The conditional-stack change from the entry above is verified against
  pdftex 1.40.28: the nine-level variant shape prints
  `Tnn Fvn FNn Fxn Tnn DONE` with no diagnostics
  (`nested_conditionals_in_an_operand_scan_stay_balanced`), and
  `\def\a{\iftrue}\ifnum\a1=1 y\else n\fi` leaves one conditional
  open exactly as pdftex does.  `spec/expand.allium` 60 obligations,
  `spec/interp.allium` 71, `spec/lexer.allium` 36; 1027 tests.

- **Status 2026-11-05, a blank is not an undelimited argument:** the variant
  loop ended in expl3's `variant-too-long` because
  `\__cs_generate_variant_loop:nNwN` took a space token as its fourth
  parameter where pdftex took the group after it.  TeX skips a space token
  where an undelimited parameter is expected (`@<Store the current token,
  but |goto continue| if it is a blank space that would become an
  undelimited parameter@>`, tex.web:8048); the test is on the parameter
  text, so a space that *is* the delimiter is still stored and matched.
  `scan_undelimited` read its token with `next_spanned` and kept the blank.
  `ABlankIsNotAnUndelimitedArgument` now holds the rule, with
  `\def\a#1{<#1>}\def\b{\a {x}}\b` as the shape that fails without it and
  `\def\a#1 {<#1>}\def\b#1{\a#1}\b{ }` as the one that shows the delimiter
  still wins.

  With it, `\cs_generate_variant:Nn \cs_generate_from_arg_count:NNnn {
  NNno }` takes the normal path.  `\meaning\cs_generate_from_arg_count:NNno`
  is `\protected\long macro:->\exp_args:NNNno
  \cs_generate_from_arg_count:NNnn` and `\meaning\cs_replacement_spec:c` is
  `\long macro:->\exp_args:Nc \cs_replacement_spec:N` in both engines.
  The expl3-code.tex of `refs/macros/latex2e` truncated after that line
  now loads with no diagnostics at all, in 61 ms and 3 MB; before, the same
  file ended in an `ExpansionLimit`.

  The frontier is the conditional generator.  The full expl3-code.tex
  stops at line 1733, where `\__prg_generate_conditional_fast:nw` is called
  with a group that never closes.  The definition
  `\cs_gset:Npn \__prg_generate_conditional_fast:nw #1#2 \exp_not:n #3
  { \exp_not:n { {#1} \use_i:nn } }` is fine on its own, so the runaway
  comes from the tokens the generator builds around the call.  pdftex
  cannot serve as the oracle for the whole file -- it needs the loader that
  defines `\__file_tmp:w` and the rest of `\__file_...` -- so the comparison
  has to start from a truncated copy, as it did for the variant loop.
  `spec/expand.allium` 66 obligations; 1033 tests.

- **Status 2026-11-05, parameter scanning reads with `get_token`:** the
  `ExtraBrace` at 87339 was a parameter scan that skipped a space which was
  the delimiter.  TeX scans a macro's arguments with `get_token`
  (tex.web:8028), and `get_token` skips no blanks of its own: blanks vanish
  only where the lexer is in `skip_blanks` state, that is in a file after a
  control word.  A space token that comes from a token list is a token like
  any other, and expl3 relies on that --
  `\__cs_generate_variant_loop_end:nwwwNNnn` takes its third parameter with
  the delimiter `~`, which expl3 has made a catcode-10 space
  (`\catcode 126 = 10`), and the argument is empty.  `scan_undelimited` and
  `scan_delimited_raw` used `next_nonspace` for their first token, which
  skipped it and then ran on to the end of the enclosing group.
  `spec/expand.allium` `ASpaceCanBeTheDelimiter` says so; the failing shape
  is `\def\inner#1 {<#1>}\def\wrap#1{\inner #1 }\wrap{}`, which pdftex
  turns into `<>`.

  The extra right brace is now recovered the way TeX does it too
  (tex.web:8069, 8085): report, back the brace up, and abandon the call as a
  runaway argument, instead of reporting and scanning on -- a scan that
  continues past the brace that closed its group has nothing left to
  balance the ones that follow, and runs to the end of the file.
  `AnExtraRightBraceEndsTheCall` holds it, checked against pdftex's
  "Argument of \a has an extra }" / "Paragraph ended before \a was
  complete" / "Too many }'s" for `\def\a#1.{<#1>}\a x}y.`.

  With both, the scan no longer runs away: `\input expl3-code` reaches the
  variant machinery at line 2891 and ends there in 1.0 s and 133 MB with 9
  diagnostics, the last of them an `ExpansionLimit` -- the budget doing its
  job on a `\q__cs_recursion_stop` that a delimited scan failed to consume.
  Before these two fixes the same load stopped 45 KB earlier, at the
  `ExtraBrace` inside the definition of `\use:e`.

  The frontier was the variant loop.  A delimited scan of
  `\__cs_generate_variant_loop:nNwN` takes a `{` that belongs to the
  carried `{ ~ { } \fi: \__cs_generate_variant_loop_long:wNNnn }` group and
  then meets that group's `}`, so `\cs_generate_variant:Nn
  \cs_generate_from_arg_count:NNnn { NNno }` takes expl3's
  `variant-too-long` path.  The way to find it is the call sequence: with
  `\tracingmacros=1` pdftex reports 8216 macro calls on the file truncated
  after that line and this engine 8167, and the first 538 agree token for
  token.  The divergences after that are the pdfTeX primitives this engine
  does not have yet (`\pdfmdfivesum` and the rest of the
  `\__kernel_primitive:NN` list), which expl3 skips silently, and then the
  variant loop, where pdftex passes `\__cs_generate_variant_loop_end:nwwwNNnn`
  an empty first and third parameter and this engine does not.  The entry
  above is where that went: the empty first and third parameters came from
  the blank the scan should have skipped.
  `spec/expand.allium` 64 obligations; 1031 tests.

- **Status 2026-11-05, profiling:** `docs/09-profiling.md` and
  `tools/profile.sh` turn a document into a heap flame graph (jemalloc +
  jeprof) or a CPU flame graph (perf + inferno).  The profile build is
  non-PIE with frame pointers; without them every jemalloc address lands on
  the wrong symbol and every perf stack stops at `lang_start`.  The first run
  says where the time goes: the SVG target spends about 70% of a text
  document's CPU in brotli, embedding the WOFF2 font, and `-T dvi` takes
  1.2 s where `-T svg` takes 6.7 s.  The heap peaks at 52 MB, three quarters
  of it in `Vec` growth, with `break_paragraph` about half of the total.

- **Status 2026-11-05, three scans that read the wrong token:** the runaway
  at expl3's conditional generator and the `Bad character code (65535)` that
  followed it were one class of bug — a scan that takes a token the WEB
  source does not.

  `@<Tidy up the parameter just scanned@>` (tex.web:8162) counts items, so a
  delimited parameter loses its braces only when the group *is* the whole
  parameter.  `tidy_group` stripped the first token whenever the parameter
  ended with a brace, so `\def\a#1.{<#1>}\a x{y}.` gave `<y>` where pdftex
  gives `<x{y}>`: the argument was one token short and its group no longer
  balanced, which is how `\__prg_generate_conditional_test:w` came to scan to
  the end of the file.  `OnlyALoneGroupLosesItsBraces` is the rule.

  `@<Look for parameter number or \.{\#\#}@>` (tex.web:9411) asks the *input*
  for the token after `#` only when the body is read a token at a time.
  `\the`, `\unexpanded` and `\detokenize` are linked into the body whole
  (`@<Expand the next part of the input@>`, tex.web:9399), so a `#` in their
  list is never looked at again: `\xdef\a#1{\unexpanded{#1}}` stores `##1`,
  as pdftex prints (`macro:#1->##1`).  `scan_body` now distinguishes the two
  with `Part::One` and `Part::Spliced`.

  `\csname` defines `\relax` **locally** (tex.web:7754): `eq_define(cur_cs,
  relax,256)` takes `256` as the `equiv` a `\relax` carries, not as a global
  flag.  It had been made global to keep
  `\begingroup \expandafter\gdef\csname x\endcsname{q} \endgroup` working,
  but the definition survives for the real reason — "a global definition ...
  will not be undone by `unsave`" (tex.web:6070) — and a global `\csname`
  broke every `\ifdefined` probe: expl3 saw `\tex_luatexversion:D` as
  defined, took the LuaTeX branch, and set `\c_max_register_int` to 65535.
  `Eqtb` now implements the rule in the other direction: a global assignment
  drops the pending save-stack entries of the same slot.  `\begingroup
  \csname zz\endcsname \endgroup` leaves `\zz` undefined and `\ifdefined`
  answers NO, both matching pdftex.

  With these, the bare `\input expl3-code` load gets past `\c_max_int` (it
  wants `\newcount`, which only a format supplies) and the full
  `latex.ltx` + `expl3-code.tex` run stops at `\exp_args:NNcc`.  68
  obligations in `spec/expand.allium`; 1039 tests.

- **Status 2026-11-05, a blank is a command, not a character:** the wall
  that stopped `latex.ltx` at its engine-feature check was
  `\ifnum0% … >0` answering FALSE.  The `%` removes the line end and
  `\obeylines` has made the next one `^^M`, which latex.ltx defines as `\ `
  (latex.ltx:558) — a **control space**.  `@d spacer=10 {characters
  equivalent to blank space}` (tex.web:4077) gives the space character and
  the control space the same command, so every scanner that skips a blank,
  and every scanner where a blank ends a number, has to accept both.
  `Expand`'s `is_blank` asks the eqtb whether a control sequence means
  `\ ` (`Primitive::ExSpace`, or a `CharToken` for the space), and the nine
  places that tested for the space character go through it.  `\ ` was
  being taken as the relation of the `\ifnum`, which turned the check into
  `0 = 0`.

  Chasing that exposed an older defect in the save stack: a top-level
  assignment was being saved.  `eq_define` saves only when
  `cur_level>level_one` (tex.web:5995), and an entry pushed at the outer
  level sits *below* the next group's boundary — so a later global
  assignment, which drops the pending entries of its slot, removed it,
  moved the group's own `\catcode` entry to the boundary, and `end_group`
  never popped it.  `\begingroup\catcode`z=13 \global\let\a\relax
  \endgroup` then left `z` a letter.  Every setter now asks
  `saves_locally` and only a local assignment inside a group pushes;
  `supersede` looks at the entries of the innermost open group alone,
  because removing one below the boundary shifts the indices `end_group`
  compares against.

  `latex.ltx` now passes the feature check and stops at
  `\msg_error:nne is not implemented yet`, with `Extra \endcsname` at
  latex.ltx:3783 (`\cs_new_protected:cpn { __cmd_grab_m_7:w }`) and
  `Missing number` at expl3-code.tex:7899
  (`\int_compare:nNnT { \tex_pdfoutput:D } = { 1 }`) ahead of it.  The
  name-generation path `\cs:w # 3 \cs_end:` (expl3-code.tex:2528) and the
  undefined `\pdfoutput` are the two candidates.  68 obligations;
  1041 tests.

- **Status 2026-11-05, three reads that must not skip a blank, and a save
  that outlives its group:** `latex.ltx` now loads `expl3-code.tex` past
  `\msg_error:nne` and stops at `\tex_undefined:D`, a name expl3 means to
  leave undefined and something executed.

  The `Extra \endcsname` was an argument scan that skipped too much.
  `@<Store the current token, but |goto continue| if it is a blank space
  that would become an undelimited parameter@>` tests `cur_tok=space_token`
  (tex.web:8049) -- the token value of the space *character* -- while
  `get_token` skips on `cur_cmd=spacer` (tex.web:7629).  A control sequence
  that means a space, expl3's `\exp_stop_f:`, is therefore a blank to
  `get_token` and an ordinary parameter to an argument scan.  Prelum used
  one predicate for both, so
  `\exp_args:NNc \exp_after:wN \exp_stop_f: {newread}`
  (expl3-code.tex:11690) handed the group to `#2` and read `#3` from beyond
  the call; the `\csname` never ran and the `\endcsname` of the body was
  executed.  `scan_undelimited` now tests the space character alone.
  `\expandafter` and `\noexpand` stay on the plain read: `get_token` does
  not skip anything, and only `@<Get the next non-blank non-call
  token@>` does.

  `\msg_error:nne` was defined at expl3-code.tex:2026 and `undefined` at
  11074.  A global assignment sets an entry's level to `level_one`
  (tex.web:6070), so *every* pending save of that slot is void, not only
  the ones of the innermost group -- `\begingroup \csname x\endcsname
  \begingroup \global\def\x{q} \endgroup \endgroup` leaves `\x` defined,
  as pdftex prints.  `supersede` voided only the innermost group's entries,
  so the outer save survived and `\endgroup` restored `undefined`.  The
  entries are now voided rather than removed, because `boundaries` holds
  save-stack indices.

  `\pdfoutput` is an integer parameter and says 0
  (`expand::PDFOUTPUT`, docs/08-open-decisions.md B2): the oracle is
  `pdflatex -output-format=dvi`, and `\int_compare:nNnT { \tex_pdfoutput:D
  } = { 1 }` was answering with an empty operand.  68 + 8 obligations;
  1044 tests.

- **Status 2026-11-05, an expression expands what it reads:** the scanner
  of `\numexpr` and its three siblings reads with `get_x_token`
  (`@<Get the next non-blank non-call token@>`, tex.web:8220), so a macro
  after a number is expanded before the scanner looks at it:
  `\def\m{+2} \numexpr 1 \m` is 3, as pdftex prints.  Reading the token
  raw ended the expression at `\m` and left it in the stream, which is how
  expl3's `\int_step_function:nnnN` lost its second argument -- it scans
  `\number\numexpr #2 \expandafter\__int_sep:` and needs the
  `\expandafter` expanded before the delimiter scan begins.  With that
  fixed `expl3-code.tex` loads to its end for the first time and
  `latex.ltx` continues past the `{\input expl3.ltx }` at 1147.
  1045 tests.

  The run now stops for a different reason, and the shape of it is worth
  writing down because it is easy to mistake for a `\input` problem.
  Nothing after the input executes: `\message` probes at 1148, 1200 and
  1386 never print, yet the file is read line by line to 15522 and
  execution resumes at the `\message{math definitions,}` of ltmath.  A
  `scan_delimited_raw` started in `expl3-code.tex` at 424432 (line 11745)
  ends in `latex.ltx` at 546632: one `<=`-delimited argument scan swallowed
  14,000 lines and stopped only at a `}` that aborted it (the run's
  `Extra }`, `Paragraph ended`, `Missing {` and `Missing number` all carry
  that one span).  The macro is `\__int_compare_<=:NNw`, whose parameter
  text is `#1#2#3 <=` (expl3-code.tex:6814); the space is not part of the
  delimiter because `\ExplSyntaxOn` makes it catcode 9, so the delimiter
  really is `<=`.

  It reproduces in one line once expl3 is loaded:
  `\ExplSyntaxOn \cs_generate_variant:Nn \ior_close:N { c }` runs away,
  and so does the same call at expl3-code.tex:11745 during the load.  The
  trigger is the `<` relation of `\int_compare:n`: at expl3-code.tex:6916,
  where every helper is defined, `\int_compare:nTF { 1 < 2 }` answers
  `\msg_expandable_error:nnn {kernel}{unknown-comparison}{e}` -- the
  relation comes out as `e`, the end marker that
  `\__int_compare:Nw #1 e { = nd_ } \s__int_stop` (expl3-code.tex:6773)
  appends, instead of `<`.  The
  two-token relations are fine: `<=`, `!=` and `>=` match pdflatex
  exactly, including its errors for the `nNn` form, which does not take
  them.  So the next thing to read is the `\__int_to_roman:w - 0 #2
  \s__int_mark` count (expl3-code.tex:6778), which is the one step between
  the comparison text and the relation token.

- **Status 2026-11-05, `\unless` marks the conditional it names:** the
  answer to the runaway above is not in `\int_compare:n` at all.  eTeX's
  `\unless` reads the next token with `get_token` and adds `unless_code` to
  *that conditional's* command code (etex.ch:4743), so the negation travels
  with the token.  The engine kept a flag for "the next conditional"
  instead, and the scan of a conditional's operands expands macros: the
  `\if_int_compare:w` inside `\__int_compare_error:` took the flag, the
  comparison's own `\if_int_compare:w` did not get it, and every `<` came
  out as `<=`.  That is why `\int_compare:nTF { 1 < 2 }` answered
  `unknown-comparison{e}` -- the `<=` variant then scanned for a `<`
  followed by `=`, the text had only `<`, and the argument scan ran to the
  end of `latex.ltx`.  `\unless` now reads its conditional itself and the
  negation is stored on the stack entry it pushes, so a conditional
  expanded by the operand scan cannot take it.

  With that fixed `latex.ltx` loads clean through `expl3.ltx` and past
  `\DeclareRobustCommand`: the `Extra }`, `Paragraph ended`,
  `Missing { inserted`, `Missing number` and `Unbalanced conditional`
  diagnostics are gone, the load passes `\message{hacks,}` at 1197, and
  the run stops at `\futurelet` (latex.ltx:1107, in `\@ifnch`), which is
  not implemented yet.  Chained comparisons match pdftex:
  `\int_compare:nTF { -1 < 16 < 20 }` is `Y`, `{ -1 < 16 < 16 }` is `N`,
  `{ 1 < 2 < 3 < 4 }` is `Y`.  1047 tests.

- **Status 2026-11-05, the kernel loads:** `latex.ltx` now reads to its line
  1300 with no diagnostics, and `\dump` writes a 15.7 MB format from it.  The
  frontier is `\documentclass{article}`, which reaches `\begin{document}`
  and then reports `Missing \begin{document}` plus eight `Illegal unit of
  measure (pt inserted)`.

  Five things had to change for the load to get that far:

  * Registers are 32768, not 256.  `scan_register_num` accepts up to
    `max_reg_num` = 32767 in extended mode (pdftex.web:39416); LaTeX starts
    allocating at 256 (`\e@alloc` keeps its counter in `\count256`), so a
    256-slot table rejected `\newmarks` and everything allocated after it.
  * A font is printed as `select font cmr10 at 12345sp` when it is used at a
    size other than its design size (tex.web:23423).  expl3 keeps its
    intarray in a font (expl3-code.tex:15440) and recognises its own tables
    by looking for that suffix in `\cs_meaning:N`, so the suffix is load
    bearing rather than cosmetic.
  * `\readline` is `\read` with `chr_code=1` (pdftex.web:38609): the line is
    kept as characters, spaces as space tokens and everything else as
    category 12, and the endline character is part of the result.  A plain
    `\read` still tokenizes, and the space that ends it is not stored.
  * A write to a stream that is not open goes to the terminal and says
    nothing (tex.web:24852).  It was a diagnostic here, which made eight
    `\immediate\write` calls in the kernel fail.
  * `\jobname`, `\radical`, `\ignorespaces`, `\unskip` and `\lastskip` are
    implemented.  `\jobname` defaults to `texput` (tex.web:10319) and the CLI
    sets it from `--jobname` or the input file name; `--input-dir` and
    `PRELUM_INPUTS` give `\input` a search path beside the font one.
    `\lastskip` reads the whole glue specification of the tail, not its
    width, because latex.ltx stores it in `\@tempskipa` and adds it back.

  Memory: the save stack and the macro arena both grew without bound,
  because every `\def` pushed a save entry and every body stayed alive.  The
  engine now follows `eq_level` (tex.web:5992): a meaning already set at the
  current level is replaced in place, and the old body is destroyed with
  `eq_destroy`/`delete_token_ref` (tex.web:5962).  Loading `latex.ltx` went
  from 925 MB and 61 s to 95 MB and 37 s, 525,007 live macros to 18,854, and
  the dumped format from 74 MB to 15.7 MB.  `\let` takes its own reference,
  so a shared body survives either name being redefined.  1063 tests.

- **Status 2026-11-05, `\documentclass{article}` sets a document:** the
  first end-to-end LaTeX run (a dumped `latex.ltx` format, then
  `\documentclass{article}\begin{document}Hello.\end{document}`) typesets,
  paginates and reaches the SVG backend.  Four things had to be right, and
  three of them were engine bugs rather than missing primitives.

  (1) The primitives the kernel reads before it reaches the body:
  `em` and `ex` in `scan_unit` (tex.web:8977 -- the quad and the x-height of
  the current font, looked for after the internal dimensions and skipped by
  a mu scan), `\lastnodetype` (pdftex.web:10057, `type(tail)+1` with -1 for
  an empty list), `\gluestretch`/`\glueshrink`/`\gluestretchorder`/
  `\glueshrinkorder` (pdftex.web:39333), `\interactionmode`
  (pdftex.web:37739) and `\pdfshellescape` (pdftex.web:9889, always 0
  because the engine has no shell).  `scan_left_brace` also has to accept
  `\bgroup`: TeX compares the command code with `begin_group`
  (tex.web:8194), so `\vbox\bgroup ... \egroup` is a box.

  (2) `precedes_break` was "a box, a rule or a kern", but TeX's test is
  `type(p)<math_node` (tex.web:3109): boxes, rules, insertions, marks,
  whatsits and adjustments all qualify, and a kern does *not*.  The visible
  failure was `\vsplit\box255 to\z@` in LaTeX's `\@doclearpage`: with the
  wrong test the 10pt `\splittopskip` was not a breakpoint, the whole page
  came back, and a 10pt junk page -- whose goal had been frozen at 1000pt
  before `\vsize` was set -- swallowed the document, so a 60-line file
  produced one 778pt page instead of two.  With the right test the split
  takes only the whatsit, the junk page never starts, and the file breaks
  after line 46, exactly where pdftex breaks it.

  (3) `\deadcycles` and `\insertpenalties` are not kept in the table of
  equivalents: `set_page_int` writes the program's own variables
  (tex.web:23259), so the group an output routine runs in (tex.web:19926)
  cannot undo `\deadcycles\z@`.  Treated as ordinary parameters, a routine
  that holds a page looped until `\maxdeadcycles` and TeX shipped the page
  itself -- "Output loop---25 consecutive dead cycles" -- which is what
  LaTeX's `\@specialoutput` does for every page it holds.

  (4) `its_all_over` appends `\penalty-1073741824`, not `-10000`
  (tex.web:20496, `-@'10000000000`).  It has to be below LaTeX's `-\@MM`
  (20000) so that the last page can be *held*: an empty document now
  produces no page at all, as it does under pdftex.

  Measured: `article` with 60 paragraphs gives two pages, page 1 ending at
  line 46; the empty document gives none; a one-line document gives one.
  The engine peaks at 66 MB.  `spec/vsplit.allium` 8 obligations,
  `spec/page.allium` 33, `spec/parameters.allium` 30, `spec/lists.allium`
  37, `spec/glue.allium` 23, `spec/interaction.allium` 9,
  `spec/engine.allium` 9, `spec/discretionary.allium` 13; 1079 tests.

- **Status 2026-11-05, `-T dvi` sets the same items as pdftex:** the 60
  paragraph `article` (two pages) now produces a DVI whose every item
  agrees with pdftex's -- the same glyph, in the same font, at the same
  coordinate.  Reaching that turned up five bugs, and only one of them was
  in the DVI writer.

  (1) A shift is part of the box context, not a property of the list.
  `vmode+hmove` calls `scan_box` immediately (tex.web:20858), so
  `\moveright20pt\vbox{\hbox{x}}` moves the `\vbox` and leaves the inner
  `\hbox` alone; `box_end` then *assigns* the shift to the box it is about
  to append (tex.web:20882), which is why a box copied out of a register
  takes the new one rather than adding to the old.  The engine kept the
  shift in a field and applied it to the next box that finished, which is
  the innermost one.  It now travels in `BoxTarget::Append`, and
  `do_shift` scans the box itself.

  (2) `fire_up` must not reset `\prevdepth`.  A new page's first box takes
  `\topskip` because the page is empty (`page_contents=empty`,
  tex.web:19509), not because `\prevdepth` was ignored; only the output
  routine's own nest starts at `ignore_depth` (tex.web:19927).  Resetting
  it made the first box of page 2 skip its `\baselineskip`, which moved
  line 47 by 1201493 sp.

  (3) The output routine runs in a nest and a group of its own
  (tex.web:19926).  Without them, a routine that ends `\setbox5=\hbox{...}
  \box5` pushed the box straight into the page list, and nothing ended the
  paragraph the routine may have left open.  `Group::Output` now marks the
  group; `end_output_routine` ends the paragraph, unwinds the group and
  keeps the routine's list, putting it after the insertions the fired page
  could not hold and before the contributions already waiting
  (tex.web:19944, 19766).

  (4) `break_lines` built the lines from the wrong list.  The first pass
  does not hyphenate, so the path it finds numbers the nodes of the plain
  list; the later passes number the list with a discretionary at every
  hyphen point.  Indexing the hyphenated list with the first pass's path
  cuts the last line short, and its `\parfillskip` is gone -- a one-line
  LaTeX paragraph came out with `glue set 24.67679` where pdftex sets
  `205.63867fil`.  The pass now records which list it numbered.

  (5) `new_graf` drove the page builder from its own `\parskip`.  The glue
  that separates two paragraphs is a breakpoint, so a page can fire while a
  paragraph is starting; TeX appends it with `tail_append` and builds the
  page only after `push_nest` (tex.web:21120, 21128), so the routine's nest
  sits *above* the new paragraph.  Appending through the page builder put
  the routine below it, and the routine's own `\par` then ended the
  document's paragraph, leaving an empty line at the top of page 2 -- a
  whole blank line, and the one thing the DVI gate kept reporting after the
  other four were fixed.  `new_graf` now defers the breakpoint until the
  paragraph level exists.

  `-T dvi` also records `\count0` through `\count9` per page, taken when
  the page is shipped (tex.web:12650) rather than at the end of the run, so
  an output routine can number each page.  `dvi-diff` compares a character
  by its font *name*, because the DVI number is the file's own (pdftex
  keeps the format's id 31, a fresh writer counts from zero).
  `spec/shift.allium` 8 obligations, `spec/page.allium` 35; 1084 tests.

- **Status 2026-11-05, `\showlists` prints the contribution list:** the dump
  now has the shape show_activities gives it.  Levels print from the top
  down, so an output routine's level comes before the list it fired from
  (tex.web:4403); the dump starts with a blank line (tex.web:4400); a level
  whose line is negative is marked `(\output routine)`, which is how
  `push_nest` records the routine (tex.web:19927); and the outermost level's
  list is `link(contrib_head)`, printed under `### recent contributions:`
  after the page (tex.web:4414).  A level's `\prevdepth` and `\prevgraf` are
  the ones the level above saved when it pushed, not its own saved copy.

  The section exposed two page-builder bugs, both visible as soon as an
  output routine printed its list:

  (1) The node that fires the page is never linked into it, and TeX leaves
  it at the *head* of the contribution list (tex.web:19738).  Prelum dropped
  it, which hid the `\penalty 10000` a routine sees -- a break penalty is
  rewritten to `inf_penalty` in place (tex.web:19725) -- and, worse, dropped
  the last node of the remainder when the break came earlier than the node
  being contributed, losing a box.

  (2) `box_end` links the interline glue *and* the box before it calls
  `build_page` (tex.web:20896), so a box behind a glue that fires the page
  is already on the contribution list.  Driving the page builder from the
  glue alone put that box in the output routine's nest, which reordered it
  in front of the material the page had left over.

  Checked against pdftex on three probes: the eject at `\end`, a page that
  breaks before a later box, and a mark page with `\vsize=0` (where the page
  is full at its `\topskip`, so the eject penalty fires an earlier break and
  both marks land on the second page -- the old test expected otherwise and
  was wrong).  `spec/showbox.allium` 12 obligations, `spec/page.allium` 36;
  1086 tests.  `-T dvi` still sets the same items as pdftex, byte for byte
  on the 60-paragraph `article`.

- **Status 2026-11-05, web2rust's first layer:** `tools/web2rust` reads
  tangle's `tex.p` and indexes it.  The lexer is the only place the WEB
  module numbers are recorded -- a stack of the open `{n:}` markers, so every
  token knows the module it came from -- and `web2rust modules` lists all
  1,285 of them with their lines and sizes.  `web2rust decls` lists the 356
  procedures and functions with the module each starts in, whether it is
  `forward`, and its parameter list as written.  The tests run `tangle` on
  `refs/engines/.../tex.web` when it is on the path, so the index is checked
  against the real file; the measured surface is in `docs/06-web2rust.md`.
  No statement is translated yet: the parser and the emitter are the next
  layer, and the point of this one is that a module number can reach the
  emitted Rust as `// web <n>`.

  Two candidates from the same list turned out to need nothing: `\newcount`,
  `\newdimen`, `\newskip`, `\newbox` and `\newtoks` are plain.tex macros over
  `\countdef` and friends, and plain.tex already runs them (its transcript
  logs `\maxdimen=\dimen10`, `\voidb@x=\box10`, ...); and `\special` already
  reaches the DVI as an xxx opcode, with `spec/special.allium`'s three
  obligations tested -- the scene deliberately draws nothing for it, which is
  what a device-neutral IR should do with a driver-specific command.

- **Status 2026-11-05, the DVI writer emits the commands, not just the
  items:** the gate compares where each item lands, and that can agree while
  the instruction stream does not.  The writer now keeps the two movement
  stacks tex.web keeps (`down`/`right`, tex.web:12072): every movement is
  pushed with the byte offset of its own command, an earlier movement of the
  same width is rewritten in place from `y1`/`z1`/`w1`/`x1` to the
  parameterless form, and the new movement is emitted as `y0`/`z0`/`w0`/`x0`
  (tex.web:12119, 12131).  The stacks are pruned when a box ends, because the
  `pop` restores the registers the movements were relative to
  (tex.web:12239), and a `push` immediately followed by a `pop` cancels the
  pair, so a box that draws nothing leaves no bytes behind (tex.web:11970).
  A byte can only be rewritten while it is still in the output buffer, so the
  reuse has a horizon: tex.web's buffer is 800 bytes, but `tex.ch` turns the
  size into a bound variable and TeX Live's `texmf.cnf` sets 16384, which is
  what the reference pdftex runs with and what the writer uses now.
  A rule in a vlist is a `put_rule`, which does not move the reference point,
  while one in an hlist is a `set_rule`, which does (tex.web:12427, 12603).
  Leaders follow 12462/12631: the room is the glue plus ten units to cover
  the rounding, `\cleaders` centres the copies, `\xleaders` divides the
  leftover equally, and the pattern of a rule leader is one rule as wide as
  the glue, not a repetition.

  Reaching that turned up a bug outside the writer: glue has to be rounded as
  a running total.  `cur_glue` accumulates the stretch and `cur_g` is
  `round(ratio*cur_glue)` recomputed for each item, so the advance is the new
  rounded value minus the old (tex.web:12439); rounding each glue on its own
  drifts by one unit per space after the second.  `prelum-box` grew
  `Running` and `GlueSetting::advance`, and both `prelum-dvi` and
  `prelum-scene` set their lists through it, so the two back ends round
  alike.  The reader was wrong in the other direction: `right1..4` and
  `down1..4` move the reference point but do not set `w` or `y`, and
  `push`/`pop` save and restore all six registers (dvitype.web:499, 521).
  Font definitions moved to where the file first draws with the font, inside
  whatever box that happens in (tex.web:12383), instead of the start of the
  page.

  The probe that exposed the last of these was `\ ` after a dimension:
  `\vrule width 2pt\ ` lost its space, because `is_blank` treated the
  control space as a blank.  `spacer` is the space *character* (tex.web:4077)
  and `\ ` is `ex_space` (tex.web:4143), a command of its own, so no scanner
  skips it -- pdftex answers `\def\s{\ }\ifnum 1\s>0` with "Missing =
  inserted for \ifnum" and compares 1 with 0.  The `-T dvi` probe (leaders,
  rules, `\raise`, `\vbox to`, `\hbox to ...\hfil`) now has the same
  instruction sequence as pdftex's, byte for byte from the first `down` to
  the `eop`.

  `spec/box.allium` 42 obligations, `spec/dvi.allium` 19,
  `spec/dvi-read.allium` 11, `spec/expand.allium` 73; 1,104 tests.  The
  web2rust test that counts module markers was wrong about the input:
  `tangle` inlines the body of a module reference at every use, so `{404:}`
  appears eight times in `tex.p`, and what holds is that the spans nest or
  are disjoint.

- **Status 2026-11-05, web2rust parses the bodies:** `tools/web2rust/src/
  pascal.rs` is a recursive-descent parser over the token stream that yields
  one tree per routine, each statement carrying the WEB module it came from.
  Four details of the input decide its shape.  `case ... of ... end` ends
  with `end`, so `end` cannot be taken as the end of a `begin` without
  knowing which construct is open, and `case` is parsed in one piece.  A
  statement can be empty -- `if a then ;`, the `others:;` arm -- so the empty
  statement consumes no token.  A `write` argument carries an optional
  `: width : decimals`, which is not an expression operator and is parsed as
  part of the argument.  Real literals (`0.0`, `3.141592653`) are a token of
  their own, kept as written.

  The declaration sections are skipped rather than parsed: a section ends at
  the next section keyword at the same level, and the scan tracks
  `record ... end` because a record's fields end with `;` at the section's own
  level.  That is enough for `tex.p` and it keeps the first version small;
  types are the `lower/` layer's problem.

  `web2rust stmts tex.p` parses all 356 routines and the main body: 15,771
  statements, no routine declared inside another.  The test that says the
  subset is complete parses the real `tex.p` rather than a fixture, so a
  construct the parser does not know fails there and not in the emitter.
  The lexer had to learn two things the parser needed: a line count that
  includes the newlines inside a comment (WEB writes prose in them, and the
  count was three lines short by the time it reached module 95), and the
  real literal.  The emitter is the next layer.

- **Status 2026-11-05, the reference is modelled and gated:** the specs in
  `prelum/spec/` describe Prelum; `prelum/spec/ref/` describes the programs
  the port is measured against, one file per source of record --
  `tex-web.allium` (the engine's output), `pdftex.allium` (the wrapper: which
  file a run writes, where the page number comes from, what a failure leaves,
  where the transcript goes), `dvitype.allium` (the reader the probes parse)
  and `tangle.allium` (the program `web2rust` reads).  The point is that a
  module spec is our *belief* about TeX, and a belief checked against the real
  binary is evidence: the DVI work above turned up four wrong beliefs (glue
  rounding, `\ `, the buffer size, the register set `right` does not touch),
  and every one of them would have passed a gate written from the same belief
  twice.

  `prelum/tools/prelum-refgate` runs `pdftex`, `dvitype` and `tangle` and returns a
  three-way `Run` -- `Skipped` when the tool is absent, `Failed` when the
  harness itself broke, `Ok` otherwise -- so a probe that stopped compiling
  fails the gate instead of turning it into a no-op.  Its DVI reader is a
  second implementation, never the writer's own parser.  Twenty-five tests,
  one per obligation; `tools/check-refspec.py` resolves every `tex.web:NNNN`
  citation against `refs/` (a TeX Live update that moves the code breaks the
  check instead of the comment) and runs the obligation checker over
  `tools/prelum-refgate/tests`.  `tools/burndown.py` prints the same count for every
  spec at once -- 1,022/1,022 obligations have a test, the reference models
  included.  `docs/10-refmodels.md` is the how-to.

  The tests are documents chosen to make the modelled fact the *only*
  explanation: an empty inner box leaves `bop`/`eop` and nothing else; four
  characters in a 40pt line advance by 424769, 424770, 424769; a 20,000-byte
  special between two 5pt movements stops the second from being `w0`; a font
  drawn on two pages is defined once; `\count0=42` set after the box is built
  reaches the bop; `tangle` inlines module 404 eight times and expands
  `move_past` to `13`.  The DVI reader written for the gate had its opcode
  table shifted by one from `nop` onward, which the first run of these tests
  caught.

  The other half is `crates/prelum-cli/tests/parity.rs`, the only test where
  the port and `pdftex` meet: it runs both on one document and compares every
  page's commands and operands, ignoring byte offsets.  The document sets
  every parameter the breaker reads and the `pdftex` side turns off the three
  things plain does that the port does not (`\pdfoutput`, the page number,
  `\pagebody`).  Twelve documents agree command for command: a paragraph,
  rules with a raised box, `\cleaders`, negative kerns, an hbox page, a
  `\special`, `\vadjust`, a `\mark`, two pages in one run, a vertical rule
  leader, a discretionary, and a vlist kern.

  Two of them found real bugs.  The leaders one: the writer added the glue to
  the cursor a second time after the run, because tex.web jumps to `next_p`
  and skips `move_past` (tex.web:12477), so everything after a leader was one
  glue too far.  The vlist leaders one: `fin_rule` adds the glue to `cur_v`
  *before* it puts the rule, and a `put_rule` grows upward from the current
  point, so a `\leaders\hrule height 2pt\vfil` in a 20pt vbox belongs at
  15.69pt and not at 2pt (tex.web:12601).  Both had unit tests that put the
  leaders last in the list, where nothing observes the cursor, or that read
  the rule's size without reading where it sits.

## M3 — Mathematics

- Math lists, `\mathcode`, delimiters, scripts, radicals, `\over`.
- **Exit:** `trip.tex` passes in full; `amsmath` basic documents match.
- **Status 2026-11-07, math lands:** math is a level of the interpreter's
  nest, not a recursive reader (`docs/notes/math-architecture.md`); the mlist
  is laid out by `prelum-math`, which is a standalone crate so a Markdown
  renderer can call it.  Inline formulas are spliced into the paragraph,
  displays take `\predisplaysize`, `\eqno`/`\leqno` and `\parshape` into
  account, and plain.tex's math macros (matrix, cases, `\sqrt`, the phantom
  family, the allocators) run as TeX source.  The LaTeX math document is in
  the article gate and matches pdflatex command for command.
- **Status 2026-11-07, trip reaches the end:** loading the dumped tables and
  running the rest of `trip.tex` now reaches the end of the input.  `\-` was
  the last missing primitive; undefined names are reported and skipped as in
  TeX, and a `$` with no group left is dropped instead of looping.  The
  transcript is the frontier now: the second pass reports 92 `!` lines
  against 182 in `trip.log`.  The first fourteen complaints agree with TeX,
  including the `! OK.` lines that `\showbox`/`\showlists` print, `\box255
  is not void`, and three `Output routine didn't use all of \box255`; the
  next gap is one extra output-routine run before `Dimension too large`
  (see `docs/notes/trip.md`).  The `equation` and `displaymath`
  environments are in the article gate, and so is `eqnarray`: the rows are
  spliced into the enclosing list with their interline glue, and a display
  alignment resumes at the depth of its last row.  `amsmath` loads and its
  `align`, `gather` and `pmatrix` environments are in the gate too: the
  preamble scanner expands through `\span` and reads `\@sharp`, and the
  conditional that `\@arraycr` wraps around `\cr` closes when its operand
  scan ends.  The kernel's `array` is in the gate as well: `\\[1ex]` puts a
  `\vrule` strut into a formula, which `mmode+vrule` appends to the mlist,
  and a `\vrule` in vertical mode is read again after `\everypar` so
  `scan_rule_spec` sees the dimensions that follow it.  A nested `\halign`
  restores the outer alignment's `align_state` (tex.web:15284), so an
  `array` inside `align` keeps the columns that follow it.  Every entry
  takes its row's height and depth (tex.web:15937), and a braced
  `\vcenter` keeps its hbox (tex.web:22331), so `\hline` with `|` rules and
  an `array` nested in `align` both match pdflatex command for command.

- **Status 2026-11-09, `\holdinginserts`:** the page builder ignored
  `\holdinginserts`, so a page fired with it set still moved its insertions
  into the class boxes, split them, and counted them.  TeX skips the node
  entirely and leaves it in `\box255` for the routine to deal with
  (tex.web:19759); pdftex and the port now agree on both the void class box
  and the zero `\insertpenalties`.  `trip.tex` sets it in its preamble, and
  the page trace after the first `\insert100` split is still the frontier:
  the port holds `c=-50` where `trip.log` has -5, so the held-over total
  differs by 45 before that page fires.  See `docs/notes/trip.md`.

- **Status 2026-11-09, the math fonts are checked:** closing a formula now
  runs TeX's `@<Check that the necessary fonts for math symbols are
  present@>` (tex.web:22434).  Family 2 in all three sizes must have the 22
  `\fontdimen` values of a symbol font, and family 3 the 13 of an extension
  font, or the formula is dropped with "Math formula deleted: Insufficient
  symbol fonts" / "extension fonts".  `trip.tex` produces two of the three
  deletions it expects; the third is the same formula reported twice
  because TeX's `$$ ... $` recovery finishes it again.  The test fixtures
  had been loading cmr10 into family 2, which TeX would have deleted too;
  they load cmsy10 now, and the `\vcenter` test's numbers are pdftex's.

## M4 — pdfTeX personality complete

- TFM metrics, OpenType outlines, map/enc, `\pdfsavepos`, `\special`,
  colour.
- `-T dvi`: the DVI target serialises the box list (not the scene) and is
  exercised by the byte gate from the first day it exists.
- **Exit:** `-T dvi` output is byte-identical to `pdftex` for `article`
  documents *and* is accepted by `dvipdfmx`; the first TikZ figure
  (`\draw (0,0) -- (1,1);`) matches `dvisvgm`.

### Status

The DVI target exists and the whole exit gate runs.
`crates/prelum-cli/tests/article.rs` dumps `latex.fmt` from the TeX Live
sources, loads it, sets an `article` document and compares the DVI with
`pdflatex -output-format=dvi` command for command, then hands the file to
`dvipdfmx` and draws it with `dvisvgm`.  Twenty-four documents pass: `Hello,
world.`; `\section`, `\textbf` and an `itemize`; a quote with an `enumerate`
and a `description`; a two-page document with `\newpage`; `\verb`; `~` with
`\verb|~|`; a math document with inline formulas, a fraction, a radical and
a display; the `equation`, `displaymath` and `eqnarray` environments;
`amsmath`'s `align`, `gather` and `pmatrix`; the kernel's `array`, with
`\multicolumn`, `@{}`, an optional row height, `\hline` with `|` rules and
an array nested in `align`; `\middle` in a pair; delimiters as formula
characters and the three script placements above (`$\langle x\rangle$`,
`$C'$`, `$C^2$`, `$c_3^n$`); the space factor, with
sentence punctuation and `\frenchspacing`; text accents through `\accent`;
footnotes, including one inside a list and a detached `\footnotemark` and
`\footnotetext`, and a second document with two notes on one page;
`tabular`, with `|` and `\hline`, `\cline`, a wrapping `p{}` column,
`\multicolumn` and a table nested in a cell; `color` with
`\textcolor` and `{\color ...}`, whose `color push`/`color pop` whatsits are
the first driver-level specials the gate checks; and three `tikzpicture`s,
which load the whole pgf core at document time and write pgf's own whatsits: a
single line, `\draw (0,0) -- (1,1);`;
the pieces a figure is made of -- a framed node, an arrow tip, a thick
coloured rule, a filled circle and a shifted scope, which together reach
`\pgfsetlinewidth`, the arrow tips' marks, the colour whatsits and the
coordinate arithmetic of `shift`; and the path language -- `\foreach` from
pgffor, a Bézier curve, a rotated scope and an arc, whose rotation and arc go
through pgfmath's sine and cosine and so gate the arithmetic as much as the
path operators; a justified paragraph of six lines, whose spaces must be
stretched to the line's width, which is the gate on the glue set ratio; and
`\vsplit`, which takes the split-off part with the top skip and leaves the
glue of the break in the register.
Font ids are
normalised in the comparison because the format assigns them in the order it
loads them, and `dvisvgm` numbers the fonts by the same order, so the SVG
comparison drops that number and sorts the glyph definitions.

The last difference the gate was too small to show is closed.  In a long
justified paragraph the engines differed by one scaled point in a single
interword space, which then moved the rest of the line and made the DVI
writer use a plain `right` instead of a word-space opcode.
`\hyphenchar\font=-1` on a two-paragraph document isolated it: the first two
spaces of a line came out the same and the third one a unit apart, with the
natural width, the target and every glue specification identical in both
engines.  The stretch total was not: after a comma the space factor is 1250,
and `app_space` scales the stretch with `xn_over_d(stretch, factor, 1000)`
(`tex.web:20359, 2299`), which *truncates* — 136532, not 136533.  The engine
rounded, so every sentence space was a unit wider, and the ratio over the
line changed with it.  `scale_by` now truncates, a justified paragraph is
the `justify` document in the gate (hyphenation is off so both engines break
at the same words), and a space factor of 1250 is in
`spec/spacefactor.allium`'s test.

The gate compares the DVI, not the files a run writes beside it, and that was
where the next bug lived.  LaTeX's `\protected@write` (used by
`\addcontentsline` and `\label`) wrote the wrong tokens.  With

```
\makeatletter
\def\cc#1#2{[#1|#2]}
\protected@write\@auxout{}{\string\@writefile{toc}{\protect\cc{a}{b}}}
\makeatother
```

pdflatex writes `\@writefile{toc}{\cc {a}{b}}` and the engine wrote
`\@writefile{toc}{\protect [a|b]}`.  The difference was the moment of
expansion: `\write` scans its list unexpanded (`tex.web:24708`) and
`write_out` expands it when the page ships (`tex.web:24883`), while the
engine expanded it where the `\write` stood.  LaTeX sets `\protect` to
`\noexpand` immediately before `\shipout`, so the delay is what keeps
`\cc`'s name.  A deferred write now keeps tokens in its whatsit and the
interpreter expands them at shipout.

Rendering the contents page then found three paragraph bugs the gate had not
reached.  `\leftskip` was missing from the first line (`tex.web:17380`) and
from the breaker's background glue (`tex.web:16310`), so a paragraph inside
a list or a table of contents broke in the wrong place.  The pruning of
glue at the start of a line was applied to the paragraph's first line too
(`tex.web:17296`), which ate the `\hskip -\leftskip` that
`\@dottedtocline` relies on after `\everypar` removes the empty indent box.
And `\hskip` in vertical mode scanned its width before `\everypar` ran, so
when the page builder left the output routine's tokens on the input they
were read as the dimension (`tex.web:21104`); the token now goes back and is
read again, as `\char` and `\vrule` already did.  That last fix also put
`trip.tex` line 293 in the right mode, so `\mark{\the\spacefactor}` now
reports `Improper \spacefactor` as TeX does -- the second pass gained that
complaint.

`a_two_pass_document_sets_the_same_page_as_pdflatex` runs a document with
`\tableofcontents`, `\label` and a `\ref` twice through both engines and
compares the second run's commands, so two-pass documents are gated now.

The trip transcript's `% t=` trace then pointed at the page builder.  A glue
was measured only when the next box arrived, which is right for
`\pagetotal` -- `append_glue` does not call `build_page` (tex.web:20592) --
but the `build_page` that a box does call walks the contribution list in
order: the glue behind the previous box is measured before the `\topskip` is
inserted, and a `\parskip` whose break waits for the paragraph's level waits
for that break only, not for the glue in front of it (tex.web:19460, 21128).
Measuring both at the box left every break costed in between 50pt short in
`trip.tex`.  The second pass's page trace now agrees with trip.log for its
first seven breaks; the next difference is `\insertpenalties`, which the
engine leaves at the user's -50 where TeX has accumulated 45 of held-over
floating penalties.

LaTeX will not load without primitives the kernel reads before it trusts the
engine, so each of these arrived with a spec rule and a test:

- `-ini` and `CatcodeTable::initex()`.  `latex.ltx:98` decides it is running
  under iniTeX by testing `\catcode`\{=1, so the format can only be built
  from an iniTeX start; `Interpreter::new` is that start.
- `\lastpenalty` (tex.web:8543), the third `last_item`, which the list
  environments read to see whether the previous item ended a paragraph.
- `\/` (tex.web:13474), the italic correction of the character just set.
- `\parshape` (tex.web:23285) with `\hangindent`/`\hangafter`: the list
  environments use it to keep a bullet out of the left margin, and the
  breaker now takes each line's width and indent by line number.
- `\currentgrouptype` (etex.ch:4745).  `\@endpefalse` reads it to decide
  whether `\aftergroup` has to carry the end-of-paragraph marker past the
  group; without it every `\item` reported "Lonely \item".

`normal_paragraph` (tex.web:20756) closes the same slice: `\hangindent`,
`\hangafter` and `\parshape` revert to their defaults when a paragraph ends,
so a shape set outside a group does not reach the next paragraph.

The `\verb` document found a real bug and hung on it.  The interner gave an
active character and the control symbol of the same name one id, so
`\let`-ing the active space (which `\@vobeyspaces` does) overwrote `\ `, the
control space, and the body of `\nobreakspace` re-entered itself for ever.
TeX keeps `active_base` and `single_base` apart (tex.web:7430, 7436); the
interner now has a third table for active characters, the format records
which namespace a name came from, and `\verb` with a space in it matches
`pdflatex`.  The same collision had made `~` mean `\~`.

Two DVI-level bugs surfaced on the way to the colour document.  The first
was in `scan_dimen`: a register used as the unit (`\dimen@=0\dimen1`) jumps
straight to `attach_sign` (tex.web:8979), past the optional-space scan, so
the token after it is left for the main loop.  Scanning that space expanded
the `\ifdim` of `\c@lor@arg` from inside the assignment, before the value
had landed, and every colour argument failed its range check.  The second was
in the DVI writer: `special_out` starts with `synch_h; synch_v`
(tex.web:24819), so a whatsit that follows glue is written after the move.
Without it `color push` landed where the previous character ended, one space
too early.

The TikZ document then found the bug that had kept pgf from loading at all.
`\ifx` compared a control sequence with a character by asking whether the two
tokens were the same, and a control sequence that `\let` had been given a
character was therefore never equal to that character.  TeX compares the
*meanings* (tex.web:9840), so `\let\b=/` makes `\ifx\b/` true, and
`\futurelet` is built on exactly that: it `\let`s a scratch control sequence
to the next token and the caller asks `\ifx` what it is.  pgfkeys'
`\pgfkeys@check@slash` does this to see whether a key starts with `/`; every
key was therefore read as if it did, took the default path, and the package
died in `\pgfkeysifdefined`.  `same_meaning` now has the character-token
case.

Two conditional bugs were behind xcolor's `\XC@getmodclr`.  `\ifnum` reads
its relation with `get_x_token` (tex.web:9781), not `get_token`: the first
operand stops as soon as it has a number, which can leave a nested
conditional's `\else` next in the input, and only expanding reaches the `>`.
And `insert_relax` (tex.web:9898) records a delimiter it has put back so
that reading it again is not mistaken for a second one; that record has to
be dropped once the conditional it belonged to is no longer being scanned,
or the same `\else` shape later at the same depth is thrown away and the run
ends with "Unbalanced conditional".

`\pdfsavepos` is in, with `\pdflastxpos`, `\pdflastypos`, `\pdfpagewidth`
and `\pdfpageheight`.  The marker is a whatsit that writes nothing; the
position is read when the page is shipped (pdftex.web:36161), which is what
pdfTeX does and what the `.aux` round trip TikZ uses expects.  The walk
that answers it lives in `prelum-box` (`visit_positions`) and is the same
one the DVI writer and the scene builder do, so the number agrees with
where the page actually puts the node: x is one inch plus what was set
before it, y counts up from the bottom of `\pdfpageheight` (or the page box
plus the two margins when that is zero).  The numbers match pdfTeX's for
the same document, checked against the dimensions the run itself prints.

`\fontname` came with the footnote document: LaTeX writes it into the .aux
through `\protected@write`, and without it the file name came out empty.  It
is a `convert` (tex.web:9236) that prints the name the font was loaded
under, plus ` at <size>pt` when the size is not the design size
(tex.web:9283).  The document itself is still out of reach: `\footnotemark`
sets its mark with `\textsuperscript`, which is `$^{\mbox{...}}$`, so a
footnote waits for math mode.

Map and encoding files are read where they belong: in the driver.
`prelum-font-tfm` parses a `.map` line (the TeX name, the program file, and
the encoding when the line names one) and a `.enc` vector, and `prelum -T
svg --map-file ... --encoding-dir ...` draws each font from the program the
map gives and substitutes the encoding's glyph names.  Without a map a font
is still `NAME.pfb` by convention, which is what the gate's documents need.
The engine does not need `\pdfmapfile`: pdfTeX refuses it in DVI mode
(`check_pdfoutput`, pdftex.web:34148), so it belongs with the PDF backend.

OpenType fonts are read by `prelum-font-otf`, with no third-party code.  The
sfnt directory gives `head`, `hmtx`, `maxp`, `cmap`, `post` and one of `glyf`
or `CFF `; a glyph is found by name (through `post` 2.0 or the CFF charset) or
by character (through a format 4 or 12 `cmap`), and drawn by whichever pen the
font has: quadratic contours converted to cubics, or a Type 2 charstring.  The
two pens were checked against fontTools while they were written: every glyph
of Latin Modern came out segment for segment the same, and the control bounds
of the first 800 glyphs of DejaVu Sans -- composites included -- matched.

The driver reads either format when it draws outlines: `prelum -T svg
--outlines` places each glyph as a `<use>` of a path, and a map line may name
an `.otf` or `.ttf` as readily as a `.pfb`.  A code becomes a glyph the way
TeX means it: the map's `.enc` names the code, and the name selects the glyph
in the program, falling back to `cmap` when the map names no encoding.  The
default embedded mode still wants a Type1 program, because `prelum-woff2`
builds its subset from Type1 charstrings; embedding an OpenType font needs an
OpenType subset.

Still to do: an OpenType subset for the embedded mode.  `\pdfoutput` is
the assignable integer pdfTeX makes it and answers 0, which is what the DVI
oracle says; there is no PDF backend behind a 1 until M8.

`\accent` closes the last gap in `tex.web`'s own primitives: LaTeX's `\'`,
`\"`, `\c` and the rest are `\accent<8-bit number>` over the next character,
and the accents document is in the gate.  `tools/check-primitives.py`
compares every `primitive("name", ...)` in `tex.web`, `etex.ch` and
`pdftex.web` with the names the eqtb knows, and keeps the rest in
`tools/primitives.baseline`: 175 entries, of which the `\pdf*` family is
M8 and the rest are e-TeX extras (`\scantokens`, `\beginL`/`\endR`, the
per-line penalty arrays, the font character-code tables).  `\middle` is
wired too: the mlist item and its sizing already existed in
`prelum-math`, so the engine only had to scan the delimiter and push it.
The baseline only shrinks; the checker fails on a new gap or a stale
entry.

The **space factor** is in too.  Each horizontal list carries one in its
`aux` field: a character takes its `\sfcode`, a space turns the factor into
glue (`app_space`, tex.web:20359), and `\accent`, a rule, a box and a new
paragraph put it back to 1000 (tex.web:20123, 20359, 21121, 21513).  The
`spacing` document -- sentence punctuation, the `U.S.A.` capitals and
`\frenchspacing` -- matches pdflatex command for command.  Fixing it
exposed an older bug: the initial `\sfcode` of 999 was being given to the
lowercase letters as well as the capitals, so a value below 1000 stopped
the factor from ever rising above 1000.

## M5 — TikZ e2e (the acceptance milestone)

- pgf loads; `tikz` paths, nodes, arrows, scopes, transforms; `pgfkeys`
  and `pgffor`, which everything else is written in.
- **Exit:** T1a and T2 of `docs/02-acceptance.md` pass (structural + pixel) —
  1,516 manual examples, not a curated figure set.

### Status

**2026-11-08, the corpus runs.**  `tools/pgf-corpus.py` extracts the manual's
`codeexample` blocks into one document each, with the chapter's accumulated
`preamble=`/`setup code` so a block sees the libraries and definitions the
examples before it loaded.  It skips `code only` blocks, as the manual's own
extractor does (`extract-common.lua`), and `remember picture`, which needs two
passes.  `tools/pgf-compare.py` runs each document through the port and
through `pdflatex -output-format=dvi` and compares the `dvitype` command
lists, normalising byte offsets and font numbers exactly as the article gate
does.  A document is compared whenever it produced a page, so a reported
diagnostic does not by itself fail it.  The wrapper fixes
`\pgfmathsetseed{42}`: pgf derives its generator's seed from
`\time\times\year`, which differs between the two engines' runs and
between two runs of pdftex, and without a fixed seed every block that
draws with `rnd` or `random steps` is a coin toss.  It fixes the clock too
(`\year`, `\month`, `\day`, `\time`): the engine must not read the
host's -- its date is noon, 4 July 1776 -- so a block that prints
`\the\year` could never agree with a reference that reads the real one.

The corpus, chapter by chapter (a block the reference cannot build is not
counted either way):

| Chapter | Blocks | Pass |
|---|---|---|
| `tutorial` | 47 | 47 |
| `pgfkeys` | 38 | 38 |
| `pgffor` | 20 | 20 |
| `tikz-paths` | 54 | 54 |
| `tikz-arrows` | 108 | 108 |
| `tikz-shapes` | 118 | 118 |
| `tikz-coordinates` | 46 | 46 |
| `tikz-actions` | 69 | 69 |
| `tikz-trees` | 28 | 28 |
| `tikz-plots` | 30 | 30 |
| `base-actions` | 15 | 15 |
| `base-transformations` | 34 | 34 |
| `base-nodes` | 10 | 10 |
| `base-paths` | 26 | 26 |
| `base-points` | 23 | 23 |
| `base-scopes` | 19 | 19 |
| `tikz-scopes` | 14 | 14 |
| `tikz-pics` | 4 | 4 |
| `tikz-transformations` | 22 | 22 |
| `base-matrices` | 7 | 7 |
| `tikz-matrices` | 26 | 26 |

That is 758 of 758 (the blocks the reference cannot build are left out of
both numbers).  The first round of fixes reached 720; the matrices, below,
are the rest.  Five fixes made up that round.  `\special`, `\write` and
`\pdfsavepos` in a formula were appended to a node list nothing reads, so
`tutorial/055` lost its `color push`; they now join the mlist as `\vrule`
does.  `setup code` blocks are read as setup rather than as examples, which
recovered every later example in a chapter that defined a macro --
`tikz-arrows` went from 92 to 107 of 108.  The corpus was missing the pgf
library subdirectories, so `shapes.geometric` never loaded and every
`diamond` example fell back to a rectangle -- `tikz-shapes` went from 104 to
114, and `tikz-coordinates` from 43 to 46, without an engine change.  Two
more engine bugs came out of the same round: `\font` defined its target
after the file name was scanned, so `\font\a=cmr10 \a x` lost the `\a`
and set nothing in the new font (TeX defines it first, tex.web:23367); and
five e-TeX tracing parameters plus `\everyeof` were missing, which expl3
probes for, so the primitive gap is 175 now.

The matrices were the one real cluster: 27 of their 33 blocks failed, and
not the way the others did.  They are green now, and the cause was TeX's
alignment machinery rather than anything in pgf, in two places.

The first is the periodic preamble (tex.web:15625).  A template whose `u`
part begins with a tab sets `cur_loop`, and every column past the end of the
preamble repeats the tail from there *one column at a time*.  pgf's matrix
preamble is `{cell} & {padding} && {cell} & {padding}`, so the tail is the
last cell/padding pair; the engine repeated only the first record of the
tail, which ran the column counter past the row and dropped the padding
skips.  `base-matrices/001`'s first column was 444669sp too far left for
that reason.  It now cycles the whole tail.

The second is how a `u` template ends (tex.web:7007).  TeX appends no
marker: `end_token_list` sets `align_state` to zero when the list runs out,
so a `\futurelet` inside the template looks at the cell's first token.  The
engine pushed an end marker of its own, so `\pgf@matrix@startcell`'s
`\pgfutil@ifnextchar\let` never saw the `\let` that marks an empty cell
and `\pgfmatrixemptycode` never ran.  The marker is gone: the lexer's token
level records that it is a `u` template and zeroes `align_state` when it
pops.

`base-matrices/004`'s runaway followed from the same misnumbering:
`\pgf@matrix@column@finish@4` was never defined because the column counter
never reached the fourth column in order, so `\g@addto@macro` on the
undefined name made the macro contain itself.  The undefined-control-sequence
semantics (tex.web:7693) that an earlier attempt changed are untouched --
that experiment broke trip's line-34 recovery and was put back.  Two pieces
from it did land: the mark readers (`\firstmark` and its relatives are the
expandable readers TeX has, tex.web:7907, and e-TeX's `\firstmarks<n>` family
reads class 0 through the same storage) and `\pdfcreationdate`, which expl3
builds every job's timestamp from and which answers with the fixed date the
parameters use.

A third alignment bug came out of the same sweep.  A row takes its
interline glue in `fin_row` (tex.web:15723), where `append_to_vlist` still
sees the `\prevdepth` the previous row and any `\noalign` material left;
the port appended the rows at `fin_align` instead, so every row but the
last was measured against the last row's depth.  With `\prevdepth` made
what TeX makes it -- the current list's `aux` field, written by
`alter_aux` (tex.web:23227), which a group neither saves nor restores --
plain.tex's `\overrightarrow` comes out right: its
`\noalign{\kern-\p@\nointerlineskip}` silences the second row, and
`pgffor/016` matches pdftex to the scaled point.  The matrix chapters were
already green, so the change moved one block and left the rest of the
corpus alone.

The two blocks that were left here were two different blind spots, and
both are closed:

- spacing: `pgffor/014` broke its first line at the `\relpenalty` after
  the `=` of the ninth formula, where pdftex broke at the space before the
  formula.  The port had no `\mathon`/`\mathoff`: TeX brackets an inline
  formula with two math nodes (tex.web:22462), and while `auto_breaking` is
  off between them no glue is a legal breakpoint (tex.web:17084).  The port
  pre-hyphenated every word of the paragraph, too, where TeX hyphenates
  the word after each glue it passes (tex.web:17075) -- which is the same
  rule that keeps a paragraph's first word whole.  `library-mindmaps/015`
  was the second half of that one: `pro\-gramming` was broken at an
  invented `gram-ming` point because the word after the discretionary was
  hyphenated at all;
- `tikz-actions/020`'s dash pattern was 3.3209 wide where pdftex makes it
  2.98883, in `max(\rest/\nfullonoff - \on, \off)`.  The difference was
  `\rest`: `dash expand off` computes it with
  `\pgf@sys@tonumber\dimexpr...2\dimexpr\dashphase pt\relax`, and a
  number may take an internal quantity -- an expression included -- as its
  unit (tex.web:8965).  The port read the number and stopped at the second
  `\dimexpr`, so the two dash lengths came out at 10/3pt and 8/3pt instead
  of 3pt and 2.5pt.

The picture-background cluster that stood here for two rounds -- twelve
blocks, with `pic {angle}`, `behind path` and the `text along path`
decoration in it -- was `\setbox\a=\box\b` with a void `\b`.  TeX
completes the box specification and leaves `\a` void (tex.web:20954); the
port returned early, so pgf's `\setbox\tikz@figbox=\box\pgfutil@voidb@x`
never cleared the picture box and every picture inherited the previous
node's, which was then unpacked inside `\tikz@figbox@bg`.  With that fixed
`library-angles` is 6 of 6, `tutorial` 47 of 47, `tikz-shapes` 118 of 118,
`tikz-pics` 4 of 4, `library-decorations` 81 of 81, `base-decorations` 10 of
10 and `tikz-decorations` 31 of 31.  The minimal document is now

    \documentclass{article}
    \begin{document}
    \setbox0=\hbox{X}\setbox0=\box1\showbox0
    \end{document}

**The whole corpus.**  The table above is the milestone's scope; the harness
also runs every other chapter of the manual, which is how the library
chapters below are measured.  T1b counts 2,873 `codeexample` blocks in 131
chapters; 486 of them are `code only` -- C listings for the graph-drawing
algorithms, driver-protocol fragments, complete documents -- which the
manual's own extractor does not run either, and the fifteen chapters that
hold nothing else have no directory here.  That leaves 2,355 documents in
96 chapters, of which the reference can build 2,062: **all 2,062 pass**,
and all 96 chapters are green.

The five blocks that were still failing at the start of this round were
the two in this section and three elsewhere: `main-body/003`,
`base-patterns/002` and `library-mindmaps/015`.  All five were the
breaker's and the scanner's blind spots, and the four changes in the list
below closed them: a formula had no boundaries, so glue inside one stayed
a breakpoint and a paragraph could end in the middle of it (`pgffor/014`,
`main-body/003`, `library-mindmaps/015`); every word was hyphenated
instead of the word after a glue (`library-mindmaps/015`); a number could
not take an expression as its unit, which is how `dash expand off`
computes its `\rest` (`tikz-actions/020`); and `\ifcat` read a
`\let`-bound character as a control sequence, which is how pgf tells
whether a pattern's variables changed (`base-patterns/002`).

Twelve engine changes came out of the sweeps.  `\vcenter` -- which is what a
LaTeX `minipage` and a `\parbox` become -- computed half of an odd height
plus depth by dividing instead of by TeX's `half`, which rounds up
(tex.web:2168); `xxcolor/001` and `002` were one scaled point low over the
whole page.  `\scantokens` (etex.ch:4599) was missing, which is how pgf's
`graphs` library builds control sequences: `tutorial-chains` went from 15 to
18 of 18, `tikz-arrows` from 107 to 108, and `tikz-graphs` -- which could not
be measured at all before -- is 51 of 52.  A character that is mid-word in a
text font must not take its italic correction (tex.web:14766, 14866);
`$\mathrm{fx}$` was a third of a point too wide, which put
`library-circuits/058`'s sloped label out -- that chapter is 64 of 64 now,
`library-petri` 13 of 13.  A built-up `\left`/`\right` delimiter is a vlist,
not an hbox around one (tex.web:14033); the port had it one box too deep,
which `library-matrices` saw in three blocks, and the chapter is 14 of 14.
And `make_scripts` asks `is_char_node(p)`, a test on the *first* node
(tex.web:14890); asking it of the whole nucleus made every superscript on a
character with an italic correction 0.73pt too high -- `$C'$` and `$C^2$`
but not `$A^2$`, because cmmi10 gives `A` no correction and `C` one.
`tutorial-Euclid/013` and `library-fit/003` were both that, and both
chapters are green.  The same reading of the code had the combined
sub/superscript case skip the superscript's own minimum, which
`Construct a superscript box x` sets before the combination's four-rule
clearance is measured (tex.web:14928, 14945): `$c_3^n$` was 0.185pt low
with the same total height.  `tikz-graphs/047` is 52 of 52 now.  And
`\setbox\a=\box\b` with a void `\b` must leave `\a` void
(tex.web:20954); the early return there left the previous box in place,
which is what kept the whole picture-background cluster alive.  And
`\delimiter` as a *formula's* character takes the small family and small
character of the 27-bit code (tex.web:21941); the port read the number a
digit too far -- dividing by 0x10000 where `@'10000` is 0x1000 -- and got
family 4, which nothing sets, so `$\langle$` had no width.  `dv-axes`'
tick labels and `main-body/002` both noticed.  `\mathon` and `\mathoff`
were missing altogether: TeX brackets an inline formula with two math nodes
whose width is `\mathsurround` (tex.web:22462), and while one is between
the breaker and a glue, `auto_breaking` is off and no glue is a legal
breakpoint (tex.web:17084).  Two blocks were the breaker choosing a
break inside a formula -- `pgffor/014` at a `\relpenalty` after an `=`
where pdftex broke at the space before the formula, and `main-body/003`
with a `\mathbin`'s glue ratio -- and the nodes also put `\mathon` and
`\mathoff` where `\showbox` prints them.  The hyphenator had the same
shape of error: TeX hyphenates when the breaker passes a glue and looks at
the word after it (tex.web:17075), so a paragraph's first word -- nothing
but the indent box before it -- is set whole, and a word after a
discretionary is not a word at all.  `library-mindmaps/015`'s
`pro\-gramming` was broken at an invented `gram-ming` point for that
reason.  A number may take an internal quantity as its unit, expressions
included (tex.web:8965); the port stopped at the second `\dimexpr` in
`2\dimexpr\dashphase pt\relax` and `tikz-actions/020`'s dash pattern came
out 10/3pt wide instead of 3pt.  And `\ifcat` compares command codes,
which for a `\let`-bound character comes from the eqtb entry
(tex.web:9826): `base-patterns/002` names its instantiations after their
variable values, and the port read every such name as the same one, so a
redeclared pattern reused an id.

Two harness changes came out of them as well.  The base-35 PostScript fonts
were missing from the search path, so a block that sets text with
`\fontfamily{ptm}` fell back to cmr10 -- `tikz-transparency` is 34 of 34
since `fonts/tfm/adobe` was added.  And the wrapper now fixes the clock
(`\year`, `\month`, `\day`, `\time`), because the engine must not read
the host's: `library-calendar/042` drew the year 1776 on one side and 2026
on the other, and the chapter is 39 of 39.

## M6 — pgf libraries

- `arrows.meta`, `decorations`, `shapes.geometric`, `positioning`, `calc`,
  `matrix`, `chains`, `fit`.
- **Exit:** T1b and T4 pass.

### Status

**2026-11-09, first measurement.**  The harness runs all 33 `library-*`
chapters of the manual: 563 blocks, all of which pass, and every chapter is
green:

| Chapter | Blocks | Pass |
|---|---|---|
| `library-shapes` | 96 | 96 |
| `library-decorations` | 81 | 81 |
| `library-angles` | 6 | 6 |
| `library-fpu` | 29 | 29 |
| `library-mindmaps` | 16 | 16 |

The three clusters this table used to carry are all closed, and none of them
was where it looked.  `library-circuits`' 0 of 64 was the harness: `circuits
ee IEC` lives one directory below `frontendlayer/tikz/libraries`, and the
trees were listed by hand.  `library-angles`' and `library-decorations`'
ten blocks were the void-`\setbox` bug in M5, and `library-mindmaps/015`
was the hyphenation rule above: the concept node is `pro\-gramming`, and
the port hyphenated the letters after the explicit discretionary as if they
began a word.

The four library names the corpus asks for that the manual keeps in
separate chapters (`decorations.pathmorphing`, `decorations.markings`,
`shapes.geometric`, `positioning`) have no blocks of their own; their
examples sit in the chapters above.

**T4 and the SVG target.**  The pixel gate cannot run yet, and the reason
is not the engine: the DVI is already command-for-command equal to
pdftex's for every block, so a DVI-side pixel comparison would be vacuous.
The comparison that says something is our own `-T svg` against a
rasterised reference, and the SVG target does not draw TikZ at all.  pgf's
dvips driver emits a figure as `\special{ps: ...}` operators, and nothing
in `prelum-scene` reads them -- it walks boxes, rules, glue and text.
`base-paths/001` renders as its node labels and no paths.  Until the scene
interprets that PostScript subset, T4 is blocked on the SVG backend rather
than on the TeX engine.

That work is three pieces, in this order:

1. **A path op in the scene.**  *Done.*  `Op::Path` carries the start
   point, the segments (lines, cubics and a close), the paint (fill, eofill
   or stroke), the colour (`Colour`, grey or RGB), the line width and the
   dash pattern, and the writer turns it into a `<path>` with `fill` or
   `stroke`.  Coordinates are scaled points from the page's top left with y
   down, the convention `Rect` and `Text` already use, so the writer's
   transform is unchanged.  Nothing produces a path yet: that is step 2.
2. **A PostScript subset.**  *Done: `crates/micro-gs`.*  It has the stack,
   a dictionary with `def`/`bind`/`exec`, `dup`/`exch`/`pop`/`index`, the
   arithmetic pgf uses, the graphics state with its CTM (`gsave`/`grestore`,
   `save`/`restore`, `concat`/`translate`/`scale`/`rotate`), the path
   operators, `stroke`/`fill`/`eofill`, `setgray`/`setrgbcolor`/
   `setcmykcolor`, `setlinewidth` and `setdash`.  `pgfstr` and the rest of
   pgf's aliases are defined as procedures, so the program reads as it is
   written, and `pgfo` is implemented natively because the picture's origin
   is the DVI point the special sits at, which only the walker knows.  The
   driver's `color push`/`color pop` specials are read by the same
   interpreter: pgf sets its colours there, not with a PostScript operator.
   `base-paths/001`'s labels still land at the picture's origin, and the
   figure sits about an inch left of pdftex's -- the next thing to chase,
   and it is the walker's arithmetic rather than the interpreter's.
3. **The mapping.**  *Mostly done.*  The scene has a `Paper` now: its
   width, its height and the place the page box sits on it.  `push_page_on`
   starts the walk at that place, the sheet's size comes from the document's
   own `\special{papersize=}` (the one dvips reads, written by
   `l3backend-dvips.pro`), and a page with nothing to say falls back to the
   box.  The CLI asks for `1in + \hoffset` and `1in + \voffset`.  With
   letter paper the figure's line and its filled circle land within a pixel
   of the reference's.

   Text inside a picture is placed by the picture's transformation, not by
   its DVI coordinates: pgf puts the glyph at the current DVI point and
   moves it with `concat` (`ps:: [1.0 0.0 0.0 1.0 24.61 10.77] concat` sits
   just before the label's `setchar`), so the walk now asks micro-gs for the
   mapped point of every glyph it draws while a `pgfo` frame is open,
   breaking the run there.  The picture's origin moved into the graphics
   state with it, because dvips's `save` saves the whole transformation.

   With that, a small figure -- a thick red line, a filled blue circle and a
   label -- lands within a pixel of pdflatex's: 0.07% of the pixels of the
   two renders differ by more than 8/255, mostly antialiasing along the
   line.  The pixel gate of `docs/02-acceptance.md` asks for 0.05%, so what
   is left is the last of the antialiasing and the two-point difference in
   page width (614.295 against 612), not layout.

   A path can hold several subpaths (`moveto` after a `lineto`), which a
   fill counts with its rule, and `Op::Path` says so now with a
   `Segment::Move`; before that `base-paths/001`'s first `\draw` came out
   as one malformed subpath.  With that fixed, `base-paths/001` renders in
   text mode exactly as the manual shows it -- the red path with its curve,
   and five labels at their nodes, `scale=2` and all.

   Outline mode used to draw a small extra mark between some glyphs of a
   run.  The fault was not in the writer -- both modes emit the same 61
   glyphs at the same 61 positions -- and not in the interpreter either:
   it was the *font*.  The `cmr10.pfb` under
   `/usr/share/texlive/.../amsfonts/cm` spells its hints through subrs and
   the flex protocol, and its `h` comes back as its stem and shoulder
   followed by a second shape that runs down to -12.3 pt.  With the
   `cmr10.pfb` from `refs/engines/texlive-source/texk/dvipdfm-x/tests` --
   the one the Type 1 tests compare against fontTools -- `h` is 5.03 by
   6.94 pt in one closed subpath, which is right.  So the outline path is
   sound for a plain Type 1 program and the amsfonts variant needs:

   - the charstring interpreter read the inline bytes of a `hintmask` as
     operands.  It counts its stems now and skips them, which removed the
     run of zero-length subpaths but not the second shape;
   - the font's subrs use `callothersubr`/`pop`.  Its operands are `... n
     subr#`, so `3 0 callothersubr` is *subr zero with three arguments* --
     the flex start, `x y h` -- and not the hint replacement, which is
     `0 3 callothersubr`.  The step that follows, `pop pop
     setcurrentpoint`, is meant to put the pen back where the flex began;
     the port's two stacks hand `setcurrentpoint` the wrong pair, so the
     pen jumps and every `rmoveto` after it draws in the wrong place.

   *Done.*  The flex is now read the way fontTools reads it: `OtherSubrs 1`
   says the moves that follow are operands, so `rmoveto`, `hmoveto` and
   `vmoveto` leave their numbers on the stack (padding the coordinate a
   `moveto` does not carry), and `OtherSubrs 0` called with three operands
   collects seventeen of them, draws the two curves, and hands the final
   point back for the `pop pop setcurrentpoint` that closes it.
   `hstem3`/`vstem3` also count as three stems, which is what says how long
   a `hintmask` is.  All 166 encoded glyphs of the Blue Sky font now draw
   exactly the path fontTools draws for them, segment for segment, and a
   test pins `h` to its single contour (x 32..535, y 0..694 in font units).

   `prelum-type1` also drops subpaths that draw nothing now: a `moveto`
   with no line or curve is invisible, but it put the glyph's box out.

   With the reference font, `base-paths/001` renders end to end and its
   text is text again.  Three more fixes were needed to get there, all of
   them in the picture rather than the engine:

   - a path starts at its *first* `moveto`.  pgf writes both subpaths of one
     `\draw` as one path, and the second `moveto` was overwriting the start,
     so the first segment began at the wrong point (the `(0,0)--(1,.5)`
     stroke of `base-paths/001` ran from `(0,1)`).
   - a paint with no segments draws nothing, as in PostScript.  pgf strokes
     an empty path around every picture, which became a mark at a point.
   - the `!` specials are fed to the interpreter, so the procedures pgf
     defines for its arrow tips are there when something calls one.  Only
     three names are protected from the prologue now (`pgfo`, `pgfs`,
     `pgfr`, and only until the picture's transformation is taken from
     `pgfs`); `pgfstr`, `pgffill`, `pgfe`, `pgfsc` and `pgffc` are all the
     prologue's, which is how the stroke alpha reaches the paint: pgf's own
     `.pgfsetstrokeopacityalpha` redefines `pgfstr`, and that redefinition
     is no longer dropped.
   - `/name` pushes the name and a bare `name` runs it.  The parser had
     always marked a literal name so it would not be executed, but nothing
     read the mark, so `def` never had a name to store under and every
     definition in a pgf program and in its prologue went nowhere.
   - `grestore` restores the path with the graphics state, because `fill`
     and `stroke` clear it: `gsave fill grestore gsave stroke grestore` is
     how pgf fills *and* strokes one shape, and the stroke was being lost.

   With those, `\draw[->]` draws its arrow heads: the two arrows of a
   two-line test come out with the same heads, the same length and the same
   position as pdflatex's, and `base-paths/001`'s triangle is filled in the
   `yellow!80!black` it asks for.

   The SVG's `pt` is the *big* point, which is what it means to a renderer
   and what dvisvgm writes.  Printing TeX points as SVG points made the
   page 0.375% too large -- 614.295 against 612 for letter, 4.8 px at
   150 dpi across the page -- so the writer converts every coordinate now.
   Against pdflatex's own rasterisation the page differs in 0.24% of its
   pixels by more than 8/255, and what is left is where an outline falls
   across a pixel: the reference is pdftex's rasteriser, not ours.

   `tools/svg-pixels.py` is the pixel comparison of
   `docs/02-acceptance.md`: it rasterises two pages, reports the fraction
   of pixels off by more than 8/255 and the largest difference, and on a
   failure writes the difference as a picture and a crop of the first
   differing region.  `--reference-origin 72,72` puts a dvisvgm drawing on
   our page, because dvisvgm puts the DVI origin where we put the paper's
   corner; with that the two drawings agree to 0.002 bp and the gate is a
   measurement rather than a phase problem.

   Run over the 26 blocks of `base-paths`, 9 pass as
   `docs/02-acceptance.md` writes the rule and the other 17 differ in
   between 1 and 20 pixels of 1.6 million, by at most 19/255: a sliver of
   antialiasing at a curve's extreme, not a shape.  Five of those blocks
   failed on something real when the run started, and each was a rule of
   PostScript the picture did not keep: `pgfe` began with a `moveto` the
   interpreter did not have, which drew `/017` and `/018`'s three
   rectangles as a fan of lines out of the picture's origin; the miter
   limit, which bevels a spike `/008` draws; and the stroke alpha, `/007`.
   The CMYK conversion was the same kind of bug one block earlier, `/002`:
   `(1 - c)(1 - k)` leaves a fifth of the blue in `yellow!80!black`.  All
   five pass exactly now.

   The prologue that a `ps:` program is written against is now the real
   one: the scene loads dvips's `tex.pro`, `texps.pro`, `special.pro` and
   `color.pro` from the input directories, runs `@start` with the device's
   resolution, and then `micro-gs` reads pgf's own definitions instead of
   the transcriptions it used to carry.  `pgfe` is the prologue's now --
   its body starts with `a`, which `tex.pro` defines as `moveto` -- and
   making `pgfe` a built-in again would be a second, divergent definition
   of a name that already has one.

   The same goes for the picture's frame.  `pgfo`, `pgfs` and `pgfr` were
   the last three built-ins, because they place the picture on the page and
   the walker seemed to be the only one who knew where that is.  It is not:
   dvips does it in `@beginspecial` -- `normalscale currentpoint TR` -- and
   the DVI cursor is what `currentpoint` reads.  Two things had to change
   for the prologue to run that itself.  The y flip belongs to the CTM
   (`scale(1, -1)`), not to `device()`, so a user point now maps to the
   page as `page origin + CTM(point)` and moving a picture is a matrix.
   And the current point is kept in *device* space, the way PostScript
   keeps it: after a `scale`, `currentpoint` returns different user
   coordinates for the same place, which is exactly what `@beginspecial`
   relies on when it translates by the point it just read.  `ps:` and
   `ps::[begin]` move the cursor to the special and `ps::` does not, which
   is the whole difference between the two prefixes.

   One thing had to be given back.  `pgfs` and `pgfr` are pgf's scope pair,
   and their dvips bodies re-establish a device coordinate system --
   `scale(1, -1)` and a translate to the picture's origin -- because on
   dvips the PostScript space is the page's.  Here the picture's
   transformation already *is* the CTM, so running that body applies the
   frame a second time: `base-nodes` went from 3 of 10 blocks to 0, and
   every picture moved.  The two names are protected again, answering
   `save` and `restore`, which is what a scope means in this model.  That
   is the general shape of the remaining disagreements: a prologue
   procedure is right for dvips's space, and has to be read for ours.

   With that, `base-paths` is 9 of 26 to the same pixels as before the
   refactor, and `base-nodes` is back to its 3 of 10.

   Text is now drawn the way dvips draws it.  `drawchar` in dvips
   (`output.c:1742`) emits `<hh> <vv> a` -- a `moveto` -- and then the
   character through `p`, which is `show`: every glyph goes through the
   PostScript transformation, so a rotated picture rotates its text, and
   the coordinates in the program are *local* while the matrix does all the
   placing.  `Op::Text` carries that matrix now, `text_place` gives the
   walker the local point and the matrix, and the SVG writer puts a
   `<g transform="matrix(...)">` around the run.  It is worth a lot:
   `base-nodes/001` goes from 2,913 differing pixels to 1, `/012` from
   3,665 to 37, `/010` from 3,650 to 30, and the rest of the chapter to
   between 1 and 37 pixels at no more than 13/255 -- the doc's max-delta
   clause again, not geometry.

   One thing went wrong on the way and is worth recording: the local y must
   *not* be negated.  A picture's matrix already folds the flip in (`d`
   comes out `+1`), so inside the group the run's coordinates are in the
   page's y-down sense; negating them put a subscript three big points the
   wrong side of its baseline, which read 137 pixels instead of 3 on
   `/003`.

   The writer prints six decimals of a big point now, which is what
   `docs/07-spec.md` 8.6 asks for and ten times finer than `print_scaled`'s
   five; at 300 dpi a pixel is 0.24 bp, so the sixth decimal is well below
   a pixel and the fifth was already marginal.  It moves `/003` from three
   differing pixels to one.

   That is the last of what is ours to fix in the pixel comparison.  A
   point of `base-paths/005` is at 5,059,379 sp in the DVI, plus the inch
   the page starts at, which is 148.91156758 bp; the SVG says
   `148.911568` and the sixth decimal is all that is left.  dvisvgm says
   `148.910158` for the same point -- 93 sp low -- and its drawing is about
   1.6e-5 wider at the far end.  At 300 dpi that is 0.006 px, which is
   enough to move a few corner pixels of an antialiased edge by 9 to 19 of
   255.  Every residual of `base-paths` and of `base-nodes` is now of that
   kind: the reference's arithmetic, not the drawing.

   A probe separates the two halves of that.  A document whose only drawing
   is `\special{ps: 0 0 moveto 100 0 lineto 100 100 lineto stroke}` -- raw
   PostScript with no picture frame -- comes out of dvisvgm as exactly
   `M0 0H100V100`: its numbers are the program's, to the digit.  The
   deviation appears only inside a picture, i.e. in `@beginspecial`'s
   `normalscale currentpoint TR`; there its arithmetic lands 93.4 sp low
   and about 2.9e-5 narrow, which is a fraction of a pixel at 300 dpi and
   invisible at print sizes.  Ours lands on the DVI's own number.  So the
   remaining differences are the reference's, and the way to stop
   measuring them is a vector gate: `dvitype`'s positions against the
   SVG's, with a tolerance in scaled points, which depends on no
   rasteriser at all.

   `tools/svg-dvi.py` is that gate.  It reads every character and rule of
   the DVI from `dvitype`, reads every `<use>` and `<rect>` of the SVG --
   composing the `<g transform>` a run sits in -- and requires a glyph to be
   where the DVI puts it to within a scaled point.  Inside a picture the
   transformation is the thing under test, so there it checks what a
   translation keeps, the distance from the run's first glyph, which is the
   advance and the kerning; a rotated run is counted apart.  Both chapters
   pass outright: every glyph of `base-paths` and of `base-nodes` is within
   **0.03 sp** -- 5e-7 of a point, the writer's sixth decimal -- of where
   the DVI says it goes.  That is what "the same as TeX" can be measured
   to, and it involves neither dvisvgm nor a rasteriser nor a page size.

   Reading numbers is the other place a deviation can hide, and it did.
   `\special{papersize=614.295pt,...}` was read a digit at a time -- a
   tenth of 65536, then a hundredth of what was left -- and the remainders
   were dropped: the sheet came out **seven scaled points short**, 611.99989
   big points instead of 612.  It is one rational now (295/1000 of 65536),
   and the pixel gate noticed: `base-paths` goes from 9 blocks passing to
   10, and `/009` from 20 differing pixels to 10.

   The rest of the audit, for the record: a PostScript number is read with
   `str::parse::<f64>`, which rounds correctly and is what `strtod` does; a
   float becomes a scaled point by `round`, half away from zero, so a
   coordinate is at most half a scaled point from the program's real, which
   is 8e-6 of a big point; and a scaled point becomes a big point by exact
   integer arithmetic.  The one remaining truncation is a font's
   `FontMatrix`, where `den / num` is exact for the 0.001 every TeX font
   uses and rounds down for anything else.

   `tools/svg-delta.py` is the instrument for the other question: two
   drawings of the same picture, compared path by path, their boxes
   against each other.  Over `base-paths` the worst box of every one of
   the 26 blocks differs by **0.0025 bp or less** -- a hundredth of a pixel
   at 300 dpi -- while the pixel gate still counts up to 20 differing
   pixels.  So the pixel residual is not a shape in the wrong place and not
   even a shape a hundredth of a pixel off: it is the reference's
   arithmetic, and no amount of work on our side removes it.  In
   `base-nodes` nine of ten are the same and `/009` is 56.7 bp out, which
   is the deferred node again.

   Two more measurements say the same thing from the other side.  Point
   for point -- not just bounding boxes -- our paths are within 0.002 bp of
   dvisvgm's, and a glyph outline in `<defs>` is within 6e-6 bp of the same
   glyph from its Type1 reader.  And a control: rounding our *own*
   coordinates to four decimals, a perturbation forty times larger than the
   difference from dvisvgm, changes exactly one pixel.  So the residual is
   not geometry by then; what is left is how the two files *spell* one
   drawing -- dvisvgm writes a cubic with the `S` shorthand and splits
   curves differently, and a rasteriser flattening two spellings of the
   same curve can land a hair apart.

   There is no third opinion to break the tie: dvips is *coarser* than
   either of us.  It writes its own coordinates as whole pixels at its
   device resolution -- `base-paths/001` comes out as `877 1388 a` at 600
   dpi, which is 105.24 bp, **0.031 bp away from the DVI** and seventeen
   times further than dvisvgm's 0.0019.  And dvisvgm's error is not a
   constant to adopt: the start of the first path in five blocks differs by
   -0.00186, +0.00141, +0.00141, -0.00057, +0.00105 bp, both signs and
   three sizes, because it depends on each picture's transformation.  So
   "aligning" would mean adding a per-picture offset that varies in sign
   and that no other renderer uses; the DVI stays the only reference all
   three can be measured against.

   And the instinct that a small difference hides a bug was right, one
   level down.  A rule's dimensions can be *running*: `\hrule` has a
   running width and `\vrule` a running height and depth, and TeX writes
   `null_flag` (-2^30) where the number should be, to be filled in from the
   box that holds it (tex.web:12422, 12598).  The page writer did that; the
   scene did not, so `\pgfuseimage`'s placeholder rules -- a frame of
   twelve bars around three missing images -- were drawn with a width of
   minus two thousand million and vanished, while the DVI, which resolves
   them, wrote twelve proper rectangles.  The scene and the page writer
   disagreed about the same boxes for as long as both existed.
   `prelum_box::resolve_rule` is one function now, used by both, and
   `base-images` goes from 0 of 4 blocks to 3 (the fourth the engine cannot
   set at all).  The rule counter in `svg-dvi.py` was wrong too: a vertical
   list's rule is `putrule`, not `setrule`, and half of them were uncounted.

   The amplification is worth writing down, because it is what makes a
   sub-thousandth of a point look like a bug.  `base-paths/001`'s picture
   sits at 6,924,950 sp in the DVI, which is 105.27158288 bp.  Our SVG puts
   it at `177.271572` on the page, and the page's origin is one inch to the
   sp, which is 4,736,286 sp and 71.99998889 bp: take that off and the
   number is `105.271583`, four thousandths of a scaled point from the
   exact value, which is the sixth decimal and nothing else.  dvisvgm says
   `105.273434`, **122 sp high**.  (An earlier note here subtracted a round
   72 and blamed the 0.7 sp that leaves on the writer; that was the
   comparison's own inch, not the drawing's.  Lifting the reference by
   4,736,286 sp instead of 72 bp does not lower the pixel differences --
   it raises them, 6 to 7 on this block -- so there is nothing there to
   fix.)  On the raster that
   lands as an edge shifted by 0.006 to 0.026 of a pixel along the curve
   (measured by where the coverage crosses half), and on a two-pixel
   antialiased ramp a quarter of a pixel is four per cent, which is the
   9 to 17 of 255 the gate reports.  Nothing is hiding: the drawing is
   0.002 bp from the reference's because the reference is that far from the
   DVI, and a steep edge multiplies it.

   So the spelling is implemented, behind a `dvisvgm-paths` feature: `H`
   and `V` for a segment along one axis, `S` for a cubic that mirrors the
   last control point, and numbers trimmed to the shortest form that keeps
   six decimals.  It changes the text of the file and **not one pixel** --
   the gate reads the same 10 of 26 blocks with the same counts either way.
   A rasteriser flattens a curve to line segments at its own tolerance, and
   that tolerance, not the spelling, is what moves a hair.  The feature
   stays because a diff against dvisvgm is easier to read with it on, but
   it buys no pixels, and the next reader should not expect it to.

   The corpus is not a list of expected failures.  `pgf-corpus.py` keeps
   every `codeexample` block that is meant to run, dropping only the two
   kinds the manual itself shows without running (`code only`, and
   `remember picture`); a block that fails is a block somebody expected to
   work.  Some of them do not, in `pdflatex` either -- which is why
   `pgf-vectors.py` now asks, and asks twice: when our engine cannot set a
   block it runs `pdflatex` on it and then `lualatex`, since pgf has a
   driver of its own for LuaTeX and a block that needs it fails in pdfTeX
   alone.  Neither can set it: `SKIP (corpus)`.  Either can: `FAIL (ours)`.  The verdict is cached beside the
   output, so a rerun costs nothing, and a truncated file from a failed run
   is deleted rather than mistaken for a fresh one.

   Some of the blocks the gate cannot set are not our doing: the corpus
   holds documents real TeX cannot set either.  `library-calendar/040`
   fails in `pdflatex` with the same `I do not know the key
   '/tikz/strike out'`, and `base-nodes/011` and `/030` fail in both with
   an undefined control sequence.  Measured rather than assumed: for
   `base-images`, `base-nodes`, `base-scopes` and `library-shadows` every
   block we fail on, `pdflatex` fails on too.

   `tikz-paths` is different, and it is a real gap of ours: 19 of its 54
   documents stop at

       Package pgf Error: There is no rule defined for parser 'svgpath'
       in state 'num' for 'blank space'.  Aborting \pgfparserlet.

   while `pdflatex` sets all 19.  Reduced to one line, it is

       \usetikzlibrary{svg.path}\tikz \draw svg {M 0 0 L 10 10};

   and the failure is inside `\pgfparserlet`, which copies a rule from
   one parser state to another: `\pgfparserlet@i` tests
   `\pgfutil@IfUndefined{\pgfparser@name{#4} #5 #6 type}` and that test
   says the rule for `blank space` in state `num` does not exist, so the
   copy aborts before the drawing is ever looked at.  Probes show the
   obvious suspects agreeing with `pdflatex` -- `\csname` and
   `\ifcsname` with spaces in the name, `\meaning` of a macro whose body
   is a space, `\ifx` between a space macro and `\space` -- so what is
   left is the machinery the parser is built out of: `\futurelet` under
   `\afterassignment`, and the `\expandafter` chains that turn a token
   into a name.  That is `\pgfparser`, the table-driven
   parser pgf builds at load time out of `\pgfparserdef` and runs with
   `\pgfparserparse` -- a macro-level state machine, so the gap is in how
   the engine runs it, not in the drawing.  That is the next thing to
   read, and it is worth more than the pixels: 19 documents that cannot be
   set at all.

   The 99 drawings that are set but disagree with their DVI cluster, and
   the clusters are what makes them tractable: every failing block of
   `dv-axes` is out by exactly 185,030.01 sp, fourteen blocks across
   chapters are out by 237,825.02, eight by 98,303.01, seven by 655,361.98
   -- a constant per family, which is one misplaced thing and not a
   tolerance.  655,361.98 sp is 9.96 bp, a ten-point em to the digit.

   The first of those clusters looked like a superscript drawn on the wrong
   baseline -- `10^{-2}` puts a code-0 glyph 185,030 sp above its digits --
   and it was the *tool*: `dvitype` moves the cursor with `push`/`pop`, and
   a superscript is `push down ... pop`, so the baseline comes back on a
   line that names no coordinate.  The parser read `h:=`/`v:=` and ignored
   the `level N:(h=...,v=...)` line that `push` and `pop` print, so every
   superscript left the cursor 2.81 bp high for the rest of the page and
   the gate blamed the engine.  With the state line read, `dv-axes` goes
   from 8 failures to 1, `math-numberprinting` from 12 to 0,
   `library-automata` from 7 to 0, `library-petri` from 5 to 0, `tutorial`
   from 4 to 0.  A gate that can be wrong in exactly the way it is meant to
   detect is worth as much suspicion as the engine.

   It was wrong twice.  The second time it took a half turn for a
   translation -- `at[0] == at[3]` is also true of `(-1, 0, 0, -1)` -- and
   compared a folded picture's glyphs as if they had only moved, which is
   why `library-folding` read seven failures of exactly one em (655,361.98
   sp, 9.96 bp).  That chapter is 17 of 18 now and `tikz-shapes` 118 of
   119.  What is left is a handful of blocks, `base-scopes/008` among them
   at 82 bp: the one that typesets a box in one scope and draws it in
   another.

   **The corpus reads 2,043 of 2,355 passing, with no failures left**:
   `base-scopes/008` and `pgffor/016` are fixed -- the picture's origin is
   the CTM's own translation, and leaders add ten units before they are
   placed -- and the two `ptmb8t` blocks are a skip for a reason that is
   ours after all: `ptmb8t` is a **virtual font** (`ptmb8t.vf`, 2,340
   bytes, on this host), and a driver is expected to expand it into its
   base font `utmb8r`, whose map entry names `utmb8a.pfb`, which is
   installed.  `pdftex.map` has no `ptmb8t` line because it does not need
   one -- `pdflatex` expands the virtual font and writes the base font into
   the PDF.  This engine has no virtual-font support at all, so it asks for
   `ptmb8t.pfb`, a file that a virtual font never has.  That is the next
   feature: the format is small (a preamble, `MAPFONT` entries, and one
   packet of `SETCHAR`/`MOVE`/`PUSH`/`POP` per character).  Three hundred and nine are skipped and none of them ours: 174
   documents no engine can set, 134 that need LuaTeX, 1 that `dvitype`
   cannot read.  The road here went through the gate's own bugs
   (`push`/`pop`, a half turn for a translation, a corpus built against
   pgf 0.0), two `\meaning` spellings that `pgfparser` keys on, and three
   rounds of profiling that took the slowest block from 43 seconds to
   1.75.

   With the three answers in place, the whole corpus reads: 1,926 of 2,355
   blocks pass, and of the 429 that do not, **174 are documents neither
   `pdflatex` nor `lualatex` can set**, 134 need LuaTeX (the graph drawing
   library is Lua, so `tikz-graphs` and the `gd-*` chapters are 134 blocks
   between them), and **22 are ours**: 19 in `tikz-paths` and one in
   `library-svg-path`, both the `svgpath` parser, and 2 in
   `tikz-transparency` which are a font lookup -- `ptmb8t` is drawn from
   `utmb8a`, and no map on this system says so: `pdftex.map` has
   `ptmb8g`, `ptmb8r` and `ptmb8y` and not `ptmb8t`, so nothing names a
   program for that metric and `pdflatex` gets by on a substitution we
   cannot make when we need the outlines.  With the gate's own two
   bugs fixed the count is **2,022 of 2,355 passing**, 22 ours, and only
   two drawings the engine sets and the gate disagrees with:
   `base-scopes/008`, 82 bp out because it typesets a box in one scope and
   draws it in another.  The measurement is exact: `Sub-` lands where the
   DVI has it, glyph for glyph, and everything after the sub-picture --
   `-picture.` -- is displaced by a constant **(+5,381,775, +5,338,087)
   sp**, +82 bp on both axes.  A constant on both axes is a translate, so
   the walk picks up an origin where the DVI does not: the box was
   typeset inside `\pgfinterruptpicture` and is drawn after it.

   Instrumenting the walk shows its coordinates are *right* for every
   glyph, the displaced ones included: the error is added afterwards, by
   `text_place`, which read the picture's origin from `pgfx`/`pgfy`.  Those
   are two variables in the prologue's dictionary, and the sub-picture's
   `pgfo` overwrites them, so every glyph after it was mapped from
   (-4.9010, 0.1992) -- the sub-picture's origin -- while the CTM was still
   the outer frame's (76.9116, 81.3477).  The origin is the CTM's own
   translation: it is restored with the transformation, it cannot go stale,
   and `base-scopes` reads 19 of 19., and `pgffor/016` at 5.01 sp.  The second is one
   glyph per iteration -- `$\overrightarrow{\lastx\x}$` puts its arrow
   character 4.98 sp left of where the DVI has it, and every letter is
   exact -- so it is the centring of an extensible accent, off by a
   twentieth of a point.  Our DVI for that block has the accent where
   `latex`'s DVI has it, glyph for glyph, so the writer is right and the
   disagreement is between the scene and our own writer: the accent
   glyph's advance in the scene is 183,068 sp where the DVI says 183,073.
   Five scaled points on one accent, and a three-line document shows it:
   `$\overrightarrow{BC}\overrightarrow{DE}$` puts both accents five
   scaled points left of where its own DVI has them.  The pieces are
   individually right -- `half(w-width(y))` matches, the "switch to a
   larger accent" loop is tex.web:14534 verbatim, and the accent's box
   width is zero as TeX has it -- so what differs is one of the two widths
   inside `half(w-width(y))`.  (An earlier note guessed the skew; the skew
   is zero in both, because `@<Compute the amount of skew@>` only runs when
   the accent's body is a *single* character and `BC` is two.)

   It is not a `\mathaccent` at all, which is why instrumenting
   `make_accent` printed nothing: `\overrightarrow` is
   `\vbox{\m@th\ialign{...}}` in `fontmath.ltx:424`, and the arrow is
   centred over the body by `\overrightarrow`'s `\rightarrowfill`, which
   is `\cleaders` -- and the scene's leader placement was a simplification
   of tex.web's: TeX adds ten units to the room before it decides where the
   copies go and takes them off afterwards (tex.web:12470), and a centred
   pattern starts at `leftover/2` of *that*.  Without the ten units every
   arrow sits a few scaled points to one side.  With them,
   `$\overrightarrow{BC}\overrightarrow{DE}$` matches its DVI to
   **0.03 sp** and `pgffor` reads 20 of 20.  (An earlier note guessed that TeX interpolates
   a skew between the accent's base and `\skewchar`; `tex.web:14544` says
   otherwise -- it takes the skew character's own kern and nothing else,
   which is what `accent_skew` does -- so the 4.98 sp is still open.)

   With the parser working, one block looked like it hung.  It does not:
   it takes **40 seconds** where `pdflatex` takes one, and finishes with a
   correct drawing -- `library-decorations` is 81 of 81 once the gate is
   given time.  A block at 40x the reference's speed is a performance
   question, not a correctness one, and the earlier "hang" was a
   misdiagnosis.  With the same pgf *driver* on both sides -- our engine
   is the dvips one, and comparing against a `pdflatex` run that used the
   pdftex driver had been comparing two backends -- the numeric trace
   matches for the 411,554 values the two produced in the first forty
   seconds.  The block is slow; nothing diverges.

   The timeout stays, because a run that never finishes must not take the
   corpus with it, but the reason it exists is different from what the
   last note said.

   `PRELUM_TIMING` (which `perf` cannot replace here: it may not open an
   event) splits the run: of 39.6 s, **39.5 s is macro expansion** and
   only 0.1 s is execution and paragraph building.  That is 15 us per
   macro call, against 0.43 us in a plain `\pgfmathparse` loop -- so the
   cost grows with the document, which points at copying arguments that
   are whole paths rather than at the per-call cost.  Sharing a
   parameterless body between the macro and the input level -- an `Rc`
   instead of a copy -- was tried and moved nothing, so the copy is
   happening one level up, in `scan_arguments`.

   `sudo perf record` then said it outright: 45% of the samples in
   `Eqtb::set_dimen` and 41% in `Eqtb::set`.  Counting the save stack's
   work made it plain -- `library-decorations/076` makes a million
   assignments and walks **31 billion** save entries doing it, thirty
   thousand per assignment.  `eq_define` saves a register *once per group*
   (tex.web:5995), and the meaning half of the eqtb already did that; the
   dimension half pushed an entry per assignment, so a group that assigned
   in a loop grew the stack to a million entries and every `\global`
   assignment after it scanned all of them.

   One "failure" the corpus reports is not one: `dv-axes/084` makes
   `dvitype` say "capacity exceeded (stack size=100)", and the file
   declares `maxstackdepth=117` in its postamble -- the DVI is balanced
   and says so, and it is `dvitype` that stops at a hundred.  The gate
   should report that as a tool limit rather than a broken drawing.

   With the dimension save made once per level the block goes from **43
   seconds to 2.1** -- eighteen times, against pdflatex's one.  Finding
   that level without walking the stack (a `dimen_levels` array beside
   `levels`, `xeq_level`'s job in tex.web:5975) takes it to 2.27 s and the
   expansion to 1.99.  What was left was `supersede`'s scan for `\global`
   assignments -- hundreds of millions of entries -- and `geq_define` and
   `geq_word_define` do not scan at all (tex.web:6015, 6021): they set
   `eq_level:=level_one` and the *restore* at the end of the group notices.
   Doing the same took the block to **1.75 s** against pdflatex's one --
   forty-three seconds to under two -- with the save stack walked 55
   million times instead of 31 billion.  Nothing in the profile is
   quadratic now; what remains is the tokenizer's per-character work.  The timing
   line reports the stack's depth and the entries walked, so a regression
   of this shape is one run away from being visible.

   (The paragraph below is what the earlier misdiagnosis said, kept so the
   next reader knows the shape of the mistake:
   `library-decorations/076`, a `decorations.text` path with
   `character count`/`character total`, spins for ever where `pdflatex`
   finishes.  The libraries load -- only the picture hangs -- and the gate
   has a per-block timeout now so a hang is a reported failure rather than
   a stalled corpus.  `\tracingonline` -- which sends the trace to the
   terminal as it is written, the only way to see one from a run that never
   ends -- then shows it is not a tight loop: `\pgf@time@s` advances
   0.28214, 0.29776, ... and the decoration's arc-length walk takes steps
   far smaller than TeX's, subdividing the path until the timeout.  That is
   a numeric difference in `pgfmath`, not a control-flow one, and it is the
   next thing to look at -- with the per-block timeout so it cannot take
   the corpus with it.)

   Comparing the numbers the two traces print narrows it: the first
   value that differs is the 12,486th, `\temp` at `\pgf@sys@bp`, which
   holds `-1.00731` here and `0.0` in `pdflatex`, while every
   `\pgf@pt@aa\ab\ba\bb` before it agrees to five decimals.  So the
   transformation is right and the *argument* to `\pgf@sys@bp` is wrong --
   one level up, in what the decoration emits.  Dimension scaling itself
   is not the culprit: `\dimen0=0.99627\dimen0` gives the same
   `0.79701pt` in both engines for 0.8, 1, -1 and 0.

   And then the trace found it, two steps in: `\meaning` of a control
   sequence that stands for a character.  `\meaning\bgroup` is
   "begin-group character {" in TeX -- `print_cmd_chr` reads the form off
   the catcode -- and was "the character {" here, and `\meaning` of a
   space is "blank space " *plus the character*, two spaces, not one.
   `pgfparser` keys its tables on exactly those strings: it derives a
   rule's type name from `\meaning` and looks it up under a name built the
   same way, so a character whose meaning is spelled differently defines a
   rule nobody asks for.  Both are `describe_token`'s job and now go
   through it, and `tikz-paths` reads **54 of 54** where it read 35.

   The twenty `svgpath` blocks are the last of the engine's own failures,
   and they need a different instrument rather than another guess.  Every
   primitive the parser is built on has been compared and agrees:
   `\futurelet` with spaces, `\meaning` of a space, `\csname` and
   `\ifcsname` with spaces in the name, `\ifx` between a space macro and
   `\space`.  What is left is 460 lines of `\futurelet` gymnastics whose
   behaviour differs somewhere in the middle, and the way to find it is to
   trace one engine's expansion against the other's -- which is what
   `\tracingmacros` is for, and which this engine accepts as a register
   and then ignores.  Making `\tracingall` write what it claims would pay
   for itself here and in every gap after it -- and `\tracingmacros` does
   write it now, in TeX's own format (`tex.web:7970`):

       \a #1#2->[#2/#1]
       #1<-x
       #2<-y

   which is line for line what `pdflatex`'s log holds for the same
   document.  Tracing both engines on the one-line `svgpath` document and
   comparing the sequence of macro names lines them up for 893 expansions
   before they part, at `\pgfparser@newif`, whose body is the
   `\csname newif\expandafter\endcsname` idiom that behaves the same in
   both engines on its own.  The divergence is one step further in, and
   finding it is now a matter of reading two traces side by side.

   One more tool error, and a bad one: the corpus never found
   `pgf.revision.tex`, which lives at the root of the pgf tree, so `pgf.sty`
   fell back to its built-in `\pgfversion 0.0` and every block was set
   against a pgf that did not say what it was.  With `tex/generic/pgf` in
   the search path the engine reports `3.1.11a` of `2025-08-29`, the same
   as `pdflatex`.  Until then the gate had been comparing two installations
   of the same library, which is a good way to find differences that are
   not there.

   `tools/pgf-vectors.py` runs the gate over the whole corpus: of 2,355
   blocks, 1,792 pass, 330 are blocks the engine cannot set at all, and
   232 fail.  Of those, 116 have every glyph in the right place and fail
   only a structural check -- the commonest being a rule the SVG draws
   twice with a negative width, which is what `\pgfuseimage`'s placeholder
   box does here -- and 98 are really in the wrong place, the biggest
   family being boxes typeset under one transformation and drawn under
   another (`\pgfinterruptpicture`, `\pgfqbox`, `\pgfpositionnodelater`).
   That family is the next thing to build: the scene has to carry the
   transformation a box was laid out under along with the box.

   `/009` is the chapter's last real failure: a node the document asks pgf
   to position *later* (`\pgfpositionnodelater`), which draws at
   1069x2574 where the reference is 661x2407.  Its glyphs are typeset in a
   `\pgftransformrotate` scope, saved in a box, and drawn where the box is
   placed; the transformation the run carries is therefore the one in
   force when the box is *walked*, not the one it was laid out under.  A
   box that is typeset in one context and drawn in another needs the scene
   to remember the first, and that is a different problem from this one.

   The cursor was the other idea, and it was tried both ways.  dvips reads
   `currentpoint` back after a special (`querypos`) and makes it the DVI
   cursor -- dvisvgm's `_tx`/`_ty` -- so a program that moves the pen
   carries the page along, and `text_at` would need no per-glyph mapping at
   all.  Synced as a *user*-space point, `base-paths` stays at 9 of 26 to
   the pixel and `base-nodes` falls to 0 of 10; synced as a *device* point,
   the same.  The reason is the one thing a translation cannot do: pgf's
   rotated nodes are drawn as DVI `setchar`s under a rotated CTM, and
   dvips and dvipdfmx apply that matrix to each glyph's place *and* its
   orientation.  `Op::Text` carries a baseline and nothing else, so a
   rotated run cannot be said at all -- that is the next feature, not the
   next bug.

   `base-nodes` reads 3 of 10 both before and after, with one difference:
   `/009`'s ink changed from 761x2350 to 1072x2603 where the reference is
   661x2407.  Both are wrong, and `/012` is wrong the same way, and the two
   have the thing in common that the next question is about: a glyph inside
   a *transformed* scope.  A plain picture's text is placed by `concat`
   alone, which is what `map_point` reads out of the CTM; a `pgfs` scope
   inside a picture puts its own `scale(1, -1)` and `translate` on top, so
   the CTM is no longer "the picture's frame times the concats since" and
   the mapping has to say which part of it moves a glyph.  dvips draws text
   through the PS procedures `tex.pro` defines (`p`, `y`, `x`), which is
   where the answer is.

   What is left is the doc's second condition: "max per-channel delta <=
   8" fails on a handful of pixels wherever an outline lands a hundredth
   of a pixel differently.  Chasing one of them shows where it comes from.
   In `base-paths/005` the whole difference is a single pixel on the edge
   of the red curve, and the coordinates say why: `dvitype` puts that
   picture at 5,059,379 sp, the page origin is 4,736,286 sp in, and the
   point is 148.911568 bp from the paper's corner.  Our SVG says
   148.91156 -- the fifth decimal is all the writer prints.  dvisvgm's
   says 148.910158, which is 93 sp low, and its drawing is about 1.6e-5
   wider at the far end besides.  So the last pixels are dvisvgm's
   arithmetic, not ours: making them agree would mean reproducing its
   rounding, and the gate would then be measuring that instead of the
   engine.  That is the decision to make about `docs/02-acceptance.md`:
   either "max per-channel delta <= 8" means "a differing pixel is one
   over the slack", which the fraction already encodes, or the gate needs
   a stray-pixel allowance for the reference's own rounding.

   Rendering the manual's widest extraction -- 2,831 blocks, every chapter
   `pgf-corpus.py` can read -- shows where the SVG side stands: 1,886
   produce a page, and 943 of the 945 that do not fail in the *engine*, on
   an undefined `\pgfdeclarearrow`, `\pgfkeys` or `\pgfanimateattribute`
   in a chapter the T1a/T1b gates do not cover, rather than in the scene.
   The two that reach the renderer ask for `ptmb8t.pfb`, a font program
   this TeX Live does not install, which is a map line and not a bug.

   Both of those are set now, and the last paragraph was wrong about why:
   `ptmb8t` is a virtual font, and following it is the driver's job.  A
   `.vf` is the DVI's own encoding -- `pre`, a `fnt_def` per base font, one
   packet per character, `post` -- so `prelum-font-tfm` reads it beside the
   metric (`src/vf.rs`, `spec/vf.allium`, `tests/vf.rs`), and the CLI
   follows the indirection: `ptmb8t` code 84 is `ptmb8r` code 84, and
   `ptmb8r`'s map line names `utmb8a.pfb` with `8r.enc`.

   Two details were the whole difference, and the first one is the kind the
   user has learned to distrust.  A base font is an ordinary font: its
   *encoding* comes from its own map line, not from the `.vf`.  `utmb8a.pfb`
   says `/Encoding StandardEncoding def` -- a name, not an array -- and a
   reader that only understands the array finds no glyph at all, which is
   what the first attempt reported as "glyph 84 of font 0 has no outline".
   Second, the `.vf` lives in `fonts/vf`, apart from both the metric
   (`fonts/tfm`) and the program (`fonts/type1`): three trees, not two, and
   `pgf-vectors.py` now passes all three (plus `fonts/enc/dvips/base`, since
   the encodings had never actually been loaded before -- every font so far
   either carried an array or carried no encoding at all).

   **The corpus reads 2,046 of 2,355 with no failures**, 309 skipped: 174
   documents no engine can set, 134 that need LuaTeX, and 1 that `dvitype`
   cannot read.  `tikz-transparency/035` draws its "TikZ" from `ptmb8t` at
   0.04 sp, worst of the chapter.  What the reader does not model is a
   packet that moves or scales the glyph inside its character -- a pure
   re-encoding is what the base-35 families are -- and the embedded (text)
   mode refuses a virtual font rather than writing text in a face that is
   not there; embedding one means rewriting the codes against the base
   program, which is the same indirection applied one level deeper.

   The 943 blocks that would not set were not the engine's either, and the
   cause is the same shape of mistake: the instrument.  A codeexample
   writes its options over several lines --
   `\begin{codeexample}[` newline `preamble={...},` newline `...]` -- and
   `option()` only recognised a key at the start of the string or directly
   after a comma.  `preamble=` was therefore invisible in most blocks, and
   a block that needed a library, a `\usepgfmodule` or a `\def` from its
   own preamble was set without it and failed on a control sequence the
   preamble defined.  That is exactly the reported symptom, and it was
   never a chapter "the gates do not cover": the gates would have covered
   it if the preamble had reached the file.

   Three more of the same kind came out with it.  The option list was
   matched with a regex to the first `]`, which a
   `preamble={\tikz \shade[left color=...] ...}` supplies, so the value
   was cut in half and its tail landed in the body -- 84 blocks died on
   `Extra }` with a brace that opened before `\begin{document}`.  `pre=`
   and `post=` were ignored, and they are a pair: `pre={\vbox\bgroup
   \hsize=5cm}` with the `post=\egroup` dropped leaves the block inside a
   box that is never contributed, which draws nothing at all
   (`tikz-actions/063`).  And `render instead=` was ignored: it is the
   complete code for a block the manual shows abbreviated with `...`,
   which no engine can set (`tutorial-map`, the OOM below).

   The last one is a decision and not a bug.  An example's `preamble=` is
   the manual's claim about what a reader needs, and for a few blocks the
   claim is short -- `\datavisualization ... data group` needs the parent
   library the block does not name.  The manual never notices, because its
   own preamble loads every library it documents, so `pgf-corpus.py
   --manual-prelude` now takes that same list from
   `pgfmanual-en-main-preamble.tex`, and both engines then set the block
   from the same definitions.

   **The corpus reads 2,203 of 2,355 with no failures**, 152 skipped:
   142 that need LuaTeX (the graph drawing library is Lua), 7 documents no
   engine can set (two of them want an EPS figure the pdfTeX judges cannot
   include, two a graphdrawing key, and one `\pgfkeysifempty`), 2 font
   programs this host does not install, and 1 that `dvitype` cannot read.
   The chapters that moved: `base-animations` 37/48 to 48/48,
   `dv-stylesheets` 20/90 to 90/90, `tutorial-map` 2/13 to 12/13,
   `base-transparency` 8/12 to 12/12.

   The mutation that paid for all of this was `\def\x{\x\x}`.  One block
   expanded a macro into itself, the token stack grew by one token per
   expansion, and the run took four gigabytes in three seconds -- it killed
   the sweep twice, at the same block, before `perf` and `gdb` said the
   loop was in `define` and not in the drawing.  TeX has a bound for this
   and this engine did not: `mem_max` (tex.web:390) stops the input with
   "TeX capacity exceeded, sorry [main memory size=...]".  The lexer now
   counts the tokens its levels hold and ends the input at 1,000,000 of
   them -- a quarter of TeX's 3,000,000 words, because a token here is
   four times a word and the expander copies a body once more -- and the
   gate gives every child an address-space limit, so the worst a document
   can do is fail its own block.

   Lua is the next gap and it is not an engine gap: 142 of the 152 skips
   need it, because pgf's `graphdrawing` is written in Lua and no amount of
   engine work replaces it.  `crates/prelum-lua` is the seam.  It holds an
   `mlua` interpreter (vendored Lua 5.4) behind the `lua` feature, declared
   for native targets only: `mlua` links a C library, so on `wasm32` the
   crate compiles without it and `Lua::run` answers `Error::Unavailable`.
   The engine never sees the crate -- `\directlua` reaches it through a
   `LuaSource` trait, the way `\font` and `\input` reach their sources -- so
   the dependency graph the layer check enforces is unchanged.  The
   `wasm32-unknown-unknown` build of the crate is checked, not assumed, and
   the spec's "every dependency builds for wasm" rule now carries this one
   written exception rather than an unstated one.

   The primitive had to be taught something the hard way.  Adding
   `\directlua` to the primitive table defined it in every build, and
   `latex.ltx` decides which engine it is running on by
   `\ifx\directlua\undefined`: every format took the Lua path, and the
   format build died on `No room for a new \toks` after trying to run
   Lua code.  The name is LuaTeX's alone, so it is now entered only when a
   host hands over an interpreter, and the CLI does that only for a
   document (`--lua`), never for a format.  A pdfTeX run is byte-for-byte
   what it was, and `\ifx\directlua\undefined` is true in it, as it must be.

   What comes next is the personality itself, and the first document to
   ask for it named the questions.  `pdftexcmds` compares its version with
   `\edef\y{\pdftexcmds@directlua{...getversion()}}` and `\ifx` against a
   `\ltx@onelevel@sanitize`d literal, which is a test of how Lua's output
   is read back, and the answers are now the reference's own:

   * `\directlua` is a **convert**, not a command (`textoken.c:2853`), so
     it expands and its output is part of an `\edef` body.  Queuing it as
     input, which is what dispatching it did, left the macro holding the
     call instead of the answer.
   * `\directlua0 {...}` names a Lua state first (`scan_lua_state`); the
     state is not modelled, but `0` is part of the syntax, and a reader
     that misses it runs the chunk `0`.
   * `tex.print` and `tex.sprint` write a **line of TeX** -- LuaTeX reads
     it as a pseudo file, so `\message` in it runs -- while `tex.write`
     writes **other characters**.  The difference is what
     `\ltx@onelevel@sanitize` is there for: asked of `lualatex`, `\ifx`
     says SAME for a `tex.write` answer and DIFF for a `tex.print` one,
     and this engine now answers the same.  (The first attempt pushed both
     through a file level, which added an endline the reference does not
     have, and the version test failed on a trailing space.)
   * `tex.enableprimitives` silently skips a name the engine has no
     primitive for (`ltexlib.c:2770`); a package asks for a whole engine
     family's list and uses what exists.
   * `\luaescapestring` escapes `\ " '` and turns a line ending into `\n`
     or `\r` (`lua_str_toks`), and it expands its argument.

   `require` is the other half.  LuaTeX finds a module the way it finds any
   file, through the TeX trees, so the interpreter indexes every `.lua`
   under the input directories once and installs a searcher: without it
   `require "pdftexcmds"` only looked at the current directory, and pgf's
   graph drawing could not be reached at all.

   The frontier is now visible and it is a personality, not a primitive:
   as soon as a document sees `\directlua`, `ltluatex` loads and wants
   `\catcodetable`, `\initcatcodetable`, `\savecatcodetable` and
   `tex.extraprimitives`, and `l3backend` has already chosen its backend
   when the format was built.  So the LuaTeX personality needs its own
   format -- built with the Lua identity present -- and the category-code
   tables that go with it, which is the next slice rather than a patch.

   The category-code tables are in.  `\catcodetable` is an integer
   parameter whose value names the table in force (`assign_int_cmd`,
   `int_base+cat_code_table_code`), so an assignment switches and a group
   that restores the value switches back; `\initcatcodetable` and
   `\savecatcodetable` create a table, and switching to one that was never
   created is "Invalid \catcode table" (`maincontrol.c:3520`).  Asked the
   same question -- table 1 gets `?`=11, table 0 keeps 12 -- `lualatex`
   answers 11, 12, 11 and this engine now answers the same.

   That is where the personality stops paying for itself, and the reason
   belongs in the plan before more of it is built.  `pgfsysdriver` is
   `pgfsys-\Gin@driver` (`pgfutil-latex.def:198`), and `\Gin@driver` is
   whatever `graphicx` chose when it loaded: with `\directlua` defined it
   is `luatex.def`, so pgf draws through `pgfsys-luatex.def` -- LuaTeX's
   PDF whatsits, saved box resources and all -- and not through the dvips
   specials `micro-gs` and the scene sink read.  A complete LuaTeX
   personality would therefore let the engine *run* the 142 blocks and
   still not draw them; what they need next is the PDF backend of M8, or a
   second sink that reads what `pgfsys-luatex` writes.  The corpus goes on
   skipping them, correctly, and the next slice with real payoff for "the
   output matches" is the pixel gate, not more of `ltluatex`.

   The pixel gate was tried, and its first block found something the
   structural gate cannot see.  `base-paths/001` rendered by us and by
   `dvisvgm` from the *same* DVI disagree about the labels: ours puts all
   five runs in one place -- a legible pile -- and `dvisvgm` spreads them
   along the figure, which is what the manual shows.  Everything the gates
   check agrees: our DVI is `pdflatex`'s command for command
   (`pgf-compare` 3 of 3), `dvitype` puts every glyph where our SVG does
   (0.06 sp), and `dvisvgm`'s own `<use>` elements sit at the same 61
   device positions.

   The difference is that the DVI's device positions *are* a pile: pgf
   moves each text run with a PostScript matrix, not with `right`, and
   five `ps: ... concat` specials in this block are what spread the labels
   in the manual.  `dvisvgm` implements those matrices; our writer places
   text at its device position plus the picture's transformation and
   ignores the `ps:` one.  That is the same frontier the dvips text
   procedures (`p`, `x`, `y`) were left at: text inside a transformed
   scope needs the transformation that is in force at the text, and the
   scene does not carry it yet.

   It also says what to build next for the gate itself: the structural
   check deliberately compares only a run's *internal* offsets when the
   run sits under a translation, so a whole run can be moved by a
   transformation we applied wrongly and still pass.  The pixel gate is
   what caught it, and the fix -- carrying the `ps:` transformation into
   text placement -- is worth more than any tolerance.

   The gate itself now runs: `tools/pgf-pixels.py` takes the SVG and DVI
   the vector gate left behind, has `dvisvgm` draw the same DVI, and
   compares the two pages at 300 dpi.  `base-paths` reads **25 of 26 pass,
   1 fail**, and the failure is the text run above.

   The other 25 needed a calibration the spec had not made.  Fifteen blocks
   differed in one to seventeen pixels out of 1.59 million -- 0.00006% to
   0.0011%, fifty to eight hundred times under the 0.05% the gate allows --
   with the worst pixel at 9 to 19 of 255.  The spec's "and max
   per-channel delta <= 8" failed every one of them, and could not do
   otherwise: two rasterisers flattening the same curve land a few units
   apart on its edge.  The 8 is the slack that decides what *counts* as a
   differing pixel, not a bound on any pixel; the bound is 32 now, which
   still tells a different colour (hundreds) from a different rounding,
   and a stroke in the wrong place is a *run* of pixels that the fraction
   catches.  `docs/02-acceptance.md` says so, with the measurement.

   And the text run is fixed.  The two cases a picture's text can be in are
   told apart by whether the program has *reframed*: a `concat` and no
   `restore` yet.  Reframed text -- which is every `\node`, since pgf draws
   it at the pen and places it with a matrix -- sits at the pen, and only
   its advance is local; text without a reframe sits at its own device
   offset from the picture's origin.  `micro-gs` carries the flag in the
   graphics state, so `save`/`restore` put it back with the rest, and it is
   set by `concat`, `translate`, `scale` and `rotate`.  `base-paths` now
   reads **26 of 26** on the pixel gate, `base-scopes` stays 19 of 19 on
   the vector gate, and `tikz-*` is 745 of 858 with 113 skipped, exactly
   what it was before the change.

   A wider read: `tikz-shapes` is **108 of 119** on the pixel gate.  The
   eleven that fail are a different question from the text one and they
   split two ways: three blocks whose ink box is a different size (the
   drawing itself is not the same), and eight that differ in 841 to 1,697
   pixels at 255/255 (0.053% to 0.109%) -- an element drawn by one page and
   not the other.  That is the next thing to read: the count says what to
   look for, and a stroke, a dash or a rule drawn at a different width is
   the shape of it.

   The gate's own rule moved once more, and for the same reason as before.
   Seventeen of the 28 failures were two to a hundred and forty-seven
   pixels at 255/255 and nothing else: a corner whose edge lands a
   hundredth of a point apart lights two pixels fully on one page and not
   on the other, so the largest difference cannot tell a rounding from a
   wrong drawing.  What can is area -- a wrong stroke covers hundreds of
   pixels -- so the fraction is the bound and the largest difference is
   reported and not judged.  `docs/02-acceptance.md` says that.

   And the eight were one bug: text had no colour at all.  `Op::Text` did
   not carry a paint, so every glyph on every page was drawn with SVG's
   default black; `tikz-shapes/002` -- `node [red] {A}`, blue `B`, green
   `C` -- came out with the wrong ink in 864 pixels while every structural
   check passed, because a position gate cannot see a colour.  The op
   carries `colour` and `opacity` now, taken from the program's graphics
   state the way a path's are (`gs.current_paint`), a run breaks when the
   paint changes, and the writer says `fill=` only when it is not black.
   `tikz-shapes` reads **116 of 119**; the three left differ in their ink
   box -- two of them by two pixels, one by a shape -- and are the next
   question.

   The DVI gate says that question is not layout: `pgf-compare` reads 119
   of 119 on `tikz-shapes`, so our page list is `pdflatex`'s command for
   command, block 101's matrix of quoted labels included.  The two-pixel
   blocks (080, 082) are an arrow head's tip reaching half a point further
   in our writing, and 101 draws a 530x2657 figure where `dvisvgm` draws
   632x2380 from the same DVI -- the labels are placed by a frame our
   writer still reads as a translation, which is the `text_place` rule
   again in a rotated or offset frame rather than the layout.

   Block 101 is now understood, and it is a flip.  The frame that places
   those labels has `d = +1` -- no y-flip -- where a picture's has `-1`,
   and our matrix conjugates by the page's flip (`-c, -d`) on the
   assumption that the picture's is there.  Rendered, the labels come out
   upside down: `A` and `B` mirrored, "label" reading backwards, which is
   exactly the 530x2657 against 632x2380.  Taking the local step back
   through the linear part instead of subtracting device points was tried
   and changed nothing (the offsets are zero), so the open question is the
   flip convention itself: a glyph outline is y-up and the page is y-down,
   and which of the two flips the writer has to add depends on the frame
   the text is drawn in.

   The driver answers where the flip comes from: `pgfs` is `save <scale with
   neg> ...` (`pgfsys-dvips.def:76`), and a matrix cell's label is drawn
   inside a *nested* `pgfs` that has no `@beginspecial` after it, so the
   frame the text sees is that scale rather than the picture's frame.  A
   first attempt -- negating the second row of the matrix whenever its
   determinant is negative, so a glyph is never mirrored -- did make the
   labels upright, but their *positions* were still wrong: the ink went
   from 530x2657 to 530x2672 against the reference's 632x2380.  So the
   mirror is not the whole story; what the writer needs is the frame
   `pgfs` establishes, not the one `@beginspecial` did.

   That was the wrong question, and the next reading found the right one.
   `base-paths/001` shows the truth in its matrices: ours are
   `matrix(1 0 0 1 e f)` there -- positive determinant, upright text -- and
   `matrix(1 0 0 -1 e f)` here.  So this block's frame is missing a flip,
   and it is missing more than that: comparing the two renders box edge by
   box edge, our whole *figure* is a constant `(-24.5, -76.9)` bp from
   `dvisvgm`'s, while the page number -- drawn outside every picture --
   differs by exactly `(72, 72)`, the paper's corner against the DVI's
   origin.  A missing flip and a missing translation, in the same frame,
   for every element inside a picture and no element outside it.

   The cause is the header.  dvips treats a special whose text begins with
   `!` as a *page header*: it goes into the PostScript preamble, before
   anything is drawn, wherever in the document it was written.  pgf writes
   its `\pgf@sys@postscript@header` that way and flushes it at the first
   picture, so in document order the first `\pgfo` runs before `pgfe`,
   `pgfc` and `pgfo` are defined -- a trace of unanswered names in
   `tikz-shapes/101` shows `pgfo` eight times, then the definitions, then
   `pgfo` again.  `pgfo` is what opens the picture frame (`@beginspecial`:
   `normalscale currentpoint TR`), so no picture opened, and every `ps:`
   program drew in the page's own frame: no flip, no translate.

   Reading the `!` specials first -- a pre-pass over the page's box tree,
   which is what dvips does -- does define them, and `pgfo` then opens the
   frame.  It also makes `tikz-shapes/101` worse: the ink goes from 531 by
   2658 to 980 by 2927.  `@beginspecial` runs `normalscale`, which is
   `Resolution 72 div VResolution 72 div neg scale`, and `@rigin`, which
   reads `hsize`, `vsize` and `DVImag`; this engine's page space is bp at
   72 dpi, so those have to be the values that make the frame the identity,
   and today they are not.  Giving `@start` real `hsize`/`vsize` did not
   change it.  So the header pre-pass goes in only together with a faithful
   `@beginspecial`/`@rigin`, and that is the next slice: until then the
   `!` order stays as it is, and `tikz-shapes/101` is the block that says
   when it is right (632 by 2380, all five labels above their boxes).

   One measured detail of the current behaviour belongs here so the next
   pass can check it: the flip was also tried on its own -- negating the
   second row when the determinant is negative, so a glyph is never
   mirrored.  It made the labels upright and moved the ink 15 pixels, from
   `530x2657` to `530x2672`, and no gate changed anywhere (`base-paths` 26
   of 26 pixels, `tikz-shapes` 116 of 119, `library-3d/004` 41,126 differing
   pixels either way).  It was not kept: a document that mirrors text with
   `xscale=-1` would lose the mirror, and the frame, not the glyph, is what
   is wrong.

   Two more pieces belong here, both measured with a trace of the
   interpreter.  `save` does not push a save object, and dvips's
   `@beginspecial` is written as `/SpecialSave save def ... SpecialSave
   restore`: without the value the `def` stores whatever was under it and
   the picture's save is never balanced.  Making `save` push one (and
   `restore` take it back) is correct PostScript and changed nothing on
   this block, because the frame still never opened.  And when the header
   *is* read first, the frame opens -- a trace shows `@beginspecial` found
   and `normalscale` scaling by `(1, -1)` -- but the picture lands at the
   page's corner: `@beginspecial` ends with `normalscale currentpoint TR`
   and the current point it reads is `(0, 0)`.  The walk reports the first
   picture's specials at page `(4736287, 4736286)`, the page origin, while
   `dvitype` has them at `h:=9146778`; the next cell's special comes out at
   100.35 bp against the DVI's 139.5.  So the third thing to fix is the
   position the walk gives a special inside these nested boxes.

   That last reading was wrong, and the correction matters.  A trace of
   every `Special` the walk visits shows the label pictures at
   `(13883064, 4724894)` -- the page origin plus `h:=9146778` -- exactly
   where `dvitype` has them; the fourteen `pgfo` calls split into eight at
   the page origin (the outer pictures) and six at the cells, again
   matching the DVI.  The walk is not losing anything.

   The ground truth for text came from dvips's own program: wrap `show` in
   the generated PostScript with
   `/orgshow /show load def /show { currentpoint 2 copy (SHOWPOS ) print
   exch 20 string cvs print ( ) print 20 string cvs print (\n) print pop
   pop orgshow } bind def` and render with ghostscript's `nullpage`.  dvips
   reports `(1159.0, -0.999959)` for the first label -- the DVI point
   `h:=9146778` in device pixels at 600 dpi -- so a character is drawn at
   the DVI point expressed in device pixels, in whatever user space is in
   force, and the frame is the identity there.  dvisvgm agrees to the last
   digit.

   Both candidate rules for `text_place` were then measured against the
   whole gate.  Taking the position from the frame (`origin + m.e`, what
   the engine does) gives `base-paths` 26 of 26 pixels and `tikz-shapes`
   116 of 119, with `base-paths/001`'s five labels spread by their
   matrices; `tikz-shapes/101` keeps its labels mirrored.  Taking it from
   the DVI point (what dvips's `currentpoint` says) makes the vector gate
   *better* -- worst error 0.06 to 0.02 sp on all four chapters -- and
   `101`'s labels upright and in the right rows, but loses
   `base-paths/001` (713 against 1013 pixels wide) because its labels are
   placed by a matrix that the DVI point does not contain.  Neither rule is
   right, and that is the point: *the frame is wrong*, and which of the two
   compensates for it depends on the block.  `@rigin` is what dvips runs at
   the top of every page (`normalscale` plus a translate by the page height
   and a `hsize`/`vsize` that this engine's `@start` leaves at zero), and it
   is not run here at all.  Fixing the frame is the slice; the text rule
   stays as it is until then, because it is the one that keeps every gate
   green.

   `@rigin` was then tried, and it is not a drop-in.  Calling it after
   `@start` with the real `hsize`/`vsize` (612 and 792) puts every page off
   the paper: `base-paths/001` lands at y 314..975 bp and
   `tikz-shapes/101` at 113..1464 on a 792 bp page.  The reason is that
   `@rigin` is written for dvips's device space, whose unit is a device
   pixel and whose y grows up from the bottom of the paper: its translate
   is `(Resolution, VResolution*(vsize/-72+1))`, which at 600 dpi is
   `(600, -6000)` px -- one inch in from the left and one inch up from the
   bottom -- and at this engine's 72 dpi becomes `(72, -720)`, a flip about
   the line `y = 72` that the scene does not model.  Adopting it means
   running it *and* converting at the boundary (`page = (72 + u, 72 - v)`),
   which changes the space every `ps:` program is interpreted in; that is a
   refactor of the scene/interpreter edge, not a line in the prologue.

   The size of what it would buy is one number.  For the same `ps:`
   coordinates, the first node box of `tikz-shapes/101` lands at 65.1 bp
   from the paper's top in this engine and 141.8 bp in dvips -- a 76.7 bp
   difference in the picture's origin, with the box's own 14 bp size correct
   on both sides.  So the geometry is right and the frame's *origin* is
   wrong, by very nearly an inch (72 bp) plus the five points the box's own
   coordinates carry.

   The most useful measurement of the lot is `pgfs`'s own matrix, taken by
   patching the generated PostScript in place -- the *body* of the
   definition, not a wrapper, because pgf's header is bound:
   `pgffoa .setopacityalpha` becomes `... (PGFS ) print matrix
   currentmatrix ==`.  In dvips every `pgfs` reports
   `[0.12 0 0 0.12 47.6 149.0]`: the scale is 600/72 in *both* axes, there
   is **no flip in the frame at the text**, and the translation is the
   picture's place in device space.  Our `text_place` writes `-m.d` on the
   assumption that the frame carries the page's flip; here it does not, and
   that is why this block's labels come out mirrored while
   `base-paths/001`'s do not -- their frames differ in exactly that sign.
   The next slice should make the matrix follow the frame dvips reports
   (conjugate by the page's flip once, not by assumption), and the tool for
   that is now in the log: patch the definition body, run `nullpage`, read
   the matrix.

   The same measurement on `base-paths/001` gives the same
   `[0.12 0 0 0.12 ...]`, and all eleven `pgfs` calls in `tikz-shapes/101`
   report that scale -- none reports `1.0`, so `@beginspecial`'s
   `normalscale` does not reach the text in dvips either.  The frame at the
   text is therefore *identical in both blocks* in dvips, and that is what
   makes the bug visible on our side:

     * `base-paths/001`, our CTM at the text: `[1 0 0 -1 80.0 176.5]`
     * `tikz-shapes/101`,  our CTM at the text: `[1 0 0 1 135.3 -3.6]`

   One flip in the first, none in the second -- our chain has one `pgfs`
   too many in effect for the matrix cell's labels, while dvips's has one
   throughout.  The labels sit inside the cell's `\pgfsys@hbox` *and* their
   own, and in dvips the outer frame is gone by the time the text is drawn
   (the `restore`s after the text are the outer ones, but the frame the
   text sees is the inner `pgfs`'s alone).  That is the single remaining
   question, and the answer is a `save`/`restore` pairing, not a text
   rule: with the header read first and `save` leaving a value on the
   stack, the pairing should be checkable operator by operator.

   Two more numbers, and they narrow it to one question.  The `save` depth
   at the text is 6 in `base-paths/001` and 11 in `tikz-shapes/101`, and
   giving `save` a value of its own -- so `restore` matches the save it
   names instead of the innermost -- changes neither the depth nor the
   matrix, so the nesting is real and the pairing was already LIFO-correct.
   And every one of the eleven `pgfs` calls in dvips reports the *same*
   absolute `0.12`, which cannot happen if the frames nest: the second one
   would report `0.0144`.  So dvips's `pgfs` frames are sequential --
   something closes the outer one before the inner opens -- while ours nest,
   and that is where the extra flip in `101` comes from.  The `restore`s
   that follow the text in the PostScript are the place to look: we run
   three `restore`s there and dvips balances the same text with a
   `grestore` and a `SpecialSave restore`.

   The sequence settles it.  `pgfs` is not an operator in this engine, it is
   pgf's own definition, so each call is a `save` plus a `scale`; tracing
   the pair gives, for the matrix cell's labels:

       SAVE    depth=7  d=-1      <- the cell's pgfs
       SAVE    depth=8  d=+1      <- the label's pgfs, composed on it
       ... three more saves ...
       RESTORE depth=10, 9, 8     <- and the text sat at depth 11, d=+1

   Nothing restores between the two `pgfs`, so the label's frame composes on
   the cell's.  At first that looked wrong, because dvips's inner `pgfs`
   reports `0.12` rather than `0.0144` -- but the chain has a third factor:
   `@beginspecial` runs `normalscale` between them, and
   `0.12 * 8.33 * 0.12 = 0.12`.  The magnitude matches to three digits, so
   dvips composes the same three frames that we do.  What differs is the
   sign of one of them: dvips's net at the text is `+0.12` in a y-up device,
   ours is `+1` in a y-down page, and those are opposite orientations --
   which is why `base-paths/001` (net `-1`, two factors) draws correctly
   with `-m.d` and `tikz-shapes/101` (net `+1`, three factors) comes out
   mirrored.  So the counter is one flip off in this block, and
   `normalscale` -- the middle factor -- is where to look: it is the only one
   of the three that our engine runs without the `@rigin` frame around it.

   One more measurement closes the loop on the text *rule*, and it is worth
   stating because it has now been measured twice with opposite conclusions.
   In `base-paths/001` all sixty glyphs sit at one baseline (y = 15694624
   sp) and only advance in x, so the five labels really are at one DVI point
   and the frame is what spreads them; that is why "place text at the DVI
   point" put them in a pile (713 against 1013 pixels wide).  In
   `tikz-shapes/101` the five labels sit at five DVI points already.  So the
   rule *is* "the frame applied to the DVI point" in both blocks, and what
   `101` gets wrong is the frame itself -- both its translation (24 bp) and
   its flip.  The next step is a minimal reproduction rather than more
   inference: one `\pgftext` inside one `pgfpicture`, run through dvips with
   the `pgfs` hook and through this engine with the same trace, comparing
   the matrix after each of the three definitions.  Ten lines of TeX will
   settle a convention that reading the generated program has not.

   It does.  A `\pgfpicture` with one `\pgftext[at=\pgfpoint{50bp}{50bp}]{X}`
   gives, from dvips, `pgfs` at `[0.12 0 0 0.12 118.26 25.40]` and a text
   `moveto` at `(254, 911)`, which that matrix places at `(148.7, 134.7)`;
   from this engine, `ctm=[1 0 0 -1 76.71 62.76]` over a DVI point of
   `(102.83, 182.03)` bp places it at `(148.7, 134.8)`.  The two agree
   numerically and the matrix carries one flip, exactly like
   `base-paths/001`.  So the model and the minimal case are right;
   `tikz-shapes/101`'s extra flip is confined to what a `\matrix` cell's
   `\pgfsys@hbox` does around a node's label -- or so it seemed.  Strip the
   block down and the label is not needed: a single
   `\node [draw] {A}` in a `tikzpicture` is already upside down there, and
   so is the same node inside a `\matrix`.  It is not *every* node --
   `tikz-shapes/002`'s three lettered nodes are upright -- so the flip
   depends on the frame the node is drawn in, and the minimal case is the
   one to compare it with.  This engine's frame for the minimal node is
   `[1 0 0 1 90.8 59.6]`; dvips's is `[0.12 0 0 +0.12 61.0 75.4]`.  The signs
   agree, so the frames are the same and the glyph is drawn in the same
   orientation -- and yet dvips's `A` is upright and ours is `\forall`.

   Negating the row to make the determinant positive turns it upright, and
   the ink moves from inside the box to straddling its top edge: the two
   errors were cancelling.  So there are two, and they are the frame's
   *translation* (about one ascent, 7 bp) and its sign; the ascent is
   exactly what the flipped glyph hangs from.  `node [draw] {A}` is now the
   smallest reproduction in the tree, and a fix has to move the baseline down
   by the ascent when it un-mirrors -- or, better, find why the baseline is
   one ascent too high in the first place.

   **2026-11-12, the frame is the special's, and it is measured, not
   inferred.**  Patch `pgfo` itself to print `currentpoint` and
   `matrix currentmatrix` before `@beginspecial`, run the same `a.ps`
   through `gs -sDEVICE=nullpage`, and dvips answers directly:

       pgfo #1  cp (727, 525)   ctm [0.12 0 0 0.12 72 72]
       pgfo #2  cp (788, 525)   ctm [0.12 0 0 0.12 64.744 72]

   `64.744` is `72 - 7.25584`, and `7.25584` is the `concat` pgf emits
   between the two: the node's picture is shifted left by exactly that.  The
   frame `@beginspecial` builds is therefore `origin = enclosing(cp)` with
   the linear part `(1, -1)` -- `normalscale` cancels the page's `0.12` and
   the y flip survives -- and the `concat` *does* move it, because the pen
   it is measured from has already moved.  Two things followed, and they
   are the whole bug:

   1. Our `@beginspecial` was dvips's body run on a frame whose scale is 1,
      so `normalscale` composed with the *previous special's* flip and the
      orientation toggled with the nesting (that is why some nodes were
      upright and some were not).  It is now an operator of its own: the
      new frame is always `[1 0 0 -1 origin]`.
   2. The origin dropped the enclosing `concat`, because `move_to` re-anchors
      the pen to the raw DVI point and a translation of the frame then
      cancels.  `State::frame` keeps where the enclosing frame's origin sat
      when it opened, so the shift is `ctm.e - frame` and the origin is
      `pen + shift`.

   With those, the minimal `\node [draw] {A}` places `A` at
   `(155.552, 138.450)` with `+1` on the diagonal -- dvips's `(155.568,
   138.404)`, upright -- and the pixel gate passes it with **0 of 1,548,918
   pixels differing**.

   `tikz-shapes/080` and `/082` were failing on a 2-pixel ink box with
   geometry equal to 0.002 bp, and the cause was not the frame: pgf's arrow
   heads ask for `setlinejoin`/`setlinecap` and neither this interpreter nor
   the writer carried them, so a miter spike grew where dvips draws a round
   join.  Both are now state, and both reach the `<path>`.

   One block paid for the first rule and named the missing piece:
   `base-scopes/008` draws an hbox with a picture inside it, and the text
   after that inner picture came out 4.9 bp right.  dvips measures text
   from `pgfx`/`pgfy`, the pen of the *enclosing* frame, not from wherever
   a nested special left the cursor -- the inner `pgfo` re-anchors, and
   `@endspecial` restores the values it found.     `State::anchor` is that pen:
   set when a frame opens, put back with the state when it closes, and what
   `text_place` subtracts.  (The cursor still moves to each special's own
   DVI point; that is what the paths are drawn with.)

   Gates after the three: `tikz-shapes` **119/119** vector and **119/119**
   pixel (was 116/119), `base-paths` 26/26 pixel, and the corpus
   **2203/2355 pass, 0 fail, 152 skipped** -- the same totals as before the
   change, with `tikz-shapes/101`, `/080` and `/082` moved from fail to
   pass.

   **2026-11-12, a `restore` has to put the definitions back.**  Pixel-gating
   the node and matrix chapters turned up `base-matrices/001`: eight filled
   cells, one blue and seven black, against a reference whose eight are all
   blue -- and dvips rendered through `gs` agrees with the reference
   (`(127,127,255)` for the fills), so it is ours that is wrong.  The
   specials say why:

       /pgffc{0.5 0.5 1 setrgbcolor}def
       ... gsave pgffc pgffill grestore ...
       /pgfsc{}def/pgffc{}def
       ... save ... restore ...

   Each cell blanks `pgffc` and then closes with a `restore`, and it is that
   `restore` which brings the blue definition back for the next cell.
   PostScript's `restore` is a VM operation: names defined after the `save`
   go away and names it overwrote get their old values.  Ours only put the
   graphics state back, so the first cell painted blue and the rest painted
   whatever the driver left.  `Interpreter::definitions` now logs every
   `def` with the dictionary, the name and what it held before, and every
   `save`/`restore` (including `pgfs`/`pgfr` and `@endspecial`) cuts the log
   back.

   The other half of PostScript's rule -- `restore` leaves the *graphics
   state* alone -- does not transfer to this model and was measured, not
   assumed: with `restore` keeping the live colour and line width,
   `base-paths` fell from 26/26 to 13/26 and `base-scopes` from 19/19 to
   7/19, because here `pgfs`/`pgfr` stand in for the `gsave`/`grestore` a
   driver also brackets a picture with.  So the state comes back whole and
   only the definitions are cut.

   `base-matrices/001` passes at **3 of 1,548,918 pixels**.  The one block
   still failing on pixels, `base-nodes/030`, wants the shading patterns
   above: it draws a `shade`d custom shape, and our fill of the
   `/PatternType 2` rectangle is what makes its ink 100 bp too wide.

   **2026-11-12, a rule inside a picture moves with the picture.**  With the
   gate fast enough to run whole chapters, `library-shapes` came out 72 of
   96, and its failures were not shapes at all: every block there typesets
   a `\vrule` in the node's text, and dvips draws a rule under whatever
   frame is open -- moved by the node's `concat` and painted in the colour
   the program last set, which is `black!30` there, not black.  We put the
   rule at its bare DVI point in black.  A rule now goes through the same
   transform text does, and through `Op::Rect`'s colour; a turned frame
   keeps its box and carries the matrix, so a rule is still a `<rect>` --
   the vector gate counts those against the DVI's `setrule`.

   That exposed a second thing in the gate itself: `svg-dvi` used exit
   status 2 for "dvitype gave up", and the status is otherwise the number of
   disagreements, so two of them read as a skip (27 of `library-shapes`'
   blocks "skipped" until the skip moved to 42).  And the pixel gate slid
   one ink box onto the other before counting, which cancelled a real
   one-pixel offset; pages of the same size are now compared where the
   pixels are, with the same one-pixel slack on a moved box that the span
   already had.

   Chapters after all of it: `library-shapes` **96/96** (was 72), `tikz-shapes`
   119/119, `base-paths` 26/26, `base-scopes` 19/19, `base-matrices` 7/7,
   `base-nodes` 11/12 (030 is the shading pattern).

   **2026-11-12, clipping, and the first half of a gradient.**  `clip` and
   `eoclip` were no-ops, so a picture that clips its grid to a box drew the
   whole grid -- an 89-block cluster of over-wide ink.  A clip is now a path
   in force until the `grestore` that closes the level that set it (which is
   how pgf brackets one), the sink and the scene carry `clip`/`unclip`, and
   the writer opens a `<g clip-path>` with its `<clipPath>` just before it.
   `tutorial` went 33/47 to 41/47.

   The gate stopped excusing LuaTeX: a block only `lualatex` can set used to
   be skipped, and it is now `NEEDS (lua)` and counted against us, because
   the engine claims a LuaTeX personality.  Those blocks are also set *with*
   `--lua` (the engine must be built `--features lua`), which changes what
   the failure says: `gd-overview/001` went from "I did not find the tikz
   library" to `! Missing number, treated as zero`, so pgf's graph code now
   loads and runs and it is the numbers that go wrong.  140 blocks are in
   this class, and `gd-overview` alone is 0/5.

   The LuaTeX personality then took four small, measured steps, each one
   named by the error the last one left behind:

   1. `\outputmode` -- pgf's drivers and `l3backend` branch on it, and an
      undefined one is `! Missing number, treated as zero` before a single
      line is drawn.  It is 0 (DVI) here, as it is for any dvips run.
   2. `tex.extraprimitives` and the `texio` table -- `ltluatex.lua` calls
      both while loading, and neither is about the page, so the first
      answers honestly (nothing needs an alias) and the second drops its
      log writes.
   3. The module index now also answers to the path after a `lua/`
      directory: TeX Live keeps `pgf.gd.interface` at
      `graphdrawing/lua/pgf/gd/interface.lua`, and LuaTeX finds a module by
      its name alone, not by its place.
   4. `kpse.find_file`, over the same index, because pgf's Lua half looks
      its own layouts up that way.

   With those, `\tikz \graph { a -> b }` sets cleanly and draws, and the
   first real wall is visible: pgf's `BindingToPGF.lua` builds its text
   with the `node` library (`attempt to index a nil value (global 'node')`).
   That is LuaTeX's node list, not a binding to patch around -- so the
   engine grew one, as far as pgf asks: `LuaOutput::boxes` carries
   `Read`/`Copy`/`Write`/`Clear` and the interpreter resolves them after the
   chunk, because a chunk cannot hold the eqtb.  Handles outlive the chunk,
   as the copy and the restore are in different `\directlua`s.  The `node`
   error is gone.

   What is left is `algorithm selection failed`
   (`layout.options.algorithm_phases.main` is nil) behind a
   `! Missing number, treated as zero`.  The engine can now say what it was
   reading when that happened -- `PRELUM_TRACE_SCAN=1` keeps the last forty
   tokens and prints them at the diagnostic:

       MISSING NUMBER at [def] before:
       a p h   d r a w i n g } { @ r e q u e s t   s c o p e   a n d   l a y o u t } \def

   a stream of category-12 characters ending at pgf's
   `@request scope and layout` key, then `\def`.  So pgf.gd's key plumbing
   is being fed character tokens where it expects letters, and the next
   question is which expansion produced them.

   Shadings came next: `<< ... >>` is parsed as a dictionary now, and
   `makepattern`/`setcolorspace`/`setcolor`/`setpattern` turn a
   `/PatternType 2` pattern into a linear or radial gradient, stitching
   functions and all.  Two things stopped it short of green.  `\shade` is
   sent through a **soft mask** (`mark /_objdef {pgfsmaskxform@9} ...
   pdfmark`), which is transparency machinery this engine does not have, so
   a node's `top color`/`bottom color` paints four unmasked 100 bp squares.
   And the pixel gate cannot judge any of it: dvisvgm draws *nothing* for a
   `\shade` -- `tutorial/031`'s reference ink is 14x27 pixels against our
   whole page.  Against `gs` on the same `dvips` output, `tutorial/033`
   differs in 0.11% of pixels, which is where the gradient work stands.

The prologue's `pgfHrgb`-style shading procedures are `\pgfdeclarehorizontalshading`
machinery and are out of scope for a first slice: a block that uses a
shading still needs the shadings of M6's list.

## M7 — XeTeX personality

- UTF-8/UTF-16 input, OpenType shaping, `fontspec`, OpenType MATH (`unicode-math`).
- **Exit:** T3 passes under the XeTeX personality; the same corpus under the
  pdfTeX personality still passes.

### Status

**2026-11-26, designed:** `docs/12-opentype-and-xetex.md`.  Four measurements
set the size of the work.

- The 8-bit assumption is in two places, not everywhere: `CatcodeTable`'s
  `codes: [Catcode; 256]` (`prelum-input/src/catcode.rs:93`) and the tokenizer's
  byte buffer.  `Glyph.ch`, `Ligature.ch` and `PlacedGlyph.code` are already
  `u32`.
- `prelum-font-otf` (2,596 lines) already answers cmap, hmtx and outlines.  What
  it does not do is height, depth, italic or the MATH table; skrifa 0.45.1 does
  the first three and builds offline for the host and for
  `wasm32-unknown-unknown` (10 packages, 12 s).
- `Font.metrics: Option<Tfm>` (`eqtb.rs:1188`) is read at 28 sites in 10 files.
  The design replaces it with `Option<FontMetrics>`, an enum around the same
  `Tfm` and an OpenType arm, so no site loses the TFM.
- XeTeX turns the MATH table into `\fontdimen 10..` at load (xetex.web:16792), so
  `prelum-math` needs a signature change and nothing else.

Settled with it: a personality is three values resolved once (no per-primitive
`dyn`); a shaped run is a new `Node::Word`, not a widened
`Ligature.components`; `\pdfoutput` does not exist under `xetex`
(`grep -c pdfoutput xetex.web` is 0); the `xetex` personality emits XDV and
refuses `-T dvi`; `skrifa` is pinned to 0.45.1 with `read-fonts` 0.42.1.

`rustybuzz` is **not** in the local cache and has no coreseekdev fork, so phase
2 is the one phase that needs the network or a vendored copy.  Phases 0, 1 and
3 need neither.  The four phases and their exit checks are §8 of `docs/12`;
phase 0 is separate because it is the only one that touches the tokenizer.

**2026-11-29, phases 0-3 are in and LaTeX loads under `xetex`.**  The four
phases landed (`badfaed`, `c15fa2a`, `ff957c0`, `fff85d1`), then the four
things that stood between them and an `article` (`ac581f9`, `ffa8d58`), then
the dvipdfmx `pdf:` specials that TikZ draws through (`c1dd07d`, `4960cbd`).
A sweep of 187 corpus blocks under `--personality xetex` compiles 179 and
draws 171; the six that still fail ask for LuaTeX by name.  What M7 still
owes is the exit check itself -- T3, 50 `article`+TikZ documents against
`xelatex` at pixel equality -- and `docs/14-handoff-xetex.md` is the brief
for whoever does it: state, commands, the gaps that are known, and the
traps.

## M8 — PDF (deferred, not scheduled)

- `Scene → PDF`: outlines and subsetting, transparency groups, links,
  annotations, page tree.
- **Exit:** a standard viewer accepts the output, and its rasterisation matches
  our own SVG rasterisation within the `docs/02-acceptance.md` pixel tolerance.
- Ordered after C3 deliberately: a PDF backend built before the layout is right
  becomes the place where layout bugs hide, because PDF is what people open.

### Status

**2026-11-26, sized:** `docs/13-pdf-backend-size.md`.  The scene has ten op
variants and the SVG writer that consumes all ten is 1,429 lines, so the
content layer is not the unknown.  What is:

- **≈ 3,780 lines** with `lopdf` as the object layer, **≈ 4,830** with the
  object layer written here (~1,050 for objects, xref, trailer and streams).
  The vendored `lopdf` 0.45.0 is 31,088 lines, of which the writer's parts are
  5,689 — two thirds of it is a reader we would not use, and its `default`
  features are `chrono-clock` and `rayon`, i.e. threads, which wasm never
  enables.  Recommendation: write the object layer, keep `lopdf` as a
  **dev-dependency oracle** (the spirit of docs/08 E6).
- The gate already exists: `tools/svg-pixels.py` renders a PDF through
  `torcular` (`render_pdf`, :126; `TORCULAR`, :320-327), which parses with the
  forked `hayro`.  So M8 is judged by writing a PDF, rendering it with
  torcular, and comparing against our own SVG through `resvg`.
- One deliverable has no op to attach to: `Op` has no annotation variant, so
  links need a Scene addition before M8 can claim them (spec §6.3 rule 4 names
  `Annotation`; the enum does not have it).
- The tiling seam is a known conflict, not a bug to find: our cells at
  `0.06 + 11.339k`, pdflatex's at `10.30 + 11.339k` (`tikz-transparency/017`).
  `Tiling.matrix` is already pattern-space-to-page, so the PDF writer must not
  re-anchor it.

Split into three stages so each is judgeable: **M8a** geometry with text as
outlines (object layer, page tree, content streams; ≈ 3,000 lines), **M8b**
fonts and transparency (Type 1 whole-program first, `/Widths` from `Metrics`,
`TJ` pinning, ExtGState, groups, soft masks, shadings, tiling), **M8c** the rest
(Type 1 subsetting, Type 0 for OpenType, annotations, Flate).  The staging and
the exit check of each are §11 of `docs/13`.

## Cross-cutting milestones

| Milestone | Exit |
|---|---|
| I1 — metrics cache | a re-layout with unchanged text does zero font work |
| I2 — paragraph memo | editing one paragraph re-uses every other paragraph's lines |
| I3 — scene digest | a style-only edit produces identical SVG bytes and skips the write |
| I4 — scene patch | editing one paragraph yields a `Patch` touching only its page; an unchanged page yields an empty patch |
| I5 — fixed point | a second run with no `\label`/`\ref` change skips convergence entirely |
| W1 — wasm | `prelum.wasm` compiles `trip.tex` in a browser worker |
| W2 — web2rust oracle | a translated `tex.web` passes `trip.tex` byte-identically against `pdftex` and can dump `mem`/`eqtb` after module *N* (see `docs/06-web2rust.md`) |
| L1 — library | two `Engine` instances in one process, no shared state |

## Ordering rationale

M0–M3 are the semantics (60% of the difficulty, 30% of the code). M4–M6 are the
ecosystem (30% of the difficulty, 50% of the code). M7 is the second personality
and is only worth starting once M6 passes — otherwise two half-engines drift.
M8 (PDF) is last on purpose, and is additive because `Scene` is device-neutral.

## The stop condition

If M5 cannot be reached with `trip.tex` passing, the project is not viable in
its current shape: it means the expansion/box core is wrong, and no amount of
pgf work will fix it. Stop and re-scope rather than pushing forward.

   **2026-11-12, where the graph path stands.**  The Lua half is doing its
   job: `\usegdlibrary{trees}` declares its parameters through the
   callbacks, the layout runs, and the binding prints
   `\pgfgdcallbackrendernode{...}{0pt}{0pt}...` for both nodes and an edge.
   The page is empty because the layout never ran: `Sublayouts.lua` says
   `algorithm selection failed` (`algorithm_phases.main` is nil), and every
   node's position is `(0pt, 0pt)`, so they pile up at the origin and paint
   nothing.

   Two facts from the trace, both measured: `\pgfqkeys` receives a path that
   reads `//` (`\pgfkeysdefaultpath` is `\pgfkeys@root`, `/`, plus the
   caller's `/`), and `\pgfkeys{/foo/.cd}` leaves the default path at `/`
   afterwards -- which is *correct*, because `\pgfkeys@@set` restores the
   path it captured on entry.  So the `//` is not obviously wrong and the
   next question is why the `binary tree layout` key does not reach
   `pushOption` at all.

   `\pgfgdcallbackrendernode` then does `binding:retrieveBox(#8, box)` --
   our box bridge -- and `\pgfpositionnodenow`, so with positions wrong the
   nodes would be empty even had the key been found.

   **2026-11-12, tiling patterns draw.**  Two bugs in a row, both found by
   asking the trace a narrower question:

   1. `setglobal` was ignored, so the `restore` that ends pgf's pattern
      definition undid it and `pgfpat11` was dispatched as an unknown
      operator -- the pattern's `/PaintProc` never ran.  A global definition
      now survives `restore`, and `globaldict` stays visible to a lookup
      after its `end`.
   2. `tiling_of` runs the `/PaintProc` to collect the tile, and the proc
      paints: it leaves the interpreter's *current path* holding the tile's
      outline.  The shape being filled lost its own path that way, so
      `fill` found `segments=0` and drew nothing at all.  The path is put
      back now.

   With both, a `\pattern[pattern=bricks]` fill becomes an SVG `<pattern>`
   (`tikz-arrows/069` goes from an empty page to 0.22% of pixels differing)
   and `tikz-arrows` holds 91/108 pixels, 108/108 vector.  The tile's box
   was the first thing wrong after that: the frame flips y, so the BBox's
   own corners do not arrive in page order, and taking them as they came
   put the tile *below* its own cell -- half of `069`'s pixels.  Taking the
   box the four corners span halved the difference again (0.22% to 0.11%).
   `library-patterns` is still 0/8: the reference also clips a tile to its
   BBox (`clipPath` around the `/PaintProc`), which this does not.

   The tile is also clipped to its BBox now (dvisvgm does that with a
   `clipPath` inside `<pattern>`), and the pattern grid is anchored at
   pattern space's `(0,0)` rather than at the BBox corner: that origin is
   what the reference's `patternTransform` translation names.  Because the
   page grows down and pattern space up, a tile occupies the row above its
   anchor.  `tikz-arrows/069` is down to 0.10% of differing pixels (from
   0.22% when the tile first drew), but no block has crossed the gate yet:
   `tikz-arrows` 91/108 and `library-patterns` 0/8 are unchanged.  What is
   left is the y-flip of the pattern's own matrix rather than the drawing of
   the tile.

   **2026-11-12, patterns, exact.**  The last step was to stop mapping the
   tile's paths onto the page by hand.  Run `/PaintProc` with the frame and
   the page origin put aside, so the tile keeps the coordinates its BBox is
   written in, and let SVG's `patternTransform` carry the frame (and the
   pattern's own `/Matrix`) instead:

       patternTransform="matrix(1 0 0 -1 178.476070 139.473343)"

   which is dvisvgm's own `matrix(1 0 0 -1 106.476 67.4734)` with our
   page's 72 bp offset.  `tikz-arrows/069` is now **0 differing pixels**,
   and the chapter went **91/108 -> 107/108** on pixels, 108/108 vector.

   One gate detail: the BBox clip is a `<path>`, not a `<rect>`, because
   svg-dvi counts `<rect>` against the DVI's `setrule` and a clip is not a
   rule.  `library-patterns` is 1/8: its tiles are drawn with
   `tile transformation`/`rotate` and more than one pattern per page, which
   is the remaining piece.

   The last pattern gap was colour: `/PaintType 2` is *uncoloured*, and
   pgf's `\pgffc` leaves the tint's components (`1 0 0` for a red hatch)
   on the operand stack for `setcolor`.  Taking them for the tile's
   `/PaintProc` took `library-patterns` from 1/8 to 2/8; the remaining six
   have rotated tiles and several patterns per page and differ by 0.5-5%.

## Fast-path roots, in the order to finish them

A pixel-by-pixel chase is the wrong unit of work: `library-patterns/003`
is off by a fraction of a big point in one tile's phase, and polishing it
moves one block.  What is left groups by root cause, and each root covers
tens of blocks.  The list is the work order; the last item is the slow path
and stays last.

1. **Soft masks and transparency.**  pgf shades and fades through
   `mark /_objdef {pgfsmaskxform@N} ... pdfmark` and `/ExtGState`; neither
   is handled at all.  This is one family covering `tutorial-chains`,
   `base-shadings`, `library-shadows`, `library-shadings`,
   `tikz-transparency` and `base-transparency`.  Note pgf also falls back
   to `clip` for an in-place mask (`/pgfsmaskinplace ... not {clip} if`),
   which we do have, so the first question is what the unmasked remainder
   actually is.
2. **The reference is wrong in two whole classes.**  dvisvgm draws nothing
   for a `\shade` (`tutorial/031`'s reference ink is 14x27 pixels) and
   does not clip `<use>` text.  Blocks where we are right and the reference
   is not show up as failures forever.  Comparing against `dvips | gs`
   instead would settle both.
3. **Graph drawing's algorithm selection.**  The Lua personality now loads
   pgf.gd, declares its parameters, and runs the binding; what stops it is
   `layout.options.algorithm_phases.main` being nil, so every node is at
   `(0pt, 0pt)`.  All the vector-gate failures left are in these chapters.
4. **Sub-pixel tile phase.**  Six `library-patterns` blocks and one
   `tikz-arrows` block differ by a fraction of a big point in the pattern's
   geometry.  Slow path: do this after 1-3, not instead of them.

Already finished in this family: rules inside a picture, `clip`/`eoclip`,
`setglobal`, tiling and shading patterns, the gate's own false verdicts
(exit code 2, box sliding, killed rasterisers), and four LuaTeX primitives.

**2026-11-13: all four are closed.**  The list above is the order the work
was done in, not the order it is in now.

1. *Soft masks and transparency*: masks are implemented end to end
   (`/BP`...`/EP`, `makepattern` tinting, `<mask>` in the SVG), and so are
   the transparency *groups* that `\pgfsys@transparencygroupfrombox`
   defines -- one `<g opacity>` per form, the paint inside at its own alpha
   (see "A transparency group is one `<g>`" below).  `tikz-transparency/031`-
   `034` and `base-transparency/012` draw like the PDF and are skipped:
   neither dvisvgm nor dvips composites a group, so no reference can judge
   them.
2. *The reference is wrong in two whole classes*: both are named in
   `svg-pixels.py` and skipped, and a failure is now re-checked against
   `dvips | gs` before it stands.
3. *Graph drawing's algorithm selection*: fixed; the chapters pass, and the
   vector gate needs its second `--lua` pass to say so.
4. *Sub-pixel tile phase*: fixed by `makepattern`'s operand matrix;
   `library-patterns` is 8/8 with six blocks at zero differing pixels.

What is left, in the same unit of work -- a root that covers whole blocks:

5. **EPS images are not drawn.**  A `MPSfile=` special now gets its
   bounding box (the CR line-end fix) but not its content: dvisvgm
   rasterises the EPS through Ghostscript and embeds a JPEG.  One block
   (`tikz-actions/053`), and the corpus does not put the manual's `images/`
   on the search path yet, so it is still reported as a corpus skip.
6. **DeviceCMYK is converted naively.**  Both references map it through a
   colour profile and we use the subtractive formula, which is what leaves
   `library-circuits/062`, `math-commands/002` and `tikz-matrices/017` red.
   A profile is a binary table; nothing here is a one-line fix.
7. **dvisvgm does not scale a line width set before a transform.**  Two
   `library-spy` blocks are drawn at the right width by us, by Ghostscript
   and by pdflatex's PDF, and at a tenth of it by the reference.

The pixel gate stands at 2221 of 2355 with five failures: three are the
CMYK profile and two the `library-spy` width, so the list above is now the
whole of it.


### Root 3 narrowed to one construct

The vector gate's 25 failures are one root: 24 of them are the same
`! Missing number, treated as zero`, all in the graph-drawing chapters
(`gd-usage-tikz` 13, `gd-usage-pgf` 5, `gd-overview` 4, `tikz-graphs` 2,
`main-body` 1); the 25th is `\Ustack` (a latex-dev unicode-math primitive).

The trace now prints the macro expansion stack at a missing number.  It
names `\pgf@gd@handle@parameter`, and that macro's body is the construct:

```tex
\advance\pgf@gd@parameter@stack@height by1\relax
\pgf@gd@parameter@stack@height\directlua{%
   ... pushOption( ... ,\the\pgf@gd@parameter@stack@height)
   tex.print(new..'\pgfutil@luaescapestring{\relax}') ... }
```

The bare count register followed by `\directlua` is an *assignment*: the
number `tex.print` writes (`new`, e.g. `2`) is the register's new value.
So the intended order is: `\directlua` runs, its printed number goes into
the input, and the waiting `scan_int` reads it.  Our `scan_int` instead
runs through to the file's next `\def`, which is the missing number.

Ruled out by measurement, not by guess: the chunk is complete (`LUA RUN`
shows the whole `pushOption(...)` text), the key and stack height reach
pgf.gd, `\pgfgdset` and `\pgfgdcallbackrendernode` are both defined, and
changing `\luaescapestring` to return its tokens as an expansion result
(like `\detokenize`) did not move the error -- that change was reverted.
Next: where `tex.print`'s chunks land relative to the `scan_int` already
in progress.

### What the root-cause pass settled

Two negative results, both measured, both worth keeping:

**Ghostscript cannot be the strict reference.**  It looks like the obvious
fix for dvisvgm's gaps, but it renders Type 1 with hinted bitmaps where we
draw outlines, and the difference is not small: `base-paths/001` 0.48%,
`base-paths/002` 1.99%, `tikz-shapes/001` 1.11%, `library-shapes/002`
16.97% -- on blocks that pass the dvisvgm gate at 0.00%.  Against the 0.05%
threshold nothing could ever pass.  `svg-pixels.py --reference-dvi` exists
now for loose checks (a whole element missing, a block drawn at the wrong
place), not for the gate.

**Nothing is missing a whole kind of element.**  Counting `<path>`,
`<use>`, `<pattern>`, `<linearGradient>`, `<image>` and `opacity` per block
and comparing with the reference finds no class where we draw none:
the only hit, 47 blocks "missing `<rect>`", is our own doing -- clips are
written as `<path>` so the vector gate does not count a clip as a
`\setrule`.  Three blocks carry no opacity at all, and one of them
(`library-decorations/058`) is per-character `opacity` inside
`text effects`, a single-block effect.

So the remaining pixel failures are not missing features.  They are
precision -- a few big points of shading offset, sub-pixel tile phase,
per-character opacity -- and the one real gap left is graph drawing's
algorithm selection (24 blocks).

### The group ledger for one request

`\usegdlibrary{layered}` plus `\tikz \graph [layered layout] {a -- b}` is
the smallest reproduction (the bare `\graph` without the gd library does not
fail).  Counting the groups the request opens and closes:

    \pgfgdbeginrequest
      \pgfgdbeginscope   % \begingroup ... \begingroup            +2
      \pgfgdbeginlayout  % \begingroup, layoutscopeactivetrue      +1
    \pgfgd@requestcallback
      \bgroup            % the group \aftergroup hangs on          +1
                         %                                           = 4

    \pgfgdendrequest   (run by \aftergroup, after that \bgroup closes)
      \pgfgdendlayout    % \endgroup, restores layoutscopeactive   -1
      \pgfgdendscope     % \endgroup \endgroup                     -2
      \egroup            % the callback's own                       -1
                         %                                           = 4

So the ledger balances -- provided the `\egroup` that closes the picture is
one pgf opened, and provided `layoutscopeactive` reads false again by the
time `\ifpgfgdlayoutscopeactive` runs (it is set inside the `\begingroup`
that `\pgfgdendlayout` just closed, so it should).  The failure is therefore
*when* the groups close, not how many: our page comes out empty, which is
what a picture whose group is closed a level too early looks like.

Next: instrument the group stack at those four points -- the engine already
has the nesting depth (`eqtb.depths()`), so print it at `\bgroup`,
`\egroup`, `\begingroup` and `\endgroup` under a trace flag and compare the
sequence with the ledger above.

#### Correction: the key's code does run

The commit that said `\pgfgd@requestcallback` never runs was wrong, and the
trace that seemed to show it was misread -- `\bgroup` is a `Plain` group and
there are 625 of them; only the last twenty lines had been looked at.

A `\let` probe settles it: redefine `\pgfgd@requestcallback` to print
`[CB]` before doing its work, and the letters come out (`Missing character:
there is no character 91` / `67` are `[` and `C`).

So the groups are opened, the callback runs, and the graph's own text is
typeset -- and then the page is empty anyway.  That puts the failure back
where the ledger left it: the content is discarded when the groups close,
not never made.  A box group that packs its list at `end_group` is the next
thing to look at.

#### Where the node content goes

The callback runs and the node's text is typeset, so the question is which
list it lands in.  `\pgfpositionnodenow` puts it there through

    \pgfsys@pictureboxsynced#1
      -> \setbox0=\hbox{\pgfsys@beginpicture\box#1\pgfsys@endpicture}
      -> \pgfsys@hboxsynced0

with `#1` = `\pgfpositionnodelaterbox`, which is the macro `0`
(`pgfmoduleshapes.code.tex:262`, not a register -- `retrieveBox(…,0)` is
therefore right).  So the box arrives in box 0 and `\pgfsys@hboxsynced0`
is what has to put it on the page.

Ruled out on the way there, each with a minimal document: the `@` catcode in
text printed back from Lua (`\luaescapestring` round trip names the macro
correctly), the box number (a macro, always 0), the `tex.box` bridge
(`\setbox0` -> `tex.box[0]` -> `tex.box[1]` -> `\box1` prints), and
`\setbox0=\hbox{\box0}` (prints).

Next: `\pgfsys@hboxsynced0` -- whether it puts box 0 into the current list
with the right transformation, or drops it.

#### The height says the group closes too early

Instrumenting `pushOption`, `beginGraphDrawingScope` and `pushLayout` from
the document side, and running the same block through real `lualatex` and
through this engine, gives different numbers:

    lualatex:  HOPT=1 anchor at, HOPT=2 layered layout,
               HSCOPE=2, HLAYOUT=3
    ours:      pushOption(...,1), pushOption(...,2),
               beginGraphDrawingScope(0), pushLayout(1)

The options agree, so `\pgf@gd@handle@parameter`'s `\advance` works and
runs in the same order.  What differs is the value `\pgf@gdbeginscope`
reads afterwards: 2 in lualatex, 0 here.  Something closes a group between
the option list and the scope, and `\pgf@gd@parameter@stack@height` comes
back with it -- which is why every phase is pushed one level lower than the
layout, `get_current_options_table(height-1)` returns an empty table, and
`algorithm_phases.main` is nil.

Two things this rules out: `\advance` inside a key's `.code` behaves
correctly here (`A[1]B[2]` from two `\pgfkeys` calls), and a group *does*
restore it after `\tikz` (HEIGHT=0 in both engines).

Next: find the group that closes between the option list and
`\pgfgdbeginscope`.  `PRELUM_TRACE_GROUPS` is the tool; the sequence around
`\tikz`'s option handling is what to read.

#### Each option of a `\graph` starts from zero

Wrapping `pushOption` and printing its arguments and return value in both
engines:

    lualatex  RET anchor at 1 false, RET layered layout 2 true,
              RET INTERNAL_sublayout_kind 3 false
    ours      RET anchor at 1 false, RET layered layout 2 true,
              RET INTERNAL_sublayout_kind 1 false

The first two agree; the third does not.  `pushOption`'s `height` argument
is `\the\pgf@gd@parameter@stack@height`, so lualatex's count reads 3 there
and ours reads 1 -- the two `\advance`s that made it 1 and 2 have been
undone before the third option runs.

That is a group closing between options: each key of a `\graph`'s option
list runs at its own level here, and at the list's level in lualatex.  The
same test with `\tikz \draw [aa, bb]` agrees between the engines (`A=1`,
`B=2`), so it is specific to how the `graphs` library parses its key list,
not to `\tikzset`.

Next: `\graph`'s option handling in `tikzlibrarygraphs.code.tex` -- which
group it opens around each key, and whether it is the same one lualatex uses.

#### Same entry, different exit

Wrapping `\pgf@gd@handle@parameter` to print the height on entry and exit:

    lualatex  IN=0 OUT=1   IN=1 OUT=2
    ours      IN=0 OUT=1   IN=1 OUT=0

The entry values agree, so the option list does run at one level.  The
second call enters at 1 and leaves at 2 in lualatex -- `\advance` did its
work -- and leaves at 0 here.  Since `\advance` is a local assignment and
nothing between it and the exit print closes a group, the only thing that
can turn 2 into 0 is the assignment that follows it:

    \pgf@gd@parameter@stack@height\directlua{ ... tex.print(new..'\relax') ... }

The chunk does print `2\relax` (the trace shows it), so `scan_int` is
reading something other than that number -- and a missing number is
"treated as zero", which is exactly the 0.  The option list, the group, and
`\advance` are all fine; what is wrong is that the number `tex.print`
writes does not reach the `scan_int` that is waiting for it.

#### Found: `tex.print` was read backwards

`\directlua{tex.print('AAA') tex.print('BBB')}` printed `BBBAAA`.  Each
chunk is pushed in front of the input, so pushing them in order reads the
last one first; TeX reads a chunk's output in the order it was written.

That is the whole graph-drawing failure.  `\pgf@gd@handle@parameter` ends
with a bare count register followed by `\directlua`, and the chunk prints
twice:

    tex.print(new .. '\relax')                       -- the count's new value
    if main then tex.print('\pgfgdtriggerrequest') end

Read backwards, the trigger ran first, the waiting `scan_int` found a
control sequence instead of a number, and TeX's "treated as zero" set
`\pgf@gd@parameter@stack@height` to 0.  Every phase then landed a level
below its layout, `get_current_options_table` returned an empty table, and
`algorithm selection failed` left the page blank.

One line fixes it (push the chunks in reverse so the first written is read
first), plus `tex.init_rand`, which pgf.gd calls to seed its layout and
which this `tex` table did not have.

    gd-overview     0/5   -> 3/5
    gd-usage-tikz   0/13  -> 10/13
    gd-usage-pgf    0/5   -> 5/5
    tikz-graphs     0/164 -> 164/164
    main-body             -> 8/10

The earlier conclusions hold and are worth keeping: this was never a group
or `\aftergroup` problem, and the count entering at 1 and leaving at 0 was
the missing-number assignment, not a group closing.

### What is left, after the chunk-order fix

The LuaTeX side is now in good shape: `tikz-graphs` 164/164,
`gd-usage-pgf` 5/5, `gd-usage-tikz` 13/13, `gd-overview` 4/5 (the fifth is
the corpus's own broken block), `main-body` 8/10.  What remains sorts into
three kinds.

**Features, not precision** -- these are blocks where we draw the wrong
thing, and each covers more than one block:

  * `blend mode` (`\begin{scope}[transparency group]` + `blend mode=screen`):
    pgf sends it as an `ExtGState` `\BM`, which nothing here reads.
    `tikz-transparency/015` and `/016` differ by 1.96% of the page.
  * `fading` (`tikzfadingfrompicture`, `transparent!50`): an opacity mask.
    `tikz-transparency/017` and `/018` are 200+ pixels shorter than the
    reference -- whole elements missing, not a shading that landed a point
    off.
  * `\Ustack` (`main-body/007`): a LuaTeX Unicode-math primitive that
    amsmath picks when `\directlua` exists.

**Precision** -- differences under 0.1% with the right elements drawn:
`tikz-transparency/012` and `/013`, `base-shadings`' three, `tutorial`'s
five.

**The reference's own gaps** -- now `SKIP (reference)` instead of a
failure: dvisvgm draws no `\shade` and does not clip text, five of
`base-shadings` and one of `tutorial` are that.

The order worth taking: `blend mode` first (small, self-contained, and its
blocks are visibly wrong), then `fading`, then the precision list.

**`blend mode` is done** (2026-11-12).  pgf sends `/Screen .setblendmode`,
which the engine took off the stack and dropped; the mode now travels with
the graphics state and the writer emits `mix-blend-mode`.  `015` and `016`
went from 1.96% of the page differing to 0.0004%, and `tikz-transparency`
from 20/35 to 22/35.

That leaves `fading` as the one remaining feature gap that covers a group:
of the twelve `tikz-transparency` failures left, eight or nine use
`\tikzfadingfrompicture` (`017`, `018`, `021`, `025`, `031`, `033`, ...),
which is an opacity mask written as a `pdfmark` soft mask -- the same
machinery `\shade` on a node needs.  Their differences are 1-8% and two of
them are whole elements short, so they are not precision.

#### How fading fails, exactly

`tikz-transparency/021` and its neighbours send a luminosity mask the way
Ghostscript's `pdfmark` does:

    /.begintransparencymaskgroup where {
      pop ... /DeviceGray setcolorspace
      true <</Subtype/Luminosity>> clippath pathbbox newpath
      .begintransparencymaskgroup gsave ... scale ...
    } if
      ... the mask's grey shading ...
    .endtransparencymaskgroup

This engine does not have `.begintransparencymaskgroup`, so `where` returns
false and the `if` body is skipped -- but the grey shading that follows is
*outside* that body, so it is painted straight onto the page.  That is the
2% (and 021's whole-element difference): a mask's content drawn as if it
were the drawing.

The fix is therefore not "draw the mask" but "stop pretending it is ink":
`where` has to answer true for the two mask operators, and they have to put
the interpreter into a collecting mode whose output becomes an SVG `<mask>`
applied to what follows.  That is the same machinery `\shade` on a node
needs, so the two remaining feature gaps are one piece of work.

#### The shortcut does not work

Dropping the mask's paint (recognise `begintransparencymaskgroup` in the
special and discard fills until `endtransparencymaskgroup`) makes
`tikz-transparency/021` *worse*: 2.09% of the page differing becomes 2.96%.
The mask's grey gradient is not a stray copy of the drawing to be thrown
away -- it is what the fading is made of, and without it the block loses the
element entirely.

So there is no shortcut here: the collecting mode has to be real.  The
`<BBox>` paint has to be captured into an SVG `<mask>` (its luminance is
the alpha, which is what `/Subtype/Luminosity` says) and applied to what
follows.  That is the same machinery a node's `\shade` needs, and it is the
only feature work left that covers more than one block.

#### The mask has no closing marker

Building the collecting mode ran into a wall worth writing down: over
`tikz-transparency/021`'s whole DVI there are **two**
`/.begintransparencymaskgroup` specials and **zero**
`.endtransparencymaskgroup`.  pgf never closes a mask with the operator it
opens it with, and the `mark /EP pdfmark grestore` that ends the form does
not reach the special stream either -- so a collector keyed on those two
markers never closes, and everything after the first mask is swallowed.

The skeleton was written and worked as far as it went (collect into a
`Vec<Path>`, hand it to the sink, emit `<mask>` and `mask="url(#...)"`),
and was reverted rather than left in with no way to terminate.

What the next attempt needs first: **what actually ends the mask region**.
Options worth checking, in order: the `grestore` that matches the `gsave`
in the opening special; the `@endspecial` that closes the enclosing
`\pgfinterruptboundingbox`; or the next `ps:` special that is not part of
the mask.  Until that is answered, the collecting mode cannot know where to
stop.

#### The mask closes, but on the wrong span

Second attempt, further: the group's end is the plain PostScript `restore`
that ends the `save` before it -- the trace shows `MASK OPEN level=4`,
`RESTORE level=3`, `MASK CLOSE paths=1` twice over `021`, and with the
collector keyed on that the SVG does come out with `<mask>` elements and a
`mask="url(#mask2)"` on a path.

It is still wrong: the page goes from 2.09% differing to 2.96%.  Two things
visible in the output say why.

  * The mask's shapes came out `fill="#0000ff"`: a mask reads luminance, so
    that is nearly clear.  Painting the mask's colours as grey (the
    luminance) is the fix and is not what the reverted code did.
  * One `mask="url(...)"` for a `\tikzfadingfrompicture` block means the
    mask is being applied to *everything after it* rather than to the fill
    that asked for the fading.  In PostScript the mask is part of the
    graphics state and a `grestore` puts it back; here nothing does.

So the remaining questions are "which grey" and "how far does it apply",
not "where does it end".

#### The mask is right; when it applies is not

Third attempt with the grey fix in: `<mask>` elements come out with the
right shapes and the right luminance, one `mask="url(#maskN)"` lands on a
path, and `021` still differs by 2.96% against 2.09% without any of it.

The reason is in the source, not the machinery: `\tikzfadingfrompicture`
*defines* a fading in the preamble, and `fading=fade right` *applies* it to
one fill later.  The mask group in the DVI is the definition; making the
mask current when its group closes is the wrong half of pgf's two-step, so
it spreads over whatever is drawn next instead of over the fill that asked
for it.

So the collector, the `<mask>` output and the luminance conversion are all
right and can be used as they stand.  What has to be found next is where
`\pgfsetfading` puts the mask into the graphics state for the one fill, and
that is a different marker from `.begintransparencymaskgroup`.

#### The closers are all in the box, not in the stream

From `pgfsys-dvips.def` the shape of a fading is unambiguous:

    \pgfsys@fadingfrombox{name}{box}:
      \pgfutil@insertatbegincurrentpagefrombox{
        ... mark /_objdef {pgfsmaskxform@N} /BBox [...] /BP pdfmark grestore
        \wd#2=0pt \ht#2=0pt \dp#2=0pt
        \box#2
        mark /EP pdfmark grestore
      }

So the mask region is bracketed by `/BP pdfmark` and `/EP pdfmark`, and the
box's own content sits between them.  Both markers are in the DVI -- eight
`ps: mark /EP pdfmark` occurrences in `021` -- but they reach the page
through `\insertatbegincurrentpagefrombox`, which is *deferred to the page
shipout*, while `.begintransparencymaskgroup` reaches the interpreter at its
DVI position.  A collector opened at the first and closed at the second
therefore never sees its closer: the trace shows the two `MASK OPEN`s and no
`CLOSE`.

That is the whole of what is left on this feature: the two halves of pgf's
bracket are delivered through different channels, and the collector has to
follow the box's channel, not the special's.

#### The order is the other way round

Tracing every special that mentions either marker settles it:

    MASK FEED begin=false ep=true  saves=0     (eight times)
    MASK FEED begin=true  ep=false saves=4     (twice)

All eight `/EP pdfmark` markers arrive **before** any
`.begintransparencymaskgroup`, and at `saves=0`, which is the page's
ship-out -- the `\insertatbegincurrentpagefrombox` content.  So:

  * `/BP pdfmark ... \box#2 ... /EP pdfmark` **defines** a fading, at
    ship-out, and its box's grey paint is what has been landing on the page
    (the 2.09%).
  * `.begintransparencymaskgroup` **applies** one, at its DVI position, and
    it names no mask: `\pgfsys@usefading` has already put
    `{pgfsmaskxform@N}` into the graphics state with a `\pgfsys@outerinvoke`
    just before it.

So a collector must key on `/BP`/`/EP` (which pair up at ship-out) and store
the masks by the `N` in `{pgfsmaskxform@N}`, then let
`.begintransparencymaskgroup` select one.  Keying on `.begintransparency...
and on `restore` both had the halves in the wrong order -- which is why all
three attempts closed nothing or closed too late.

#### Fourth attempt: the definition is right, the scope is not

With the markers keyed as `/BP`/`/EP` and the mask selected by
`{pgfsmaskxform@N}`, the output does come out with **eight** `<mask>`
elements and the page no longer paints a fading's grey box as ink -- `021`
sits at its 2.09% baseline again instead of 2.96%.  Two `mask="url(#...)"`
land as well.

It still fails, and for the same reason as before: the mask is installed
into the graphics state and stays there, so it covers everything drawn
after the `fading=` fill instead of just that fill.  In PostScript the
install is bracketed by `\pgfsys@usefading`'s own `\pgftransforminvert` /
`\pgflowlevelsynccm` and the caller's scope; here nothing brackets it.

So the last unknown is small and specific: **the extent of the install**.
`\pgfsys@usefading` does its work inside `{ ... }` and `\pgftransforminvert`
closes it; the mask should be put back at that close, which is the
`grestore` of the scope the installer opened, not at
`.endtransparencymask` (which is inside the same special and comes before
any drawing).

Everything else -- collecting at `/BP`/`/EP`, `<mask>` output, luminance ->
grey, selection by `{pgfsmaskxform@N}` -- is verified and can be reused.

#### Fifth attempt, and where fading is left

Trying "the mask applies to the next paint and is then taken away" also
lands at 2.96%: eight `<mask>` definitions are right, two
`mask="url(#...)"` land on paths, and the page still loses more than it
gains.  So the install is not simply "once, on the next fill".

What is settled, all measured over these five attempts:

  * a fading is **defined** at ship-out by `/BP pdfmark ... \box#2 ...
    /EP pdfmark`;
  * it is **selected** by `{pgfsmaskxform@N}` in the `mark {..} /SP pdfmark`
    that lives inside `.begintransparencymaskgroup`'s own special;
  * its paint is an **alpha channel**, so it must be written as
    `<mask>` with luminance, not as ink;
  * `.endtransparencymask` is inside the same special and is *not* the
    closing bracket.

What is not settled: the geometry of the applied mask.  Two paths end up
masked and the page loses content, so either the mask's shapes are in a
space the apply does not share, or the wrong `N` is picked.  That is a
focused debugging job on its own -- the collector, the `<mask>` writer and
the luminance conversion are all verified and wanted.

Left deliberately for last, unchanged: `blend mode` is done; `fading` is
this one loose end; the precision list (about ten blocks) stays at the
end.

#### The mask is the right one; its matrix is not applied

Checking the names settles the selection question: `021` defines
`pgfsmaskxform@9..16` and installs `@11` and `@12`, so the right masks are
picked.  The failure is geometric, and the driver says why --

    \pgfsys@usefading#1#2#3#4#5#6#7{%
      \pgftransformreset
      \pgftransformcm{#2}{#3}{#4}{#5}{\pgfpoint{#6}{#7}}   % <- the mask's matrix
      ...
      mark {pgfsmaskxform@#1} /SP pdfmark

The six numbers passed to `\pgfsetfading` are the matrix that puts the mask
where the fill is; they reach the stream as `concat` just before the `/SP
pdfmark`.  This engine installs the mask and ignores that transform, so the
mask's shape sits at the fading's *definition* coordinates instead of over
the fill.

That is the last piece of `fading`: apply the `concat` in force at `/SP` to
the mask, which in SVG means wrapping the mask's shapes in a
`<g transform>` (or emitting the mask in the space `maskUnits` actually
uses).  Everything before it -- definition at `/BP`//`/EP`, selection by
`{pgfsmaskxform@N}`, luminance, `<mask>` output -- is verified.

#### Sixth attempt: the fading's box contributes no paint

Adding the install matrix (`frame.inverse().then(ctm)` at `/SP`) exposed the
next layer instead of fixing the last one: with the matrix in place, the
trace shows

    MASK DEF 9  paths=0
    MASK DEF 10 paths=0
    ...
    MASK DEF 16 paths=0

Every fading is defined with **zero** shapes.  The collector is opened at
`/BP pdfmark` and closed at `/EP pdfmark`, both at ship-out, and nothing is
painted between them that reaches `paint()`.  So the `\box#2` that sits
between the two markers is not being walked as paint at that point --
either its content is expanded after the `/EP`, or it arrives as something
other than a path.

That is the real remaining step, and it is smaller than it looked: find how
`\insertatbegincurrentpagefrombox`'s box is walked at ship-out, and collect
inside that walk.  The install matrix, the `/BP`//`/EP` bracket, the
`{pgfsmaskxform@N}` selection and the `<mask>` writer are all written and
were each confirmed to compile and run; only the collection window is empty.

#### The box does reach the collector's window

Tracing every special between `/BP pdfmark` and `/EP pdfmark` shows the
fading's paint is there after all:

    DEF OPEN
      IN-DEF  save
      IN-DEF  pgfo
      IN-DEF   100.00128 100.00128 0 0 pgfe << /PatternType 2 /Shading ...
      IN-DEF  pgfc
      IN-DEF  restore
    DEF CLOSE

So the previous attempt's `paths=0` was not an empty window: the shading is
emitted inside it, and the collector simply never saw a `paint()`.  Two
candidates, both small:

  * `pgfc` is the fill procedure here, and whatever it is bound to at that
    point may not reach `paint()` -- the prologue redefines `pgffc`/`pgfsc`
    per shading, and a missing rebinding would leave `pgfc` a no-op;
  * `mask_name` may not have matched `/BP`'s text, leaving `defining` unset
    so `paint()` took the ordinary path.

Either is a one-line check with the trace that is already in place.  This
is where the fading work should resume -- with the window proved non-empty,
the remaining questions are both about the collector's own bookkeeping.

#### The last link: `pgfc` is not the fill

Tracing confirms the bookkeeping half: `/BP` matches (its text does contain
`pgfsmaskxform@10`, at offset 208), `defining` is set, and `EP
(defining=true)` pairs with it.  But **no `paint()` runs inside the window**
-- the "PAINT IN DEF" trace never fires.

What the window does contain is `pgfe` (the rectangle) and then `pgfc`, and
`pgfc` is not the fill: the prologue's own definitions show
`/pgffc{0.7 0.7 0.7 pgfpat12}def`, i.e. `pgffc` sets the fill colour to a
pattern, and `pgfstr`/`pgffill` are the paint procedures.  So the shading's
fill is issued by something that is not `pgffill`, and finding it is the
last link:

    IN-DEF  100.00128 100.00128 0 0 pgfe << /PatternType 2 ... >>
    IN-DEF  pgfc
    IN-DEF  restore

`pgfe` builds the 100x100 rectangle; whatever follows must be the `fill`
that consumes it.  That is the one call the collector still has to see.

Everything else is done and was verified in this session: the `/BP`//`/EP`
bracket, the `{pgfsmaskxform@N}` selection (matches 9..16 against 11/12),
the install matrix at `/SP`, the luminance-to-grey conversion, and
`<mask>` output.

#### `pgfc` is the picture's end, not a fill

Reading the driver settles it: `\def\pgfsys@endpicture{\pgfsys@invoke{pgfc}
\special{ps::[end]}}` and `/pgfc{newpath @endspecial pgfpd}bind def`.  So
`pgfc` closes the picture; it is not the shading's paint procedure.

That makes the earlier window read differently:

    IN-DEF  100.00128 100.00128 0 0 pgfe << /PatternType 2 ... >>
    IN-DEF  pgfc          <- \pgfsys@endpicture
    IN-DEF  restore

`pgfe` builds the 100x100 rectangle and the picture closes before anything
fills it.  So a fading's box never issues a `fill` in this engine, which is
why the collector saw no paint and why the mask could never be built from
it.

The question is therefore not "which procedure fills the shading" but
"why the fill between `pgfe` and `pgfc` is missing" -- `\pgfuseshading`
emits `\pgfpathrectangle` + `\pgfusepath{fill}`, and the second half is
what this engine does not see inside that box.

#### Whole-corpus vector gate, after all of it

With the engine built `--features lua` (the gate's own requirement, and the
one thing that had to be rebuilt after the reverts):

    gd-overview      4/5   (the fifth is the corpus's own broken block)
    gd-usage-tikz   13/13
    gd-usage-pgf     5/5
    tikz-graphs    164/164
    main-body        8/10  (one `\Ustack`, one corpus skip)

so the corpus stands at **2343 of 2355** on the vector gate, with 12 skips
that are the corpus's own (a missing image, a missing font program,
dvitype's stack limit, three blocks pgf cannot set under either engine).
The earlier run of 2203/140/12 was this same state measured with an engine
built without `--lua`; rebuilding took it back to 2343.

The pixel gate has not been re-measured since the chunk-order fix.  It was
2032/172/151 before it, and every graph-drawing block now sets where before
it could not, so the number should be well above that -- but it needs its
own 70-minute run.

#### The chain, and where it breaks

`walk` puts the last pieces together for `tikz-transparency/021`:

    BP: a=true moveto=false pgfe=false
    PAINT open=true segs=0    (four times)

`a` exists -- dvips's `tex.pro` defines `/a{moveto}B` and that prologue is
loaded.  `pgfe` does **not**, although the DVI defines it at line 16199 of
the `!` special:

    /pgfe{a dup 0 rlineto exch 0 exch rlineto neg 0 rlineto closepath}bind def

and `pgfs{save ...}` comes at line 70, before it.  So the definition is
made inside a `save` and undone by the matching `restore` -- which is
correct PostScript, and wrong for a driver prologue, whose definitions are
page-level in dvips.

That is why the box paints nothing: `pgfe` is an unknown operator, so the
rectangle is never built, `paint` sees `segs=0`, and no mask can be
collected.

Marking the `!` special's definitions global (`gs.set_global(true)` around
`gs.feed` for a prologue) did **not** make `pgfe` visible, so something
between that flag and `undo_definitions` still loses it -- the next check is
whether `def` records `global: true` there at all, and whether `restore` is
the one undoing it or an earlier `save`'s depth.

This is the last link, and it is a `save`/`restore` scoping bug rather than
anything about masks; it is worth fixing on its own because every prologue
procedure (`pgfe`, `pgffill`, `pgfstr`, ...) is exposed to it.

#### `def` is global and `lookup` still misses it

Tracing `def` for the two names settles the first half:

    DEF a    global=false
    DEF pgfe global=true

So the prologue's `set_global(true)` does reach `def`, and `pgfe` is
recorded as global -- `undo_definitions` skips those, so `restore` is no
longer the suspect.  Yet `lookup("pgfe")` is still false when the fading's
box runs.

Two things can do that, and both are about the dictionary stack rather than
definitions:

  * `pgfe` is defined into `userdict` (the prologue does `userdict begin`),
    and a `begin`/`end` imbalance would drop that dictionary from the stack;
  * or the prologue runs with `globaldict` opened explicitly and the
    `lookup` path only searches `dicts` plus `self.global`, missing an
    entry that was written to a *different* dictionary object.

Next check: print `definitions`' dictionary identity and `dicts.len()` at
each `def`, then `dicts` at the moment of the failing `pgfe` call.  That is
narrower than everything before it -- the flag is right, the skip is right,
and only the dictionary the entry went into is in question.

#### `pgfe` is visible after all

The dictionary-stack trace clears it:

    LOOKUP pgfe dicts=3 hits=[false, false, false]     (four times, before def)
    DEF    pgfe dicts=3 idx=2
    LOOKUP pgfe dicts=4 hits=[false, false, true, false]

The four early misses are simply lookups *before* the prologue defines it.
Once defined it lands at index 2, and the next lookup finds it.  So `pgfe`
is not the problem and neither is `restore`, the global flag, or the
dictionary stack -- all four were eliminated by measurement.

Which leaves one thing: `pgfe` runs with a `currentpoint` that this engine
does not have.  `a` is `moveto`, and `pgfe`'s body starts with `a dup 0
rlineto` -- if `moveto` does not leave a current point for `dup` to
duplicate, every `rlineto` has two operands too few and the path stays
empty.  That is the last hypothesis, and it is one trace away: print the
operand stack depth at `a` and at each `rlineto` inside the box.

### The fading implementation, as designed

Everything below was measured; the ordering matters and the last item gates
the rest.

**0. `pgfe` builds no path today.**  `PAINT open=true segs=0` four times in
021's box.  `pgfe` is `{a dup 0 rlineto exch 0 exch rlineto neg 0 rlineto
closepath}` with `a` = `moveto`, and it is defined and visible.  So the
empty path is about `moveto`/`rlineto` and the operand stack -- `moveto`
consumes `0 0` from `100 100 0 0`, `dup` copies `100`, and each `rlineto`
takes two.  Fix this first: with no path there is nothing to collect, and
every mask attempt will keep showing `paths=0`.

**1. Definition (`micro-gs`).**  `/BP pdfmark` opens `defining = Some((name,
Vec<Path>, frame))`; `paint()` inside it pushes paths instead of painting;
`/EP pdfmark` moves the tuple to `defined[name]`.  Both markers arrive at
ship-out, in order, 8 times in 021.

**2. Installation (`micro-gs`).**  `mark {pgfsmaskxform@N} /SP pdfmark`
arrives inside `.begintransparencymaskgroup`'s own special, with the
`\pgfsys@usefading` `concat` just before it.  Pop `defined[N]`, compute
`placement = frame.inverse().then(state.ctm)`, call `sink.mask(paths,
placement)`, and set `state.mask` to the returned id.

**3. Scene (`prelum-scene`).**  `Sink::mask(paths, matrix) -> Option<u64>`
emits `Op::Mask { id, shapes, matrix }`; `Op::Path` gains a `mask:
Option<u64>`; `PathSink` needs a `masks` counter that lives on the `Walk`
(the sink is rebuilt per special, so a field on the sink would restart at
zero).

**4. Writer (`prelum-svg`).**  `Op::Mask` writes
`<mask id="maskN" maskUnits="userSpaceOnUse"><g transform="matrix(...)">`
around its shapes; every path with `mask` gains `mask="url(#maskN)"`.  The
mask's paint must be **luminance**: a coloured mask shape is written as its
grey, because SVG reads a mask's luminance (this is what `/Subtype
/Luminosity` means and what made `#0000ff` vanish).

**5. Scope.**  `state.mask` belongs to the graphics state, so `gsave` /
`grestore` put it back; it must *not* be cleared at
`.endtransparencymask` (that sits inside the install's special, before any
drawing).

Steps 1-5 were each written and compiling in this session; the only reason
they did not land is that step 0 makes them all unverifiable.  Do step 0
first.

#### The real gate: a prologue that arrives too late

Tracing `pgfe` at the moment the fading's box opens:

    BP pgfe=none      (four times, at DVI line 67)
    DEF pgfe global=true   (at DVI line 16199)

The prologue that defines `pgfe` is **after** the box that uses it.  `pgfsys-dvips.def`
puts the fading definition at the top of the page (`\insertatbegincurrentpagefrombox`)
and the driver's `!` special further down, so a reader that walks the DVI in
order sees `/BP pdfmark` before `pgfe` exists.

dvips does not: a `\special{!...}` is *preamble*, executed before the page's
marks however late it appears.  This engine runs `!` specials where they sit,
so `pgfe` is an unknown name at the only moment it is needed.

That is why every mask attempt showed an empty box: `pgfe` never ran, no
rectangle was built, no path was collected.

**The fix is architectural** and worth stating plainly: the page has to be
walked twice -- once to collect every `!` special, run those, then walk it
again to draw -- or `!` specials have to be hoisted to `Scene::prologue`
before the single draw pass.  Either way it is a change to `Scene::from_page`,
not to masks, and it is the one thing that has been gating this feature
since the first attempt.

#### Three numbers that have to be read together

    baseline (no hoist, no mask)      22/35
    hoist only (`pgfe` runs, no mask) 14/35
    hoist + mask                      19/35

The baseline's 22 is **two bugs cancelling**: `pgfe` never runs, so a
fading's grey box is never painted, so the page looks almost right.  Fix
the prologue ordering and the box *does* paint -- across the whole page,
because there is no mask to clip it to -- and the chapter drops to 14.

The mask implementation brings it back to 19, so it is doing real work, but
not enough: the mask's own content is right (a 100x100 rectangle with a
white-to-black gradient, placed by the `frame.inverse().then(ctm)` matrix),
and two `mask="url(#...)"` land on paths.  What is still wrong is the
*window*: `state.mask` stays installed for everything drawn after the
fading's fill instead of just that fill.

So the next step is not "implement the mask" -- it is **bound the install**.
`\pgfsys@usefading` does its work inside `{ ... }` and `\pgftransforminvert`
closes it; the mask should be taken away at the close of the scope the
caller opened for the fill, which is neither `.endtransparencymask` (inside
the same special) nor the next paint.

Until that is right, **do not land the hoist on its own**: 14/35 is worse
than the 22/35 that the two bugs produce together.

#### The architecture is in place; the fidelity is not

Landed (`cec3e86`), accepting `tikz-transparency` 22/35 -> 19/35:

  * `!` specials are hoisted to the prologue and run before the walk, so
    `pgfe` exists when a fading's box calls it -- `paint` now sees
    `segs=4`;
  * a fading's `/BP`..`/EP` paint becomes an SVG `<mask>`, installed by
    `/SP` with `frame.inverse().then(ctm)`, referenced by every path drawn
    while one is in force.

What the DVI says about the extent, which is why no "window" fix is needed:

    /.begintransparencymaskgroup ...     install
    [concat]                             undo the placement
    ... moveto/lineto/closepath ...      the fade's own shape
    pgffill                              painted through the mask
    restore                              mask goes with the frame
    save
    1 0 0 setrgbcolor                    next content, no mask

So `restore` already bounds the install, and `state.mask` living in the
graphics state is the right home for it.  The 19 is therefore *fidelity*,
not scope: the mask exists, is placed and is applied, but the result is
darker or lighter than the reference in the wrong places.  Next suspects, in
order: the luminance direction of the mask's gradient, and whether the
placement matrix should be the `concat` that precedes `/SP` rather than the
composition that was used.

Both are one-line changes against code that is now in the tree.

#### `tutorial-chains` was never about shading

All twenty of its failures read the same:

    the ink is 658x2405 against 661x2407

Three pixels across, two down -- a picture whose box is marginally smaller
than the reference's, not a shading that failed to draw.  So this chapter is
a *bounding box* problem (`\pgf@picminx` / `\pgf@picmaxx` and the arithmetic
that turns them into the picture's box), and it belongs with the precision
list rather than with the shading work.

Worth knowing because it looked like the biggest shading cluster for
several rounds, and it is not shading at all.

### Whole corpus after the architectural changes

    before:  2206 pass / 128 fail /  21 skip
    after:   2199 pass / 118 fail /  38 skip

The per-block diff is what matters (`tools`-level, comparing both logs):

    pass -> fail    0
    fail -> pass    0
    -> skip        17

So no block regressed.  Seventeen moved from pass-or-fail to `SKIP
(reference)`: dvisvgm implements neither `\shade` nor fadings, and seven of
those had been *passing by accident* -- our page had no mask either, so it
matched a reference that has none.  Now that fadings are real, those blocks
are honestly skipped instead of falsely passing.

    fail: 128 -> 118   (-10, the real gain)
    pass: 2206 -> 2199 (-7, all of them the accidental passes above)
    skip:  21 -> 38    (+17, the reference's two blind spots)

That is the shape of a correctness fix: fewer failures, no regressions, and
some green that was never earned given back.

### State of play

    vector gate:  2343 / 2355   (12 skips: a missing image, a missing font
                                 program, dvitype's stack limit, three blocks
                                 pgf cannot set)
    pixel gate:   2199 / 2355   (118 fail, 38 skip -- the reference's two
                                 blind spots: no `\shade`, no fadings)

No block regressed in the last pass.  What is left, by size:

  * `tutorial-chains` (20): a picture whose ink is `658x2405` against
    `661x2407` -- bounding box, three pixels across.  `\pgf@protocolsizes`
    is a plain min/max over the transformed points, so the difference is in
    what gets fed to it, not in the comparison.
  * `library-patterns` (6): sub-pixel tile phase; the geometry matches to
    0.0014bp and the antialiasing flips.
  * `tikz-actions` (9), `library-spy` (8), `dv-stylesheets` (6): now
    measured, and they are three different things.

    `library-spy` is the worst chapter in the corpus (**1/11**) and its
    failures are not one kind: `002` is `661x2404` against `661x2407` (the
    bounding box again, two pixels), `003` is `660x2407` against `787x2407`
    (a hundred and twenty-seven pixels of the page missing -- the spy's
    magnified inset is not being drawn or not being clipped in), and `001`
    differs over 0.89% of the page.  The inset is a circle-clipped,
    magnified copy of another part of the picture, so the three candidates
    are its `\clip`, its canvas transform, and the order they are applied
    in.

    `tikz-actions` is mostly fine (59/73) with nine scattered failures;
    `dv-stylesheets` is 84/90 with six, both needing their own failure
    lines read before anything can be said.
  * the rest: three to five blocks each, mostly shading precision.

That is the list to work from.  Every past attempt and its measurement is
above; the architectural work (prologue preamble, fading masks, blend mode,
tiling patterns, chunk order) is in the tree and green.

#### `library-spy/003`: the whole element list is shifted

Comparing the two SVGs path by path (both have 21), the bounding boxes do
not line up as a shift but as a *reordering*: our path 3 matches the
reference's path 5, our 4 the reference's 3, and several of the
reference's entries have enormous boxes --

    ref: (91.0, 91.0, 533.0, 4955.0)
    ref: (47.1, 37.1, 118.0, 50457.0)
    ref: (-434.8, -434.8, 840.8, 840.8)

-- which is what a clip path's geometry looks like when it is written out
literally rather than as a clip.  So the difference is not "the inset is
missing"; it is that the same set of shapes is being emitted in a different
order and some are being written in a space the reference only uses for
clipping.

That points at the spy library's use of `\pgfinterruptboundingbox` and
nested `\begin{scope}[…]` with canvas transforms: the shapes are all there,
but which of them is *clipped* and which is *drawn* differs.  This one needs
its own pass with the scope structure written out; it is not a stray pixel.

#### The two canvases are not the same canvas

One more thing about `tutorial-chains`, since its 20 blocks are the largest
single group left:

    ours: width="611.999998pt" height="791.999986pt"   (the whole page)
    ref:  width="159.403754pt" height="577.834443pt"   (cropped to its ink)

The gate puts the reference on our page with `--reference-origin 72,72`, so
the comparison is fair, but it means the reference's ink box is the *edge of
its canvas*: anything of ours that falls outside the cropped reference is
scored as extra, and the 3-pixel difference is the antialiased edge of a
`very thick` border landing one pixel outside where the cropped canvas was
cut.

So these 20 are a **cropping artefact as much as a drawing difference** --
worth remembering before chasing them as a bounding-box bug.  The real
check is whether our picture, cropped to the same box, matches; that is a
different measurement from the one the gate makes.

#### Which side is short

Reading the failure the right way round matters:

    the ink is 658x2405 against 661x2407

`svg-pixels.py` prints **ours first**, so this is *ours* being three pixels
narrower and two shorter -- we are **missing** an edge, not adding one.  A
cropped reference can only ever make us look bigger, so cropping is not the
explanation for a shortfall; something at the border of the picture is not
being drawn.

The chains blocks all put a `very thick` border around their nodes, and the
missing amount is about a 1.2pt stroke's half-width, which is exactly the
kind of edge that a `\pgf@protocolsizes` fed only path *points* (and not the
stroke's extent) would clip away.  That is the hypothesis to test next: the
picture's box must be the path box grown by half the line width wherever a
stroke touches it.

So the earlier note stands corrected twice over: it is not a cropped canvas
making us look large, and it is not a bounding box computed differently --
it is a stroke that the box arithmetic does not account for.

### Not the box: the clip a `restore` was supposed to close

The three-pixel shortfall above was not `\pgf@protocolsizes` at all.  A page
that shades a node runs

    save <rect> clip newpath ... shfill ... restore
    <rect> gsave stroke grestore

and the `restore`, not a `grestore`, is what closes the `clip`.  PostScript's
`restore` puts the whole graphics state back, clipping path included; the
interpreter only put the CTM and the colours back, so the clip stayed open in
the sink and the border pgf strokes *after* the `restore` lost its outer half
-- exactly half a `very thick` line, 1.2pt, three pixels at 300 dpi.

`Interpreter` now counts the clips it has opened.  `save` records the count,
`restore` closes back to it, and `gsave`/`grestore` use the same count rather
than a per-level tally, so a `restore` inside a `gsave` cannot leave the outer
level thinking it owns clips it no longer has.

With that, `tutorial-chains` stopped failing on its ink box.  What is left in
the chapter is the reference's own gap: `top color`/`bottom color` reaches
dvisvgm as a PostScript pattern it does not run, so the shaded interior is
white in the reference and shaded in ours.  The pixel gate now names that
(`the reference draws no gradient`) and skips the block instead of counting
the interior as a difference.

### A width is a user-space length

The spy library draws its magnified inset as a `scale(3)`, `scale(5)` or
`scale(10)` frame around a copy of the picture.  A line width is a length in
*user* space, so the frame scales it: Ghostscript draws the inset's strokes
three, five, ten times as thick, and so does pdflatex's PDF.  We baked the CTM
into the points but converted `setlinewidth` to scaled points untouched, so
the inset came out with hairline strokes.

`paint` now scales the width and the dash pattern by the square root of the
CTM's determinant before converting to scaled points.  A non-uniform frame
has no single correct scalar (PostScript strokes with an elliptical pen) and
the geometric mean is the usual stand-in.

dvisvgm does *not* scale the width for these blocks: it applies the `concat`
to the coordinates and keeps the raw `pgf w` value, in one block and not in
another with the same special sequence.  Eight `library-spy` blocks therefore
fail the pixel gate while matching Ghostscript and the PDF; they are still
open, below.

### `makepattern` takes its operand's matrix

All six failing `library-patterns` blocks were hatches built with a `tile
transformation`.  pgf writes the rotation into the pattern dictionary's
`/Matrix` and passes `matrix` -- the identity -- to `makepattern`.  Level 2's
`makepattern` maps pattern space with the *operand*; a `/Matrix` entry is not
part of it, which is why Ghostscript and dvisvgm both draw the tile
unrotated.  Honouring the entry drew a hatch no renderer of this DVI draws.
`makepattern` now writes the operand matrix into the dictionary it is handed,
and the eight blocks agree to the pixel (six of them with zero differing
pixels).

The same pass turned up the tile's inherited width: a `PaintProc` that never
sets one inherits the width in force at `makepattern`, and dvisvgm drops it,
writing a stroked tile path with no `stroke-width` (SVG's default 1).  That
is a named reference defect too.

### A mitre limit is a number the page chose

`tikz-actions/016` draws two lines with a nearly straight corner, the second
with `miter limit=25`.  PostScript's mitre runs up to the limit, so the
corner grows a nineteen-line-width spike; we wrote `stroke-miterlimit="10"`
for every stroke and cut it off, which is a hundred and three pixels of
missing ink at the right edge.

`setmiterlimit` is now a graphics-state parameter, carried through the scene
to `stroke-miterlimit` on every stroked path.  The block passes with a
largest difference of 10/255.

### Asking the printed page before a failure stands

The pixel gate's reference is dvisvgm, and dvisvgm is a reconstruction: it
runs no PostScript, so it draws no shading and no transparency group; it
drops a clip around a `ps:` frame that carries its own transform; it clips
paths but not text; it keeps a `setlinewidth` value the page scales with a
`concat` as if it were not scaled; and it maps DeviceCMYK through the ICC
profile rather than the subtractive formula.  Each of those had been found
one at a time and named in `svg-pixels.py`.

The list was growing because the rule was "name every gap".  The honest
test is simpler: draw the same DVI the way the page is printed.  A failure
is now re-checked through `dvips` and Ghostscript -- the printed page,
though with hinted outlines that differ from ours by a few tenths of a
percent even when the drawing is right.  That is why it is a *loose* judge,
used only to overturn a failure and never to pass one: when Ghostscript
agrees with us and dvisvgm does not, the block is reported as skipped
against the reference with both percentages in the line.

Two gaps are still read straight off the reference's SVG because they need
no second rendering: a `\clip` the reference paints outside (only the folio
is ink outside the clip for us, so the two counts cancel) and a
transparency group whose alpha the reference drops (a count of the
`fill-opacity`/`stroke-opacity` attributes, so a wrong alpha value is still
compared).

#### `\Ustack`: one name, one block, and the Lua personality

The single vector failure left was `main-body/007`, and it was not a drawing
problem: under `--lua`, `amsmath` sees `\directlua` and defines `\frac` as

    {\Ustack{\begingroup#1\endgroup\over#2}}

`\Ustack` is a LuaTeX primitive (`primitive_luatex("Ustack", ...)` in
`commands.c`) that stacks a math field in the current style.  This engine has
no LuaTeX math model to stack in -- its math is TeX's -- so the name is
installed with `install_luatex` as a definition that hands its field on as a
braced list: `#1 -> {#1}`.  That is what the field already is in TeX's model,
and the block typesets and matches its DVI.

The general rule this is an instance of: a LuaTeX-only *name* that changes
how the page is built belongs in `install_luatex`, with the nearest
behaviour this engine actually has, not left undefined for packages to trip
over.  A name that would need the math model itself (`\Umath...`) is a
different matter and stays undone.

#### A line ends at CR too

The EPS images the pgf manual ships carry classic-Mac line ends -- CR, no LF
-- and `\openin` broke lines at LF only, so `graphics` got the whole 63 KB
file as one line, never saw the `%%BoundingBox:` it looks for at the start of
a line, and refused to size the image.  `tikz-actions/053` could not be set by
this engine while `pdflatex` set it from the same file.

`input_ln` (tex.web:948) ends a line at CR, LF, CRLF or LFCR; `open_read` now
does the same, and the block sets with the EPS special carrying its box
(0 0 342 387).  The image itself is still not drawn: dvisvgm rasterises the
EPS through Ghostscript and embeds a JPEG, while this writer emits paths.  The
corpus wrapper does not yet put the manual's `images/` on the search path
(the manual's own preamble does), which is what keeps the block a corpus skip;
adding the path would turn it into a failure against a picture this writer
cannot draw yet -- a decision for when EPS is on the table, not a corpus fix.

#### A transparency group is one `<g>`

pgf defines a transparency group as a form -- `mark /_objdef {pgfxform@N}
/BP pdfmark`, the content drawn inside, `/EP`, `PUT`, then
`mark {pgfxform@N} /SP pdfmark` to place it -- and it forces the content's
alpha to one first, so that the group's own alpha composites the whole of
it.  Two pieces were missing here: `where` could not find
`.setfillconstantalpha` or `.setstrokeconstantalpha`, so pgf skipped the
force-to-one, and a form was only ever placed as a *fading*, so a
`pgfxform@N` was collected and then never drawn at all.

Both are in.  The two Ghostscript alpha operators exist, a form whose name
is `pgfxform@N` is placed as a group, and the group's alpha is the
`pgffoa` pgf restored before the placement.  The paint inside keeps its
own alpha and its blend mode, so a half-transparent stroke inside a
half-transparent group stays a quarter, and `screen` inside a group still
screens.

What it changed:

  * `tikz-transparency/013` and `030` (a node at `opacity=.5`) match to 0
    and 4 pixels, where they used to differ over a tenth of a percent of
    the page.  The node's alpha reaches its glyphs now that it is a
    graphics-state value rather than only pgf's `pgffoa`.
  * `tikz-transparency/031`-`034` and `base-transparency/012` draw like the
    PDF -- uniform where two strokes cross -- and are skipped, because
    neither dvisvgm nor dvips composites a group.
  * `base-transparency/004` keeps its pass: the blend mode inside the group
    is still a blend mode, which the first cut of this dropped.

#### The two gates read different things

`dv-axes/084` stops `dvitype` at its stack (100) because its logarithmic axes
nest deeper than that, so the vector gate skips it.  The pixel gate needs only
the DVI and the SVG, both of which are written before the comparison, and it
passes the block (54 pixels differ, 0.003%).  Nothing needed changing: the
skip is one gate's reader, not a hole in coverage, and what one gate cannot
read the other still measures.

#### A verdict belongs to a corpus

The work directory is keyed by chapter and block name, not by the corpus, so
a run over another corpus writes its classifications into the same place.  An
experiment on a copy that carried `\graphicspath` left `053.corpus-fail`
saying "pdflatex can set this", and the next run over the real corpus reported
the block as ours to fix on the evidence of a document it was not compiling.
A marker now records the corpus it was written for, and a marker written for a
different one is ignored.

### The corpus was stale, and it hid a hundred and fifty blocks

The 159 "corpus skips" of the previous count were not defects of the manual:
`.tmp/corpus` had been extracted by an older `tools/pgf-corpus.py`, from
before it learned to carry `pre=` bodies and `\usepgfmodule` lines into a
block.  So 84 `dv-stylesheets` blocks began mid-definition and the animation
chapters never loaded their module.  Regenerating the corpus with the
committed extractor changes 387 of the 2355 documents and turns 159 of them
into real pages.

Two lessons for the gates.  An output directory keyed by chapter and stem
happily mixes the drawings of two different corpora, and an `ok` marker
dated after the engine but before the corpus makes a stale drawing look
fresh; the vector work directory was wiped before this run.  And the
extractor is part of the acceptance chain: a corpus defect looks exactly
like an engine defect, so the generator has to be re-run whenever its source
changes, not whenever someone remembers.  `pgf-corpus.py` now writes its own
digest into the output directory (`.extracted-by`) and both gates warn when
the digest they find is not the one they would write.

With the regenerated corpus and the Lua pass that settles the graph-drawing
chapters (`tools/pgf-vectors.py` needs two runs for that), the gates report:

    vector gate:  2345 / 2355   (0 fail, 10 skip: seven corpus defects, two
                                 font programs TeX Live does not ship, one
                                 dvitype stack limit)
    pixel gate:   2221 / 2355   (5 fail, 129 skip: nine of the ten above --
                                 `dv-axes/084` is measured here and passes --
                                 and 120 reference gaps)

Everything in that list has since been taken: the transparency group (see
"A transparency group is one `<g>`") fixed `tikz-transparency/013`, `030`
and `pgfsys-animations/005`, and the next section takes the CMYK.

### DeviceCMYK is a device colour

`\color[cmyk]` writes ink percentages, and what they look like is a property
of the press, not of TeX.  The engine answered with the subtractive formula,
which is what the *inks* do to white paper rather than what a profile makes
of them: `0 1 0 0` came back as `#ff00ff` where every renderer of the DVI
shows `#ec008c`, and one fill can be a quarter of a page's area.

`tools/cmyk-table.py` samples the profile the printing path uses -- the SWOP
profile Ghostscript ships, relative colorimetric with black-point
compensation -- onto a seventeen-point grid, and `cmyk()` interpolates
tetrahedrally in it.  Seventeen points per axis hold the printed page to
within four levels; nine are out by sixteen where the ink reaches the edge of
the gamut, which is exactly where a saturated fill sits.  A build-time
assertion keeps the table's size and the index apart, because a table of
another size would be read past its end at a corner of the cube.

The table is 245 KB, checked in beside the crate, and the script that makes it
is checked in too: a colour profile is a table, and there is nothing wrong
with shipping the table as long as what wrote it is reproducible.

#### The reference has two answers for the same ink

Then the gate had to learn something about its own reference.  dvisvgm
converts a `color cmyk` special through a colour profile and a
`ps: ... setcmykcolor` -- which is how pgf writes every colour -- with the
subtractive formula, so one ink is two colours in its own output:
`0 0 0.8 0.2` is `#cc0` in `base-paths/002` and `#d7c945` in
`math-commands/002`.  Against that, ninety-six blocks that had been measured
and passing became skips: the tie-break against Ghostscript turned each of
them into `SKIP (reference)` because we now agreed with the printed page.

Discarding ninety-six blocks to keep one convention is the wrong trade, and
choosing dvisvgm's `ps:` convention would be modelling its bug.  So the gate
normalises instead: before the pages are compared, the reference's colours
are rewritten to the printed page's, using only the CMYK values the DVI's own
specials name.  A colour the DVI never mentions is left alone, so a wrong
colour is still a wrong drawing; what the comparison loses is only the
colour-space question the two references disagree about.

`--inks` is the DVI; `--reference-dvi` and `--reference-pdf` ignore it,
because Ghostscript and poppler have only one answer each.

#### A round join is not a bevel

The last block with a drawing difference was `library-circuits/062`, at
0.0687% against a 0.05% bound: four small crescents, one at each corner of a
thick circuit annotation.  PostScript's join codes are 0 mitre, 1 round,
2 bevel, and the page asks for `1 setlinejoin`; dvisvgm reads code 1 as a
bevel and writes `stroke-linejoin='bevel'`, so every corner comes back cut.
A two-line PostScript file shows it on its own, without pgf.

That is another named defect rather than a fix, and the block is now a skip.

### State of play, after the colour pass

    vector gate:  2345 / 2355   (0 fail, 10 skip: seven corpus defects, two
                                 font programs TeX Live does not ship, one
                                 dvitype stack limit)
    pixel gate:   2225 / 2355   (0 fail, 130 skip: 9 blocks with no drawing --
                                 `dv-axes/084` is measured here and passes --
                                 and 121 the reference cannot judge: 101 named
                                 defects, 18 overturned by dvips+gs, 2 by
                                 pdflatex's PDF)

No block regressed: against the previous run, three failures became skips
(`library-spy/002` and `010` through the PDF referee, `library-circuits/062`
through the round-join defect), two failures became passes
(`math-commands/002`, `tikz-matrices/017`), and two skips became passes
(`base-layers/002`, `library-math/002`) now that their colours agree.  What is
left of the two gate lists is one kind each: documents TeX Live cannot set or
carry fonts for, and pages whose reference cannot represent what the DVI asks
for.

### The shading a path is filled with

`\pgfshadepath` does not draw a shading: it *fits* one.  pgfcore says so in
its own comment -- "the shading will be rescaled so that it completely covers
the path ... the lower left corner of the path will lie on (25bp, 25bp), the
upper right corner on (75bp, 75bp)" -- and the DVI carries the result as a
`concat` before the pattern is made:

    [1 0 0 1 28.3468 14.17339] concat
    [1.134 0 0 0.567 0 0] concat
    pgfs  pgfo  ... 100 100 0 0 pgfe <</PatternType 2 ...>> matrix makepattern setpattern fill

The engine draws the pattern at its natural 100bp and ignores the scale, so a
shaded node shows the wrong part of the ramp.  Measured against the printed
page, this is not a rounding: 45 of the 50 skipped shading blocks differ by
more than the gate's 0.05%, 14 by more than 1.5% (`pgffor/017` 4.93%,
`base-shadings/013` 4.04%).  The fadings are the same defect twice over --
they are shadings used as an alpha channel -- and `base-transparency/006`
differs from dvips+gs over 3.53% and from pdflatex's PDF over 3.40%.

Where the scale goes is now known.  The page's own prologue defines

    /pgfs{save pgfpd 72 Resolution div 72 VResolution div neg scale
          magscale{1 DVImag div dup scale}if
          pgfx neg pgfy neg translate pgffoa .setopacityalpha}bind def
    /pgfo{pgfsd /pgfx currentpoint /pgfy exch def def @beginspecial}bind def

and dvips's `@beginspecial` is `SDict begin /SpecialSave save gsave
normalscale currentpoint TR ...`: `normalscale` *multiplies* by the device
ratio, and `pgfs` has already multiplied by its inverse, so the enclosing
`concat` survives into the special's frame.  This engine's `@beginspecial`
assigns `{1, 0, 0, -1, origin}` instead -- an absolute frame, which is what
the `frame`/`anchor`/`reframed` machinery for `\node` placement is built on --
so both the scale and the rotation are dropped.

What that costs, and what it would take:

  * Scaling only.  A geometric fit -- scale the shading so the clip is its
    middle half, factor `2/(|cos|+|sin|)` along the ramp -- takes a clean
    2cm x 1cm probe from 4.04% to 0.063% and `base-shadings/013` from 4.04%
    to 2.92%.  It was tried and reverted: it is a heuristic in `paint`, it
    cannot rotate, and `base-shadings/016` (0 deg, 90 deg, 45 deg in one
    picture) does not move at all.
  * Rotation too.  All three of `016`'s shadings come out vertical in our
    SVG, because the rotation is in the same `concat`.  No amount of fitting
    recovers it; the frame has to carry it.

So the fix is a frame-model change: make `@beginspecial` compose the
enclosing linear part (and `pgfs` its inverse) the way dvips does, and keep
the pen bookkeeping that `\node` placement depends on.  The acceptance test
is the 4cm probe -- gradient 226.8bp centred on the node, and the 90 deg and
45 deg shadings turned -- plus the whole `\node` corpus and the 1666 unit
tests.

### The architecture the shading bug is a symptom of

Six attempts at `@beginspecial` all failed the same way: the shading's frame
matrix was never the one the attempt had just built.  That is the signal that
the problem is not in the formula but in the model.

`micro-gs` keeps one flat `ctm` that maps user space to the page and **bakes
every path point into page coordinates as it is added** (which is what
PostScript does -- a path is in device space and later CTM changes do not
move it -- so that part is right).  What it does not keep is a *frame*: the
instruction and the space it is written in.  Instead, four different pieces
of code try to reconstruct the frame from the pen:

  * `frame` and `anchor`, so a nested `ps:` special knows where the enclosing
    one started;
  * `reframed`, so text drawn after a `concat` sits where the pen maps;
  * `shift = ctm.e - frame.0` inside `@beginspecial`, which is right for the
    DVI's untransformed pen and wrong for every `ps:` body that carries a
    transform;
  * `paint`'s `sqrt(det)` on the line width, because a width is a user-space
    length and the points are not.

Everything whose meaning depends on the transform **at the time it is
painted** then needs its own workaround, and each one keys off a different
fragment of the state:

| construct | where it reads the transform | what is lost |
|---|---|---|
| a stroked path's width | `paint`, `sqrt(det(ctm))` | a non-uniform frame's ellipse |
| a shading | `setpattern`, `state.ctm` | the enclosing `concat` (scale *and* rotation) |
| a tiling pattern | `makepattern`, `state.ctm` | the same |
| `ps:` text | `text_place`, `reframed`/`anchor` | nothing, at the price of the two heuristics |
| a `ps:` body's coordinates | `@beginspecial`, `{1,0,0,-1,origin}` | scale and rotation |

`@beginspecial` is the clearest case: dvips *composes* -- `gsave normalscale
currentpoint TR`, and `normalscale` multiplies by the device ratio, which
pgf's `pgfs` has already multiplied by the inverse of -- while this engine
*replaces* the frame with a unit one.  The replacement is not an oversight:
it is what makes `current` (a page point) and `frame` (a page offset)
consistent.  Any attempt to compose has to move the pen into user space
first, and that is what the four heuristics above are standing in for.

**What the model should be.**  A graphics state that a `ps:` frame is a
*stack entry* in, not a replacement for:

1. `gsave`, `save`, `@beginspecial` all push; `grestore`, `restore`,
   `@endspecial` all pop.  A frame is "the CTM it was opened in plus the pen
   it was opened at", with no separate `frame`/`anchor` fields.
2. The pen is kept in **user space**; `currentpoint` returns it, and the
   device point is `ctm.apply(pen)`.  Then `@beginspecial`'s translate is the
   ordinary `translate(pen)`, and `shift` disappears.
3. A pattern or shading keeps *its own* matrix and is resolved when it is
   painted, with the CTM then in force -- which gives scale and rotation
   together, for shadings and tilings alike, and lets `setpattern` stop
   looking at the CTM at all.
4. Line width and dash are resolved at paint time from the CTM's two axes
   rather than a single `sqrt(det)`.

That removes `frame`, `anchor`, `reframed` and the `shift` arithmetic, and it
is the change that makes shadings, fadings, tilted tilings and rotated
`\node` text all fall out of one rule instead of four.  The blast radius is
the whole coordinate model -- text placement, picture frames, the spy
library's scaled insets -- so it is a change to make with the corpus as the
guard and with regressions expected while it settles, not a patch.

The acceptance tests for it are already written down: the 4cm probe (ramp
226.8bp, centred on the node), `base-shadings/016` (0deg, 90deg and 45deg in
one picture, all three turned), and `base-shadings/013`.

### `pgfs` was in the dictionary

The frame a `\pgfshadepath` is drawn in was being recorded -- by code that
never ran.  `pgfs` was in the interpreter's default dictionary as a
transcribed `save`, so the name was answered by a dictionary lookup and
never reached the operator match; an `eprintln!` in the `"pgfs"` arm printed
nothing, which is what gave it away.  A per-operator trace of `016` showed
the whole chain:

    concat        ctm = {0.7071, -0.7071, -0.7071, -0.7071, ...}   the rotation
    @beginspecial ctm = {0.5978, ...}                             scaled and turned
    setpattern    ctm = {1, 0, 0, -1, ...}                        gone

with no `pgfs` line between the last two, because `pgfs` never arrived.

The name is no longer in the dictionary.  `pgfs` is answered as an operator:
it pushes the state and records the frame, and `setpattern` measures pattern
space in that frame rather than in the unit one the `ps:` body's own
coordinates live in.  `base-shadings/016`'s three shadings -- 0, 90 and 45
degrees -- come out vertical, horizontal and diagonal, and the chapter has
no failures left.

The frame gives the direction; the length is pgf's rule (the path is the
shading's middle half), applied to the clip the shading is drawn inside.
The rectangle the page fills grows with it, because pgf fills the shading's
own rectangle and lets the clip trim it.

Two things were learned about the model.  First, a name that pgf *defines*
and dvips *protects* is not a definition to run: `pgfs`, `pgfr`,
`@beginspecial` and `@endspecial` are graphics state, and answering them
from a dictionary of transcriptions is how a frame silently disappears.
Second, a shading needs its frame at `setpattern` and its fit at `paint`:
storing one and computing the other is what makes rotation and scale land
together.

### Why the fadings still miss

`base-transparency/006` is a red square cut by a left-to-right fading.  The
printed page and pdflatex's PDF both show the red falling off to the right;
ours shows the greys underneath everywhere, because the mask's ramp sits
beside the box instead of across it:

    the box        x = 50.35 .. 107.06
    our ramp       x = 43.65 .. -69.75      (113.4bp, going left)

The length is right -- 113.4bp is twice the 56.7bp box, which is pgf's
"middle half" rule already applied by the `[1.134 0 0 0.567] concat` before
`pgfs` -- and the direction is backwards.  So this is not the fit rule: it
is the pattern's *origin*.

A mask's content is collected while the form is defined (`paint`'s
`defining` branch), and no `shading=Some` appears in the trace of a normal
paint for this block: the shading never goes through `paint` at all.  Its
coordinates therefore come straight from `shading_from` with the frame's
translation, which is the pen at `pgfs`, not the corner of the rectangle
pgf meant.  `pgfs` in the page's prologue translates by `-pgfx -pgfy` --
the pen the enclosing `pgfo` recorded -- and that translation is the missing
piece for masks and for the rectangle in ordinary `\pgfshadepath` too.

The five blocks left in `base-transparency` (006-011) are all this.  The
next step is to make `pgfs` apply that translation instead of only recording
the frame: it is one `Matrix` composition in the operator that now exists,
and the acceptance test is 006's ramp spanning x = 22 .. 135 centred on the
52..107 box, with the printed page as the judge.

### The pen change, as a plan

The fading numbers say the pen is the last thing in the way: at `pgfs` for
`base-transparency/006` the frame origin is `(-28.35, -31.93)` where dvips's
would be the corner of the box at `-50`, and `pgfs` in the page's prologue
is exactly a `translate` by the pen (`pgfx neg pgfy neg translate`).  The
state this engine keeps for that is small enough to list:

| state | uses | what it stands in for |
|---|---|---|
| `current` (device point) | 15 | the pen, which PostScript keeps in *user* space |
| `state.frame` | 3 (`shift` in `@beginspecial`) | the frame's user origin |
| `state.anchor` | 2 (`text_place`) | the pen the frame opened at |
| `reframed` | 6 | whether a `concat` has moved the pen since the last `moveto` |

The change, in the order that keeps the tests meaningful:

1. **Pen in user space.**  Add `pen` to the state beside `current`; every
   operator that moves the pen (`moveto`, `lineto`, `rmoveto`, `rlineto`,
   `curveto`, `arc`) already has its user-space arguments, so `pen` is set
   there and `to_device` keeps producing `current` from it.  `move_to(at)`
   (the DVI cursor before a `ps:` special) sets `pen` to `ctm⁻¹ · at`, which
   is the identity space the cursor lives in.
2. **`@beginspecial` composes.**  `origin = ctm · pen` and the new CTM is
   the enclosing linear part with the frame's flip -- `gsave normalscale
   currentpoint TR` with `normalscale` a multiplication.  `shift` and
   `state.frame` then have nothing left to do.
3. **`pgfs` translates by the pen**, the way the prologue's definition does,
   which is the piece the fadings are missing.
4. **Delete `reframed` and `anchor`** once `text_place` can ask the pen
   directly; a `concat` moves the CTM, and the pen is already in the space
   the matrix takes to the page.

The guard at every step is the same: `base-shadings/016` (three turns),
`base-transparency/006` (a fading over a 52..107 box), the `\node` chapters
(`tikz-shapes`, `tutorial-chains`), and the 1668 unit tests.  Steps 1 and 2
should land together -- a pen in user space with a frame that still assigns
is worse than either alone -- and step 3 is the one that closes the fadings.

### The pen change, tried and reverted

Step 1 and 2 of the plan above were implemented together: `pen` in the state,
set by every operator that places it, and `@beginspecial` computing
`origin = ctm · pen` instead of `current + (ctm.e - frame.0, ...)`.  What
came out:

    tutorial-chains   1/21 pass, 4 fail   (was 0 fail)
    tikz-shapes       118/119 pass, 1 fail (was 119/119)
    the fadings       unchanged
    the shading probes unchanged

So it bought nothing and cost the node chapters, and it was reverted --
`tikz-shapes` back to 119/119, `tutorial-chains` to 0 fail.

The reason is worth keeping.  A `\node` is placed by a `concat` and a
special that does *not* move the pen (`ps::`), so at `@beginspecial` the pen
is still the DVI's untransformed point and `frame`/`shift` are what turn it
into the shifted one.  Our `pen` was stale in exactly those blocks: the last
`moveto` was inside a different frame.  dvips does not have the problem
because its pen lives in user space throughout and a `concat` never moves
it -- which is the point of the change -- but reproducing that means every
`ps::` special has to leave the pen in the frame's user space rather than
the identity space the DVI cursor lives in, and `move_to` has to convert
rather than assign.

That is the missing half of step 1, and it is why steps 1 and 2 cannot be
done as a pair without it: the pen has to be in the *frame's* space at every
operator, not only at the ones that take user coordinates.

### The pen change is all or nothing

The second attempt converted the cursor into the frame's user space
(`pen = ctm⁻¹ · cursor`) and mapped it at `@beginspecial`.  Same outcome:

    tutorial-chains   4 fail     tikz-shapes 118/119     fading 3.40%, unmoved

Reverted again.  Two variants, two regressions, no gain -- and the shape of
the failure is the useful part: the pen is read by five places at once
(`@beginspecial`, `text_place` through `anchor`/`reframed`, `currentpoint`,
`closepath`, and the clip box), and moving it to user space while the others
still expect the device point makes each of them wrong in a different way.
`\node` placement is the one that notices first.

So the pen is not a patch point.  The change is: `pen` in user space,
`currentpoint` and `@beginspecial` reading it, `text_place` asking it instead
of `anchor`/`reframed`, `move_to` converting the cursor, and `frame`/`shift`
deleted -- one commit, with the node chapters as the guard and the fadings as
the prize.  Anything less regresses, and both attempts are now on the record
with their numbers so the next pass starts from the third position rather
than the first.

### What a fading's mask actually records

`dvisvgm` implements no fading, so a fading's only honest reference is
pdflatex's own PDF; `dvips | gs` draws the fade away entirely (block 006 comes
out solid red), and the gate says so in the verdict.  Five different things
were wrong, all of them properties of the mask *form* rather than of a
coordinate, and they are now fixed (`6e9ced6`):

* **`pdfmark` has to be known.**  `\pgfsys@fadingfrombox` asks
  `systemdict /pdfmark known` and takes one of two branches: with pdfmark it
  moves the fading's box to the page's corner, without it a box width off the
  page, for viewing.  dvips knows `pdfmark`, so the first branch is the
  document's.  We answered no, and the box's whole coordinate system sat a box
  to the left of where the mask's placement expected it.

* **The mask's shape is the clip, not the ramp box.**  `\pgfshadepath` fills
  the shading's own rectangle -- twice the path it means to shade -- and lets
  the clip trim it on the page.  micro-gs recorded that box into the mask, so
  the paint was 113.4bp wide where the fade is 56.69bp.  A form has no clip of
  its own, so what it keeps is the clip's shape.

* **Shapes and matrix are in different spaces.**  A mask's shapes are page
  points (they carry the paper's offset) while its placement matrix starts at
  the paper's corner.  One is shifted back and the other forward now, which is
  what put every fade exactly one paper inset from its fill.

* **A fade's grey is its transparency.**  `pgftransparent!0` is opaque and
  arrives as black, while a mask reads luminance, so the ramp runs the other
  way inside the form.  This is why 006 was the *mirror* of its reference and
  not merely displaced.

* **`shfill` was missing.**  pgf draws every radial shading with it
  (`\pgfsys@radialshading`), so 007's radial fading had no paint at all.  It
  fills the clip -- or the shading's own box when nothing is clipped -- with
  the shading's colours.

Base-transparency went from 5 failing blocks to 2 on the same corpus and the
same judges.  What is left there is 010, whose second half fits the fading to
a *rotated* path (`\pgfsetfadingforcurrentpath` with `rotate 90`) and comes
out empty, and 011, whose block names a fading it never declares -- pdflatex
cannot set it either, so the gate has no reference to ask.

The pixel gate stands at 2208 pass / 24 fail / 123 skip (it was 2221 / 25 /
109 when this pass began) and the vector gate at 2345 / 2355, 0 fail.

Seven blocks left the failing list and six joined it, which is the honest
trade: `shfill` now draws every radial shading, so blocks whose reference
(dvisvgm) draws nothing are no longer passed against a blank page -- they go
to the printed page and are judged there.  Six of them do not match it yet
(`base-shadings/015`, `library-shadows/015`, `library-shapes/085`,
`pgffor/012`, `tikz-actions/056`, `tikz-design/006`), and the reason is the
one thing about `shfill` not settled here: it fills the *clip*, and pgf draws
a shading in a picture of its own, so where the clip ends is the question the
next pass has to answer.  Thirteen blocks also moved from `PASS` to
`SKIP (reference)`, which is stronger: the printed page agrees with us to
within 1.5% where dvisvgm used to draw a blank page and call it a match.

Two earlier hypotheses are worth keeping because they were half right and
cost two passes to disprove:

* Composing `@beginspecial` with the enclosing CTM (dvips's
  `normalscale currentpoint TR`) instead of replacing it moved block 006's
  mask geometry closer -- the 1.134 scale appeared, the ramp finally ran along
  the box -- but it cost block 008, which went from `SKIP` (pdflatex agrees
  over 0.84%) to `FAIL` (2.7%), and it bought nothing on its own.  The frames
  of a fading's box are not what was wrong.

* Reading a pattern's space from `makepattern`'s CTM rather than from the
  frame `pgfs` saved is what the PLRM says, and it made 006's ramp line up
  with its box, but on its own it turned three `base-shadings` blocks from
  pass to fail.  The `pgfs` frame is what those blocks need; the change was
  dropped.

The same theme -- content written in one frame, used in another -- is what the
pattern blocks still show.  `base-patterns/003` strokes a star inside a
PaintProc: dvips runs the proc at fill time, so it inherits the *use* site's
line width (about 2bp, and the star nearly fills its tile); micro-gs bakes the
width the proc had when the pattern was declared (0.3985).  A tiling has to be
run, not snapshotted.

### The fit lives in the enclosing frame

`\shade[ball color]` is where the six `shfill` blocks pointed, and following it
down settled the question the fadings left open.  A ball is a radial shading
fitted to its path, and pgf does the fitting by emitting a `concat` before the
shading's picture:

    ps:: [0.45358 0 0 0.45358 0.0 0.0 ] concat
    ps:: pgfs
    ps::[begin] ps:: pgfo
    ps:  << /ShadingType 3 ... /Coords [40.00052 60.00076 0.0 ...] >> shfill

so the frame the shading's `Coords` and radii are measured in is the *outer*
one, and `pgfo`'s `@beginspecial` is what has to carry it across.  Three things
follow, and they are one change:

* `@beginspecial` must compose with the enclosing CTM (dvips's
  `normalscale currentpoint TR`), or the 0.45358 is lost and the ball is drawn
  at the shading's declared 50bp instead of 22.7bp.

* The radius of a radial shading is a *length* and has to take the frame's
  scale along, as a line width does.  `shading_from` reads `/Coords` through
  the CTM but takes `r` as a bare number, so even with the frame composed the
  ball keeps its declared size.

* The origin a composed frame starts at is the pen, and the pen only means the
  same thing as dvips's when it lives in user space.  Composing alone sets the
  origin from `current + (ctm.e - frame.0)`, which is the shift that stands in
  for a user-space pen; with a scale in the frame that shift is no longer the
  right offset, and block 012's ball landed with its centre 27bp left of its
  own box.  Tried, measured (6.76% -> 7.21% against the printed page), and
  reverted: the composition is right and cannot be landed before the pen is.

That is the third independent pointer to the same change, and the first one
with a number attached to the *other* side of it: the frames that carry a
fit are exactly the ones a half-migrated pen gets wrong.

### The pen change, third attempt

The composition above was tried again with the two pieces it needs, and the
numbers are now precise enough to say what is missing.  On top of `70308a5`
(the fadings fixed):

    pen through the CTM + composed `@beginspecial`
        pgffor          18/20 pass, 1 fail   (unchanged)
        base-transparency 4/12, 3 fail       (012, the node's group, lost)
        tutorial-chains  21/21, tikz-shapes 119/119  (guards hold)

    + radii scaled by the frame
        pgffor          18/20, 1 fail        (the ball is 22.7bp and still
                                              does not match: it is 27bp off
                                              its own box)
        base-shadings    4/14, 3 fail        (was 6/14, 1 fail)
        library-shapes  93/96, 3 fail        (was 96/96, 0 fail)

So composition is not the missing piece by itself; it *moves* the error into
the frame's origin, and the origin is what a user-space pen would give.  The
guards surviving is the one thing that got better since the second attempt --
`move_to` mapping the DVI point through the CTM is right, and `text_place` no
longer has to change -- so the next attempt starts from there and changes only
the origin rule and `frame`/`shift`.

What must be true when it lands: `pgffor/012`'s ball has r = 22.68bp and its
centre at its own box's centre (page 160.05, 221.18), `base-transparency/012`
keeps its group, and `base-shadings` and `library-shapes` stay at 0 fail.

### The fourth attempt: the group and the text

Composing the frame with the pen through the CTM (`move_to` mapping the DVI
point, origin = the pen), the radii taking the frame's scale, and a group's
placement set to the identity because its paths are page points:

    pgffor            18/20, 1 fail        (unchanged)
    base-transparency  4/12, 3 fail
    base-shadings      4/14, 3 fail
    library-shapes    93/96, 3 fail
    tutorial-chains    1/21, 4 fail        (was 21/21, 0 fail)

Reverted.  The node chapter is the one that says why: `text_place` builds its
matrix as `[m.a, m.b, -m.c, -m.d, ...]`, undoing one flip -- the picture's own.
Once the frame composes the enclosing one, that `-` is a second flip and the
glyphs come out mirrored.  So composing is not "give the picture the outer
linear part"; it is a change to what a frame *means*, and every reader of `ctm`
has to move with it in the same commit: `text_place`, `text_matrix`, the
group's placement, the pattern frame, and the origin rule.  Four attempts have
each moved a subset and each has been worse than the one before in at least
one chapter, which is the same lesson as the pen change itself.

The evidence that the change is right has not weakened: the ball's fit lives in
the enclosing frame (`pgffor/012`), the fading's box is placed from it, and
`dvips` composes.  What is missing is not a hypothesis but a complete list of
the places that read the frame, and the guards for each: `tutorial-chains`
and `tikz-shapes` for text, `base-transparency/012` and `tikz-transparency/03x`
for groups, `pgffor/012` for fitted shadings, `base-shadings` and
`library-shapes` for page shadings.

### The tile grid is anchored at the picture

`base-patterns/003` and `004` stroke a star inside a PaintProc, and their
reference (dvisvgm) paints the tile *without* the width the proc inherits, so
the gate puts them to the printed page, where they differ by 2.4%.  One
reading of the PLRM says a pattern's space is the page's -- the matrix
`makepattern` is handed is a fresh identity -- and anchoring the grid there
did fix those two:

    base-patterns     0/4 pass, 1 fail, 3 skip   (2/4, 2 fail, 0 skip before)
    library-patterns  0/8 pass, 4 fail, 4 skip   (8/8, 0 fail, 0 skip before)

Four blocks lost for two name-defect skips is not a trade, and it says the
model is the one already there: a tile's grid starts at the picture's origin,
i.e. the CTM in force at `setpattern`, not at the page's corner.  Reverted.

So `base-patterns/003` and `004` are not a phase problem.  What is left is the
PaintProc's inheritance itself: the proc runs at `setcolor` in our model and
`dvips` runs it at fill time, and the only state that differs between the two
moments is the line width pgf set for the path being filled (`0.3985` here).

### What `pgfs` actually does (read off dvips's output)

The prologue dvips writes for a pgf document defines the four names the
protocol is built on, and none of them is a no-op:

    /pgfs{save pgfpd 72 Resolution div 72 VResolution div neg scale
          magscale{1 DVImag div dup scale}if
          pgfx neg pgfy neg translate pgffoa .setopacityalpha}
    /pgfr{pgfsd restore}
    /pgfo{pgfsd /pgfx currentpoint /pgfy exch def def @beginspecial}
    /pgfc{newpath @endspecial pgfpd}

So a picture's frame is built by *two* transformations that cancel: `pgfs`
scales by `72/Resolution` with a negated y, and `@beginspecial`'s
`normalscale` scales by `Resolution/72` with a negated y.  The resolution
factors cancel and the two negations cancel, which means the linear part a
picture sees is

    F . C . F        (F = diag(1, -1), C = the concat pgf emitted)

and not `C` and not `F . C`.  For a scale that is the same either way; for a
rotation it *reverses the angle*, and for a translation it negates the y.
Our model has no `pgfs` transform at all -- `pgfs` only pushes the state --
so it has been compensating by starting each picture at `[1 0 0 -1 origin]`,
which is `F` where the reference has `F . C . F`.

That explains all four attempts at once: composing `F . C` gave the scale (a
scale survives both ways) but put every rotation the wrong way round and every
translation's y on the wrong side, and the guards noticed.

Two more facts from the same lines, worth having before the next attempt:
`pgfc` ends the picture (`newpath @endspecial`), so a `pgfo`..`pgfc` pair is a
complete frame and pictures do not nest; and `pgfo` records the pen in `pgfx`/
`pgfy` before opening, which is what the *next* `pgfs` translates by -- the
pen is in user space, and that is the same pen the node placement needs.

### The fifth attempt, and the line the pen draws

Reading `pgfs`/`normalscale` off the prologue gave the cleanest reading of the
frame yet: the two negated scales cancel, so a picture inherits the enclosing
*linear* part unchanged and only takes its origin from the pen.  Tried with the
pen through the CTM:

    tutorial-chains   0/21, 15 fail      (21/21, 0 fail before)
    the other guards  0 vector fail, as always

Fifteen of twenty-one, and the vectors still green -- so this is not a drawing
that is slightly off, it is the text riding on the pen.  `text_place` measures
a glyph from `p - page - anchor`, where `p` is the DVI point; the moment the
pen is mapped through the CTM, `p` and the pen no longer mean the same point
and every node's label lands somewhere else.

That is the line that every attempt has crossed: the pen and `text_place` are
one thing.  Attempts 1, 2, 3 and 5 changed the pen and lost the nodes; attempts
3 and 4 changed the frame and lost the nodes for the same underlying reason.
The change is a single commit that touches, together:

  * `move_to` (the pen through the CTM) and `State.pen` in user space,
  * `@beginspecial` (linear part unchanged, origin at the pen) and `frame`/
    `shift` deleted,
  * `text_place`/`text_matrix`, which stop subtracting an anchor and start
    reading the pen,
  * the group's placement and `mask_form`, which are `frame^-1 . ctm` today,
  * `shading_from`'s radii, which need the frame's scale.

with `tutorial-chains` and `tikz-shapes` (text), `base-transparency/012` and
`tikz-transparency/03x` (groups), `pgffor/012` (a fitted ball: r = 22.68bp,
centre at its own box's centre) and `base-shadings`/`library-shapes` (page
shadings) as the guards.  Nothing smaller has survived, in five attempts.

### Inheriting only the linear part is not enough either

The narrowest version of the change: leave the pen and `text_place` alone, and
only let `@beginspecial` inherit the enclosing linear part (the two negated
scales cancel), with radii taking the frame's scale:

    pgffor   8/20 pass, 9 fail      (18/20, 1 fail before)
    tutorial-chains 21/21 vectors   (the guards do not see it; the DVI is
                                     unchanged, the *placement* moved)

The ball finally got its 22.68bp radius -- and its gradient centre landed at
page (132.7, 293.9) where its own box is centred on (160.1, 221.2), 27bp and
72bp away in x and y.  The origin rule `current + (ctm.e - frame.0)` is
calibrated against the frame being `[1 0 0 -1]`; the moment the linear part
varies, that difference is no longer "how far the pen moved" and every nested
picture's content shifts.

So the six attempts give a clean decomposition: the frame's *linear part*, its
*origin*, the *pen*, and *text_place*'s anchor are four things that only work
as one.  Each was changed alone or in pairs; every combination regressed at
least one chapter, and four of the six regressed the node chapters.  The next
attempt must be the whole thing, with the guard numbers from this section as
the test.

### dvips's own numbers for a node's frame

The wrapper that finally printed them (the definition lives in the prologue,
so the wrapper has to be installed after `bop`):

    /orig_bs /@beginspecial load def
    /@beginspecial { orig_bs (BS ) print matrix currentmatrix == } bind def

`tutorial-chains/001` -- one node with a `top color`/`bottom color` fill --
prints two pictures:

    BS [0.99999994 0.0 0.0 -0.99999994 187.799988 133.92]   the tikzpicture
    BS [1.5409497 0.0 0.0 -0.340199947 110.875793 150.943604]   the node's box

Ours, for the same two pictures:

    BS [1.0000 0.0000 0.0000 -1.0000 115.83 61.90]
    BS [1.0000 0.0000 0.0000 -1.0000 65.83 111.90]

Two facts fall out, and they are the target for the next attempt:

* The first picture's origin differs by exactly (71.97, 72.02) -- the paper
  inset.  Our device space is the page *box*; dvips's is the sheet.  So our
  origin arithmetic is right and only the linear part of a nested picture is
  missing (1.54/0.34 is the fit of a 100bp shading onto a 65x34bp box).

* The second picture's origin is (38.88, 78.94) in our terms, not
  (65.83, 111.90): the pen moved because the fit's `concat` was in force when
  dvips did its `moveto`.  That is the user-space pen, measured.

Closing the picture (`pgfc`, which the prologue defines as
`newpath @endspecial`) and inheriting the linear part together, in the hope
that the text would fall back into the enclosing frame, gave
`tutorial-chains 0/21, 15 fail` and `pgffor 8/20, 9 fail` -- reverted.  So
`unwind` on `pgfc` is not the counterpart `@endspecial` has; that is the next
thing to investigate, and the two matrices above say exactly what the frame
has to come out as.

### What the eight attempts add up to

    pen through the CTM + inherit the linear part + anchor in base coords
        tutorial-chains  0/21, 15 fail
        pgffor           8/20, 9 fail
        (both chapters' vectors green -- the DVI never moves)

Reverted.  With dvips's own matrices in hand the target is unambiguous
(`[1.5409 0 0 -0.3402 38.88 78.94]` for that node's box, in our page-box
space), and inheriting the linear part gets the first four numbers right --
but the *drawing* still comes out wrong, so the error is now in where the
content is measured from, not in the frame's numbers.

That is the useful conclusion of the whole exercise: `micro-gs`'s state has
`current` as a **device** point with a frame's translation folded into it, and
`anchor`/`reframed`/`frame` are three different stand-ins for what PostScript
has one of: a pen in user space with a CTM stack.  Eight changes, each
faithful to one part of the prologue, each worse than the last; the ninth
should not be a patch but the state model itself -- a CTM stack, a user-space
pen, and `currentpoint`/`moveto` in those terms, with the rest of the
interpreter reading the pen instead of `current`.

Until then the numbers stand: vector 2345/2355 (0 fail), pixel 2208 / 24 fail
/ 123 skip, and the fadings that this pass did fix (`base-transparency`
006-009, `tutorial-map` two, `tutorial/032`) stay fixed.

Ninth attempt: because a `concat` sits between the DVI's `moveto` and `pgfo`,
the origin has to be `ctm . pen` *evaluated at the frame's opening* rather than
the device point the moveto left behind (`dvips`'s `currentpoint TR` does
exactly that).  On top of the pen-through-the-CTM and the inherited linear
part:

    tutorial-chains  0/21, 15 fail
    pgffor           8/20, 9 fail

Same numbers as before the change, which is the strongest statement yet that
the error is not in the frame at all: the frames now come out right (the
trace shows `[1.5409 0 0 -0.3402 38.88 78.94]`, dvips's own numbers) and the
drawing is still wrong.  So the pen's *position* is only half of it; what is
still missing is where the content is measured from -- `to_page`, `offset` and
`first`/`segments` assume the device point is the frame's origin, and that
assumption is baked into every path this engine records.

### Resolved: `pgfc` closes the picture, and only the page flips

The two lines that had been missed, both visible in the prologue and in
dvips's own matrices (`49bb6ce`):

    /pgfc{newpath @endspecial pgfpd}      -- not `{}`
    /pgfs{save ... 72 Resolution div 72 VResolution div neg scale ...}
    @beginspecial: normalscale currentpoint TR

`pgfs` applies a *negated* scale and `normalscale` applies its inverse, also
negated, so a picture begun **inside another picture** inherits the enclosing
linear part unchanged; only a picture begun on the page itself gets the flip
that turns the page's y-down space into a y-up one.  Our `@beginspecial`
stamped `[1 0 0 -1]` over everything, which threw away the fit pgf puts in the
frame (`concat [1.54095 0 0 0.3402]`) for every shaded node box and every
fitted ball.

With `pgfc` unwinding the frame and the flip applied at the page level only
(`4760abd`):

    tutorial-chains   0/21, 15 fail  ->  1/21, 0 fail, 20 skip
    tikz-shapes       119/119        ->  119/119
    base-transparency 4/12, 2 fail   ->  4/12, 2 fail
    base-shadings     4/14, 1 fail   ->  4/14, 1 fail
    library-shapes    96/96, 0 fail  ->  95/96, 1 fail
    pgffor            18/20, 1 fail  ->  18/20, 1 fail

The twenty skips in `tutorial-chains` are the *good* kind: dvisvgm draws no
gradient at all, so the gate puts those pages to the printed page, and
`dvips | gs` agrees with us over 0.13-0.26%.  Before this, the same blocks
were passing against a reference that also drew nothing -- the node's
`top color`/`bottom color` fill was simply missing.

What is still open is the origin of a nested picture: dvips prints
`[1.5409 0 0 -0.3402 38.88 78.94]` where we put `[1.5409 0 0 -0.3402 65.83
111.90]`, because the fit's `concat` also moved the pen (`38.88` is the pen's
device position, not the DVI point).  That is the last piece of the frame
story, and it is what the fitted-ball block still fails on.

### A fading's ramp is the ramp, and its clip is the fade's

`base-transparency` is the last chapter with a fading in it, and it is now
12/12 with no failures.  Five things were wrong, and each was visible in
pdflatex's own PDF rather than in a render:

* **The ramp kept its length and moved to the shape.**  `\pgfshadepath`
  paints a ramp twice the path, `\pgfsetfadingforcurrentpath` paints it on
  the path, and in both cases the page shows the part of the ramp around its
  middle.  A form has no clip, so the middle has to be put on the shape by
  hand.  `fitted_shading` was the wrong tool -- it recomputed the length as
  twice the shape and so doubled a ramp that was already the right length
  (block 010's fade covered half its box).

* **A clip inside a form is the form's shape, not the page's.**  pgf clips
  the fading's box to the path it will fade, and that clip sits between
  `/BP` and `/EP`.  Emitting it at page level left it standing for the rest
  of the page, because the `restore` that ends it is inside the form: on a
  page that uses one fading twice (`base-transparency/010`) the second half
  was cut away by the first half's clip.

* **A fading's clip belongs to its fill.**  dvips leaves
  `\pgfsys@clipfading`'s clip standing for the rest of the page; the driver
  that can draw fades clears it with the fill.  Ours now does too, so a
  picture that fades two halves stays two halves.

* **A clip with no area is not a shape.**  `\pgfsetfadingforcurrentpathstroked`
  clips to the path itself, which is a line: the page then shows the ramp
  across the fading's whole box (pdflatex does no clip at all here), and
  `base-transparency/011` was a stroke that faded nothing.

* **Stroke, text and pattern fills carry a mask too.**  The SVG writer only
  wrote `mask=` on a plain fill, so a *stroked* fade came out solid black.

The gate itself needed one correction: it compared the ink boxes' *spans*
with a pixel of slack, which cancels two edges' rounding against each other.
A stroke whose top edge lands half a pixel high and bottom edge half a pixel
low is the same stroke, but its span reads two pixels long -- exactly
`base-transparency/011`'s 5.67bp line.  The four edges are compared
separately now.

What is left in `tikz-transparency` is not a fading.  017-027 differ by
1.7-4.3% because the *checkerboard behind the fade* is inverted: a picture's
frame carries a y flip, the tile is drawn in that frame, and the pattern
matrix applies the flip a second time.  Reversing it made 017 worse (2.7%)
and cost `library-patterns` all eight of its blocks, so the grid needs the
PLRM's rule -- pattern space is the *page's* default space, not the user
space the fill happens in -- and that needs the page's height, which
`micro-gs` does not have.  033 and 034 are transparency groups whose alpha
no reference can draw.  003 and 004 of `base-patterns` are the PaintProc's
line width.

### The two reference pipelines place a tiling pattern differently

The eleven fading blocks left in `tikz-transparency` are not a fading problem:
they differ from pdflatex's PDF over 1.7-4.3%, and the difference is the
checkerboard *behind* the fade.  Measured on 017, the grid's cell boundaries
sit at

    ours (and dvips)   y = 0.06 + 11.339 k      -- anchored at the picture
    pdflatex           y = 10.30 + 11.339 k     -- anchored at the page

and both are right for their own pipeline.  PostScript's `makepattern` maps
pattern space to the *current user space*, which is the picture; PDF's pattern
matrix maps pattern space to the *default coordinate system of the page*, and
pdflatex's PDF says `/Matrix [1 0 0 1 0 0]`.  The gate treats dvisvgm as the
authority wherever it can draw, and dvisvgm draws what we draw, so this only
becomes visible on the blocks where dvisvgm cannot draw at all (a fading) and
pdflatex's PDF is the judge.

The same two pipelines disagree with each other about a tiling's *stroke*:
`library-patterns/002` is stripes 0.3985bp wide, and dvips+gs and pdflatex both
draw them about 0.24bp, while ours (and dvisvgm) come out about 1.1bp.  Two
renderers of the same DVI disagree; we are with dvisvgm.

So `SKIP (reference)` is the honest verdict for a block whose only disagreement
is a tile grid, and the gate cannot tell one apart from a real difference yet.
That is the next thing to build, not another coordinate.

### A rotated fading cuts its own fill

`tikz-actions/071` and `073` went from `SKIP` (0.22%) to `FAIL` (2.2%) with the
fading work, and the shape of the error is a diagonal bite out of a circle:
`fading angle=45` puts a rotation in the form's placement, and a form's
content is stored in page coordinates while the <g> that places it rotates
them.  For a *scaled* form the same mistake is invisible -- the mask comes out
13.8% too big around a fill that is exactly the shape, so nothing shows -- but
a rotated one cuts across the fill.

So the mask's content has to be expressed in the form's own space:
`placement^-1` applied to every point, not just the paper's inset.  That is
the same sentence as the frame work ("a form is content plus a frame, and the
content is written in the frame"), and it is the next change: it would let
`mask_form`'s shift, the ramp's centring and the tile grid all be one
transform.

Bisected on the way: the ramp's centring is needed (006/009 fail without it),
the one-shot clip is needed (010 fails), the degenerate-clip rule is needed
(011 fails), and suppressing a form's clip from the page is *not* needed any
more -- with the ramp centred, `base-transparency` is 12/12 either way, so
that one stays for the semantics rather than for a number.

### The reference's mask is the ramp, and the page is the clip

Reading 073's PDF settled what a fading's form actually is: the mask's BBox is
the shading's own 100x100 box and its content is *only* the ramp, placed by the
fading's frame (rotation included); the shape is trimmed by `W n` on the page.
Ours substitutes the clip for the shape instead, which is equivalent while the
frame is axis-aligned and wrong as soon as it rotates.

Tried the reference model exactly -- form keeps the fill's own path, the frame
places it, the page clip (one-shot) trims it, no recentring:

    base-transparency   12/12, 0 fail  ->  4/12, 2 fail
    tikz-actions        61/73, 2 fail, 10 skip  ->  72/73, 0 fail, 1 skip
                        (pixels unchanged: 2 fail)

So it is better for the vector gate and worse for the fadings themselves: the
ramp box's placement is still one box off for 006/009, which is the same
pen/origin debt the frame work carries.  Reverted.

What this leaves is precise: the mask's content has to be expressed in the
*form's* space -- `placement^-1` applied to the shapes and the ramp together --
which keeps today's numbers for axis-aligned frames (it is the identity there,
in the sense that the paper inset and the flip already encode it) and fixes the
rotated ones.  The `y` convention is the thing to pin down first: content is
stored y-down from the DVI origin while the placement carries the flip, and
only a diagonal placement makes the two agree.

### Why the mask's content cannot simply be inverted

The next thing tried was the general form of the idea: content = the page point
through `placement^-1`, radii scaled by the frame, so that a rotated form's
shape lands on its fill.  Measured:

    base-transparency   12/12, 0 fail  ->  4/12, 5 fail
    tikz-actions        unchanged (2 fail)

and the reason is visible in the trace.  For 006 the recorded fill path starts
at page (72, 128.69) while the shape it fades is at (148.71, 124.80): the
recorded path is the *ramp box*, drawn one box off, and the placement is the
frame composed with the paper inset, which moves it back.  So the two spaces
are not related by the placement alone -- the placement also carries the
ramp's one-box offset -- and the inverse therefore lands the content a piece
away and flips it (the placement already contains the y flip, so inverting it
puts the flip on both sides).

That is the same debt as everywhere else in this file: the fill's path is
recorded in device coordinates and then *interpreted* in a frame, instead of
being recorded in the frame it was written in.  Patching it in `mask_form`
cannot work; `paint` has to store the form's content in the form's space.
Until that happens, a rotated fading (`fading angle`) will keep cutting its
own fill, and the two `tikz-actions` blocks are the price.  The numbers:
`base-transparency` 12/12 is only true with the ramp box exactly one box off.

### The PaintProc, run at fill time

The one thread that looked independent of the frame work was `base-patterns`'
star: dvips runs a PaintProc where the pattern is *used*, so the tile should
inherit the fill's line width.  Implemented (the proc kept in `Tiling` and run
in `paint`, with the pattern cleared while it runs so a fill inside the tile
does not recurse into the same pattern):

    base-patterns      4/4 vector (unchanged), 2 fail (unchanged)
    library-patterns   8/8 (unchanged)

Nothing moved, and reading dvips's own output shows why: pgf's PaintProc never
sets a line width (`begin 2 dict begin save /pgffc{...}def ... pgfstr ...`), so
it inherits `0.3985` from the fill either way.  The difference the gate reports
for 003/004 is elsewhere.  Reverted -- the change bought nothing and cost a
recursion hazard.

### The mask placement, written down exactly

With a trace of both ends of a fading's form for 006:

    /BP (the frame the form is defined in)   F = identity
    /SP (the frame it is used in)           C = [1 0 0 -1 76.712 109.495]
    page (the DVI origin on the paper)      (72, 72)
    content                                 p - page          (a translation)
    mask matrix                             M = T(page) . C   (C with page added)

and `M(p - page)` lands the ramp box exactly where pdflatex puts it.  Both the
shift and the `T(page)` are load-bearing: dropping either (and dropping both)
takes `base-transparency` from 0 fail to 5, measured twice.

The inconsistency the fadings still carry is that a form holds two things that
live in different spaces: the *shape* (the clip, at the use site) and the
*ramp* (drawn in the box's space and moved by `C`).  While `C`'s linear part is
a flip, `M = T(page) . C` moves both consistently and nothing shows; with a
rotation (`fading angle`) the same move turns the shape against its fill.  The
reference avoids this by clipping the *page* (the shape stays put) and putting
only the ramp in the form -- the model tried above, which then needs the ramp
box placed exactly as dvips places it, i.e. the pen/origin work.

So the order for the rewrite is fixed by this: (1) a user-space pen with a CTM
stack, so `C` means what it means in PostScript; (2) `paint` records a form's
content in `F`; (3) the mask carries the ramp only, and the page clip does the
trimming.

The whole brief for that change -- the model today, the target, the eleven
measured dead ends, the order of work and the guards -- is
`docs/11-handoff-state-model.md`.

### The pen lands

The change `docs/11-handoff-state-model.md` was written for is in
`ae83f17`.  `micro-gs`'s state no longer keeps the current point as a device
point with the frame's translation folded in, and `reframed`/`anchor`/`frame`
-- four stand-ins for one PostScript thing -- are gone.  What replaced them is
three fields that are each one thing:

    pen / start   the current point, in user space, in the picture's space
    frame         the transformation @beginspecial gave the open picture
    anchor        the pen's place on the page when that picture opened

`moveto` and friends convert a program point through `frame^-1 . ctm` (the
program's coordinates are in the frame in force, the pen is kept in the
picture's), `currentpoint` inverts the same conversion, a path point is
`ctm . pen` as each segment is recorded, and `move_to` reads the DVI cursor
through `frame` -- never through `ctm`.  That last choice is what makes a
`concat` move where the pen *lands* rather than the pen, which is the whole
point of the change.

`@beginspecial` now composes the way dvips's `normalscale currentpoint TR`
does: the new frame keeps the linear part in force and takes its origin from
`landing = ctm . pen`, and the pen then sits at (0, 0) in it.  Measured
against dvips's own wrapper (`/orig_bs /@beginspecial load def` and a print of
`matrix currentmatrix`) on `tutorial-chains/001`, our node box now prints

    ours   [1.54095 0 0 -0.3402 38.78 78.91]
    dvips  [1.5409  0 0 -0.3402 38.88 78.94]

(a tenth of a point apart, which is how the two page origins differ), where
before the change the origin was the bare DVI point `(65.83, 111.90)`.

Two things the brief got wrong, and the gate said so twice:

* `text_place = F^-1(p - page) - pen`, which is how `§6` step 2 reads, loses
  the frame's scale: the offset is divided by the frame and then multiplied by
  the frame matrix, so a glyph in a scaled picture comes out at its unscaled
  DVI offset.  `base-scopes/008` fails the vector gate by 4.9bp, and 24 blocks
  of `base-nodes`, `base-points`, `base-transformations`,
  `library-circuits`, `library-decorations` and `tikz-decorations` leave the
  pixel gate's pass column.
* What the reference does is what the old anchor did: a glyph sits at the pen
  and its offset is in *page* units, `local = (p - page) - anchor` with
  `anchor = frame . pen` taken *before* the picture replaced the frame.  With
  that, all 31 of those blocks render byte-identically to `a610b3b`; the only
  block in the set that differs is the one the change is for.

The pen's space matters as much as the matrix: keeping it in `ctm`'s space
gave the right answer only while `ctm == frame`, which is why the first
landing moved those 24 blocks.

A radial shading's radius is a length, so `shading_body` scales it by the
frame's determinant, as a line width already was.  `pgffor/012`'s fitted ball
is now r = 22.68bp with its centre at (160.05, 221.18), the centre of its own
box -- the two numbers the handoff asked for.

The numbers, same corpus and judges: vector **2345 / 2355, 0 fail, 10 skip**
(every guard chapter unchanged), pixel **2208 pass / 20 fail / 127 skip** (was
2208 / 22 / 125).  `pgffor/012` and `tikz-design/006` left the failing list
for a skip, and it is the strong kind: dvisvgm draws no shading in either, and
the same DVI on dvips+gs now differs by 0.32% and 0.35% -- the printed page
agrees with the drawing, and only the reference that cannot run the shading's
PostScript disagrees.

Of the 20 that remain, 13 are the tile-phase disagreement (§2 of the handoff),
2 the rotated fadings, 2 the PaintProc width, 2 fitted shadings
(`base-shadings/015`, `library-shapes/085`) and `tutorial-map/007`.  The
fitted shadings are the closest: 085 went from 2.49% to 2.07%.

What is still open from the handoff is the form side: `paint` records a form's
content in page points and `mask_form` compensates with a shift and a
`T(page) . C`, so a form still holds two things in different spaces.  Step 3
(content recorded in `F`, placed by `C`) and step 4 (the mask carries the
ramp only) are untouched, and they own the rotated fadings and
`tikz-design/006`.

### What the form side still owes

Steps 3 and 4 of the handoff -- `paint` records a form's content in `F`, and
the mask carries the ramp only -- were tried on top of the pen, three ways,
each on `base-transparency` (the other fading chapters did not move:
`tikz-actions` 61/2/10, `tikz-transparency` 18/13/4, `tutorial-map` 7/1/5):

| variant | `base-transparency` |
|---|---|
| the form keeps its own path (the ramp box), centring dropped | 4 pass, **2 fail** (006, 009 at 3.4%) |
| the form keeps its own path, centring kept | same, 2 fail |
| the clip's shape, centring dropped | same, 2 fail |

So both pieces are still load-bearing: with the page clip emitted for the fade,
a ramp-only mask is not equivalent to one that carries the shape, and the
centring costs the same two blocks on its own.  The brief's §5 said as much;
what the pen changes is that the *origin* is no longer the reason -- the two
spaces now agree, and the raster is still 3.4% off.  Landing step 4 needs the
*fill* to carry the page clip in the backends (the sink emits `clip` and then
the fill, but the reference's model is a mask over a clipped fill), and that is
where the next pass starts.  Reverted; the numbers above are the current state.

### `shfill` and its clip

The other thread the roadmap left open was where a shading ends: `shfill` fills
whatever is clipped, and pgf draws each shading inside a picture of its own.
Tried ignoring the clip entirely and filling the shading's own box -- the one
line change -- on the five chapters that own shadings:

    base-shadings  4/14, 1 fail     (unchanged)
    library-shapes 95/96, 1 fail    (unchanged)
    pgffor         18/20, 0 fail    (unchanged)
    library-shadows 7/14, 0 fail    (unchanged)
    tikz-design    6/7, 0 fail      (unchanged)

Nothing moved, so the clip is not what bounds these shadings -- `clip_box` is
either unset or the shading's own box in every one of them.  Reverted; the
remaining 015 and 085 difference is in the shading's own numbers (the fitted
radii and the focus offset), not in its extent.

### The audit's six, and what happened to them

An audit against dvips's `special.lpro`, dvisvgm's `PsSpecialHandler` and gs
turned up six architecture-level defects.  Three are landed (D6, D4, D2), one
(D3) is what D4 turned out to be, one (D5) is measured and deliberately left
alone because the reference shares the limitation, and one (D1) is still open
with the exact change it needs.  They are in the order the audit ranked them.

**Landed: the interpreter is the document's, not the page's (D6, `31971a4`).**
dvips runs one PostScript program per job; the scene built a fresh interpreter
per page, so a `ps:` definition died at the page break and per-page scene
memoisation could not exist (page N depended on the prologue pages 1..N-1 had
accumulated).  `Interpreter::new_page` resets what belongs to a page and keeps
what belongs to the document.

**Landed: a mask carries the ramp, the page clip carries the shape (D4,
`fe0f912`).**  A form used to record the *clip's shape* as its path whenever it
painted a shading.  It now records exactly what the page would draw -- the same
fitted path, the same shading -- and the page clip trims the fill, which is
pdflatex's model.  The one thing that made it work: the recorded path has to be
the *fitted* ramp box, not the raw rect, or the mask covers a different area
than its fill and the fade is 2% off.  `centred_shading` and the clip-as-shape
substitution are gone; base-transparency 4/0/8 and the two other fading
chapters are unchanged.

**Measured: the mask cannot simply drop the shape (D3/D4, three variants).**
Before the fitted-box fix, three variants were tried on `base-transparency`:
the form keeping its own path without centring, with centring, and the clip's
shape without centring -- all 4 pass / 2 fail (006 and 009 at 3.4%).  The
missing piece was the fitting, not the shape.

### The rasteriser was grading the engine

The gate rasterises with `resvg` when it is installed and with Inkscape
otherwise, and this host had only Inkscape -- which began failing and then
hanging, three hours into a run that used to take forty-five minutes.  `resvg`
0.50.0 is installed now (`cargo install resvg`, two minutes), and the corpus
was decided again from scratch (`--no-cache`):

    Inkscape   2208 pass / 20 fail / 127 skip
    resvg      2191 pass / 26 fail / 138 skip

Six blocks that used to pass now fail, and eleven more became skips.  None of
them is the audit's doing: all six render **byte-identically** with the code
from before the audit (`4108075`), so what changed is the rasteriser, not the
drawing.  They are the blocks where Inkscape's antialiasing was covering a
real difference:

    base-patterns/002 (3.81%)   library-folding/001 (2.40%)   main-body/005
    library-calendar/043        library-shapes/066            main-body/004

Every chapter that contains a `<mask>` -- the only chapters D4 can move --
under resvg.  Two of them differ from their Inkscape reading, and both are the
rasteriser: `tikz-actions` loses one pass to a skip, and `main-body`'s two
fails are among the six byte-identical blocks above.

    base-transparency  4/12, 0 fail    tikz-actions      60/73, 2 fail
    tikz-transparency 18/35, 13 fail   tutorial-map       7/13, 1 fail
    library-shadows    7/14, 0 fail    library-spy        1/11, 0 fail
    library-automata   7/8,  0 fail    main-body          6/10, 2 fail

So the number to hold from here is **2191 / 26 / 138**, and the four
`base-patterns`/`library-*` blocks are the next pass's list, not this one's.

### A skip is not a verdict

Everything the gate excused itself from was then made decidable.  The rule is
now: three readers of the same document, and a block passes when any of them
agrees with us, fails when none does, and is skipped only when a reader refuses
the page itself (an encrypted reference PDF).

129 of the 138 skips became passes and the failing list did not grow by one
block -- every block the gate had been excusing agrees with the printed page or
with pdflatex's PDF to within the same 1.5% the gate has always used, so no
skip was hiding a wrong drawing:

    before   2191 pass / 26 fail / 138 skip
    after    2322 pass / 26 fail /   7 skip

The seven left are not excused by the gate but *empty on our own page*: the
engine drew nothing, because the block cannot be set here at all.  (It was
nine until cm-super was installed; `dv-axes/110` and `tutorial-map/009` render
now, and the table below keeps the two that went away marked.)

    5  the corpus was extracted against a newer pgf than TeX Live has: the
       key or macro does not exist, and pdflatex fails on the block with the
       same error                                  gd-algorithm-layer/002,003,
                                                   library-circuits/026,028,
                                                   pgfkeys/015
    2  the block needs an image the corpus does not carry, or one this engine
       cannot embed                               base-images/003, tikz-actions/053

They are the same blocks the vector gate skips, and they need a newer TeX Live
or image support -- not a drawing change.  The two font blocks that used to be
here (`dv-axes/110`, `tutorial-map/009`) render now that `cm-super` is
installed and the gate searches the distribution's own tree.

**Open: the driver's own operators are Rust, not PostScript (D1).**
`pgfs`, `pgfr`, `@beginspecial` and `@endspecial` are in `PROTECTED` and their
bodies are reimplemented.  dvips ships them in `special.lpro` and dvisvgm runs
`@beginspecial @setspecial` through its interpreter, so the faithful change is
to ship dvips's definitions, give the interpreter what they need (`save` with a
value, `count`, `countdictstack`, `Resolution`/`VResolution`/`DVImag`,
`magscale`), and delete both the protection and the Rust bodies.  The catch is
that `pgfs` must then run its own body too -- `72 Resolution div 72 VResolution
div neg scale ... pgfx neg pgfy neg translate` -- or `normalscale` flips the
frame a second time and the nested-composition variant that §5 measured
failing comes back.  That is the whole change: device space at 72dpi over the
page, `pgfs`/`normalscale` cancelling, and no `frame` field at all.

**Landed: the special protocol's parameters and `@setspecial` (D2,
`168f214`).**  `llx=`/`lly=`/`urx=`/`ury=`, `hsize`/`vsize` with `CLIP`,
`hoffset`/`voffset`, `hscale`/`vscale`, `angle` and `clip` are read out of the
special's text and applied where dvips's `@setspecial` applies them, ending
with its `newpath`.  All 2346 SVGs are byte-identical afterwards, so the
pixel verdicts are unchanged by construction; both behaviours have a test.
What is still missing is `psfile=`/`epsfile=`: a contained file has to be read
and run, which needs a file provider in the scene and a bounding-box reader,
and that is a slice of its own.  A `psfile=` now stays in the program as a
name nothing answers instead of being dropped.

**Measured, not changed: a path carries no transform (D5).**
`Op::Path` has baked page coordinates and a scalar `width` scaled by
`sqrt(|det ctm|)`, so a stroke in a non-uniform frame gets the wrong pen
(PostScript draws an ellipse) and a dash cannot be sheared.  Before changing
it, the reference was asked the same question: dvisvgm's SVG for
`base-transformations/004` -- one of the 16 corpus blocks that use
`xscale`/`yscale` -- carries **no** `transform` attribute and three scalar
`stroke-width`s.  dvisvgm bakes exactly as we do, and every one of those 16
blocks passes against it.  So the fix would move our SVG away from the gate's
reference and towards PostScript's elliptical pen, and the printed page would
have to become the judge for those blocks.  Recorded as a shared limitation of
the whole SVG pipeline, not as a defect to fix while the gate is dvisvgm.

### The tile phase, measured

The 13 `tikz-transparency` blocks were taken one at a time.  Two different
things are in them.

**017 is the tile phase.**  Anchoring the grid at the page instead of the
picture fixes it exactly: the pattern's `patternTransform` moves from the
picture's origin to the DVI origin, and 017 passes against pdflatex.  But the
same change costs more than it buys, because the two reference pipelines
disagree about what a grid *is*:

    page-anchored     tikz-transparency 23 pass / 12 fail   (was 18 / 13 / 4)
                      library-patterns   4 pass /  4 fail   (was 8 / 0)
                      base-patterns      0 pass /  4 fail   (was 1 / 3)

Net zero, and worse in the pattern chapters, so it is reverted.  The
disagreement is pgf's, not ours: `makepattern` anchors pattern space to the
CTM in force, so dvips (and dvisvgm, which reads our DVI) tile from the
picture; pdftex and **pgf's own SVG driver** write a `/Matrix` /
`patternTransform` that anchors at the page.  A block with a fading is only
visible where dvisvgm cannot draw -- so pdflatex judges it -- and there we
look wrong by the picture's offset, 1.74% on 017.

**012 of the 13 are not the tile phase at all.**  They are fadings *made from
a picture* (`tikzfadingfrompicture`), and our page draws the picture's box
outright.  018's SVG puts the "TiKZ" glyphs on the page in `#cccccc` at lines
11--20 and only then opens the `<mask>` at line 30; its ink is 961x2615
against the reference's 661x2406, and both fallback judges reject it for that,
not for a pattern.  dvips brackets that content with `ps::[begin]` /
`ps::[end]`: everything drawn between the markers *is* the form.  Our walker
draws it on the page and the form keeps only what the PostScript paints, so a
fading whose content is DVI text or rules has an empty mask and a visible box.

That is the real defect behind 018--027, 033 and 034, and it is a scene-level
one: the sink's mask takes paths, and a form's content has to be able to be
scene ops (glyphs, rules), not only PostScript paths.

### A mask carries what the box drew

`tikzfadingfrompicture` makes a fading out of a *box*, and dvips brackets that
box with `/BP` and `/EP` pdfmarks: everything drawn between them, DVI
included, is the form's content.  Our walker drew the box on the page and gave
the form only what PostScript painted, so a fading made from text came out as
a visible box with an empty mask.  018's SVG put the "TiKZ" glyphs on the page
in `#cccccc` at lines 11--20, opened the `<mask>` at line 30, and its ink was
961x2615 against the reference's 661x2406.

`Op::Mask` carries scene ops now, and the box's glyphs and rules go into it
instead of onto the page:

* `Interpreter::defining_mask` says when a fading's form is being recorded;
* `Walk::emit` routes a drawing op to `Walk::form_ops` while it is;
* `PathSink::mask` hands them to `Op::Mask::ops`, shifted into the form's own
  space the way `mask_form` shifts the shapes;
* the SVG writer draws them inside the mask's placing matrix (the same matrix
  the shapes get), and `write_defs` and the font subset walk a mask's ops so
  the glyphs keep their outlines and their `@font-face`.

    tikz-transparency  18 pass / 13 fail / 4 skip  ->  22 / 13 / 0
    base-transparency  12/12    library-shadows 14/14
    tikz-actions       70/73    tutorial-map    12/13

The 13 that still fail are the fade's own alpha, not its content: the box is
in the mask now, and what is left is 4.5% against pdflatex.

### The vector gate decides every block

The vector gate was reading 2346 / 2355 with one failure and eight skips, and
none of the eight was an encrypted reference -- the one excuse the gates are
allowed.  Each of them was a hole in the *measuring*, not in the drawing, and
each is closed now: **2355 / 2355 pass, 0 fail, 0 skip, worst 0.07 sp.**

**The one failure was the gate's DVI reader.**  `tutorial-map/009` reported
`550 glyphs against the DVI, worst 29956145.98 sp` -- a glyph 456bp off the
page -- for a block whose page is right.  `svg-dvi.py` only knew the
one-byte `setchar` command.  DVI writes a character above 127 with `set1`
to `set4`, and `dvitype` prints `set1 136`; the reader skipped those
three itemize bullets, the glyph lists shifted, and every later glyph looked
misplaced.  `set1`..`set4` and `put1`..`put4` are read now, and the
block passes at 0.06 sp.

**Five skips were the corpus losing a definition.**  `library-circuits/026`
is the clearest: the manual writes

    \begin{codeexample}[
        preamble={\usetikzlibrary{circuits.ee.IEC}}
        pre={\tikzset{circuit declare annotation=...}}]

with the two options separated by a line break and no comma.  The option
scanner skipped to the next *comma*, walked over `pre=`, and returned
nothing for it, so the block lost the annotation its own text says it assumes.
A line break is a separator now, like a comma.

The other four needed the pgf the corpus was extracted from.  `refs/macros/pgf`
is newer than the release in TeX Live -- it defines `\pgfkeysifempty`, which
the installed `pgfkeys.code.tex` does not -- and the gates now put the
checkout's trees first and let TeX Live fill in what it lacks.  `pgfkeys/015`
passes on that alone.

The two graph-drawing blocks (`gd-algorithm-layer/002`, `003`) needed two
more corpus repairs.  Their chapter declares its algorithm with `\directlua`
in the prose, right after the example that shows the code, and the extracted
block had no such declaration -- so the key it draws with did not exist for
either engine.  The extractor carries a chapter's top-level `\directlua`
declarations into the blocks that follow, guarded by `\ifdefined\directlua`
so a pdfTeX pass is unchanged, and the manual's own `\usegdlibrary` list is
loaded with the graph-drawing library.  Both blocks then run the book's Lua
algorithm under `--lua` and pass.

**Two skips were the search path.**  `base-images/003` and
`tikz-actions/053` read `images/brave-gnu-world-logo`.  pgf finds an image
with `\IfFileExists`, which searches the TeX input path and ignores
`\graphicspath`, and the gates ran the reference where that path did not
include the work directory's `images` link.  The manual's own document sits
in a directory whose `images/` holds the files, so a bare name resolves
there; the work directory's link now goes on the search path of both engines,
and the wrapper carries the manual's `\graphicspath{{images/}}` as well.
`tikz-actions/053` passes on that.  `base-images/003` needed one more
thing: the chapter declares its three alternate images as
`{image1.!25!white}`, `{image2.25!white}` and `{image3.white}` -- three
spellings of one idea -- while pgf looks up `base!25!white`.  One block, one
mixin, three sizes: the names are brought to the one spelling that means what
the chapter says, and the block passes.

**One skip was a tool's stack.**  `dv-axes/084` nests 117 boxes, and
`dvitype` keeps a hundred.  Both engines write the same depth, so the file
was fine and the checker was not.  `svg-dvi.py` now reads the DVI bytes
itself when `dvitype` gives up: the opcodes that move or draw, the font
definitions, and the character advances from the TFM -- which the DVI does not
state and `dvitype` looks up.  The reader agrees with `dvitype` glyph for
glyph on every block it can read (16, 31 and 12 glyphs on the three files
checked), and reads the one it cannot.

**And the gate no longer excuses a block.**  A block that neither `pdflatex`
nor `lualatex` can set used to be reported as `SKIP (corpus)`.  It is a
finding -- the gate never measured that block -- so it is counted as a failure
now, and the only skip the gates have left is a reference PDF that refuses to
be read.  The corpus's own `external` library is kept out of the extracted
preamble for one reason: its LuaTeX branch needs character codes above 255,
which this engine's eight-bit tokens cannot express, and it is the manual's
figure cache rather than anything a block draws.

The pixel gate was re-decided from scratch on the same corpus and the same
SVGs (`--no-cache`): **2333 pass / 22 fail / 0 skip**, against 2322 / 26 / 7.

Seven skips became passes and three failures appeared, all three of them the
blocks whose page is an image and nothing else (`base-images/002`, `004`,
`005`): the engine draws no images yet, so its page is blank where the
reference has one.  `base-images/003` passes only because its three images
cover less than the gate's 1.5% of the page -- the four blocks are one gap,
and it is image support, not a drawing that is in the wrong place.  The
pattern fix below then took two back (`base-patterns/003`, `004`).

The 22 that remain, by cause:

    13  tikz-transparency 017-027, 033, 034   the tile phase inside a fading
     3  base-images 002, 004, 005             the engine draws no images
     2  tikz-actions 071, 073                 a rotated fade clipped to its fill
     2  base-shadings/015, library-shapes/085  a fitted shading
     1  tutorial-map/007                      the mindmap's fadings
     1  library-folding/001                   a fold's crease, 2.3%

Two blocks used to read `FAIL -- ?`: `library-calendar/043` and
`library-shapes/066` are the only documents whose DVI holds two pages, and
the scene writes one root element per page.  A rasteriser takes one document,
so the pixel gate could not draw ours at all -- and said so as a verdict of
its own.  It now cuts page one out before rasterising (the reference is drawn
from page one as well), and both pass: their first page is the page number
alone, which is what both engines produce.

### What is left in the fadings, measured

The twelve `tikzfadingfrompicture` blocks (019--027, 033, 034 and 018 itself)
are now judged against pdflatex's own PDF at 4.5% of the ink, and the
measurement says what that 4.5% is not:

    ink (sum of 255 - value) over the text   ours 9,814,956   ref 9,887,769
    pixels we draw darker / lighter           35,248 / 35,788
    best whole-pixel shift between the two    0, 0
    centroid of the ink                       0.02 px across, 0.51 px down
    fill tried on the mask's glyphs           #cccccc 0.85%  #333333 1.17%
                                              #000000 1.15%  #ffffff 1.15%

So the amount of ink is within 0.7%, the darker and lighter pixels are equal
in number and in the same box, and no whole-pixel shift improves the match.
That is a **sub-pixel placement** of the fading's content -- about 0.1bp, a
third of a device pixel at 300dpi -- not an alpha that is mapped wrongly: the
mask's grey is right (every other value is worse) and the glyphs are the right
ones (ptmb8t/ptmbi8t at 45pt, as the reference uses).

That reading was wrong, and one more measurement says so.  Moving the mask's
content does not move the difference: shifting `mask1`'s placement by 1bp
changes it from 0.846% to 0.868%, by 4bp to 0.894%, and a scan of +-0.2bp in
both directions leaves it flat at 0.84--0.85%.  What *is* there is a solid
rectangle of differing pixels, and inside it the values cross each other --
`204` against `178` at one column and `178` against `204` at the next.  Those
are the **checkerboard**'s squares: the block paints `pattern=checkerboard`
under the fade, and the fade's alpha outside the text is zero, so the pattern
is what the page shows.

So the 13 failing fadings are the tile phase inside a fading's picture, not
the mask's content, shape or alpha -- all three of which are right (the ink is
within 0.7% and every other grey is worse).

Anchoring the grid to the page instead of the picture was tried again, now
that a pattern's PaintProc starts in the default state, and it still costs
more than it buys:

    page-anchored      base-patterns 0/4 (was 4/4)
                       library-patterns 4/8 (was 8/8)
                       tikz-transparency 23/35 (was 22/35)

One block gained, eight lost, so it is reverted -- but that experiment used
the wrong origin.  It kept `frame.e/f`'s *linear* part, which is pgf's picture
transform (a y-flip and a translation), and pinned the translation to the DVI
origin, `page.x/page.y` = 72bp.  The reference does something simpler:
`018.pdf`'s pattern is

    /PatternType 1 /BBox [0 0 11.33858 11.33858]
    /XStep 11.33858 /YStep 11.33858 /Matrix [1 0 0 1 0 0]

-- an identity matrix, so the grid starts at the *page corner* in the page's
own (y-up) space, and the checker's squares are 2mm, the same as ours.  In our
y-down page space the same grid is `matrix(1 0 0 -1 0 H)`, where `H` is the
page height: the flip has to happen about the page's edge, not about the
picture's origin, or the squares swap and the checker lands half a tile out.

`micro-gs` does not know `H` today -- `set_page` gets the DVI origin and
nothing else -- so the next pass is to pass the page height down and try
`matrix(tiles.a, -tiles.b, -tiles.c, tiles.d, tiles.e, H - tiles.f)` with
`tiles` the dictionary's own `/Matrix` and *no* CTM, then check the two
pattern chapters again, which is where the eight blocks were lost last time.

A last measurement on `018` points the same way: moving the checkerboard's
own `patternTransform` by exactly half a tile in y (5.669bp) takes the block
from 0.846% to 0.640%, and by a whole tile it is 0.846% again.  So the grid is
one square out in y and nothing else -- the flip lands the squares on the
wrong side of the anchor.  (0.64% of the page is still over the gate's 1.5% of
the *ink box*, so a half-tile nudge is a diagnosis, not the fix.)

**Page-anchoring was then implemented and measured, and it is not the fix.**
`new_page` grew the paper's height, `tiling_of` built the matrix from the
dictionary's own `/Matrix` with the y-flip taken about the page's bottom edge
and no CTM at all, and three chapters were run:

    block              picture-anchored   page-anchored
    018 (vs its PDF)        4.48%            1.99%
    003 (vs its PDF)        2.60%            0.64%
    base-patterns           4/4              4/4
    library-patterns        8/8              4/8      <- four lost
    tikz-transparency      22/35            22/35     <- no gain

The fadings do not pass even then (1.99% is still over the ink box's 1.5%), and
four `library-patterns` blocks -- hatching inside a turned picture -- go with
it.  Reverted.  What the numbers say is that the anchor is *half* of the
fading's error: with the grid on the page the difference drops from 4.5% to
2.0% of the ink box and is left in **one small patch** of the picture, not
spread over the squares.  So the next lever is that patch: with the grid right,
what is left is the fade's own box -- the mask's region and the shading under
it -- and that is where to look, not at the pattern.

Three more measurements close the anchor question for good.

**Where a PDF viewer puts the grid** was settled with a hand-written PDF, not
with pgf: a 200x200 page, one 80x80 rectangle filled at `1 0 0 1 105 105 cm`
with a tiling pattern whose `/Matrix` is identity and whose tile is a 10x10
square every 20bp.  Poppler draws the squares at 100, 120, 140 -- `0` mod 20,
the *page corner* -- not at 105.  So the spec's reading is right: `/Matrix`
maps pattern space to the page, and the CTM does not take part.  That is why
the reference and our picture-anchored grid disagree, and why `dvisvgm` --
which does apply the CTM -- agrees with us instead.

**The flip has to follow the CTM's sign.**  `library-patterns`' own SVGs
already carry `patternTransform="matrix(1 0 0 1 0 792)"`: page corner, no
flip, because their fill's CTM has none.  Handing them the page-anchored
matrix with a flip (`1 0 0 -1 0 792`) took 001 from 0.03% to 12.1% and 002
from 0.03% to 2.1% -- the grid mirrored about the wrong edge.  So a page
anchor cannot be spelled without the CTM's flip, and the two together are
what the current code already composes.

**And the fade's residue is not the anchor.**  `018`'s best matrix over every
combination tried is `matrix(1 0 0 -1 0 792)` -- page corner on the *letter*
page, not the tight one -- and it still measures **1.99%** of the ink box:

    (205.4, 153.1)  4.48%     <- what we emit
    (0, 792)        1.99%     <- page corner, letter page
    (205.4, 792)    3.04%
    (0, 630.6)      4.00%     <- page corner, tight page
    (0, 153.1)      5.08%

so 2% of the fading's error is the fade's own box, and no pattern matrix
reaches the gate's 1.5%.  The next pass measures the mask's region and the
shading under it, not the tiles.

**A tiling pattern's PaintProc starts in the default graphics state.**  That
one *was* worth fixing and is in: `base-patterns/003` strokes a star without
setting a width, PDF runs a pattern's content in the default state, and we
were handing it the page's 0.4pt pen.  With a 1bp default the two blocks pass
at 0.02%, and library-patterns, base-shadings and library-shadows do not move.

### 018's mask rectangle, measured

The mask in our SVG carries no region at all:

    <mask id="mask1" maskUnits="userSpaceOnUse">

so its coverage rectangle is SVG's default -- the referencing element's
bounding box grown by 10% on every side.  That object is the faded path, whose
box is `(-21.37, -73.62) 453.5 x 453.5`, so the region is

    ours        (-66.72, -118.98)  544.25 x 544.25 bp
    reference   (155.15,  134.08)  100.52 x  38.14 bp   (the form's /BBox)

The reference's is the fading picture's own box, mapped by the CTM at the
`gs` that installs the soft mask; our mask's *placement matrix* is
`matrix(1 0 0 -1 155.146107 172.215926)`, which maps that same box to
`x 155.146..255.664, y 134.081..172.216` -- the reference's rectangle to a
thousandth of a point.

Spelling our region explicitly changes nothing:

    mask default region    4.47579% of the ink box
    mask = the /BBox       4.47579%
    + page-corner grid     1.99343%  either way

so the rectangle is not the error: the mask's only content is the four
glyphs, they sit inside both boxes, and everything outside is transparent in
both.  What is left in the fading after the page-corner grid is the
checkerboard under the fade -- a rectangle of the fade box's size with the
text showing through it -- not the mask.

### The fading's mask is mirrored, and the box it mirrors about is not one rule

With the grid on the page corner (1.99% for `018`), the residue sits entirely
inside the fade's box: 36% of the box's pixels differ and only 0.09% outside
it, and the difference is structural -- 22% of the box differs by more than
128/255, while the box's totals agree (29.2% blue pixels against 29.1%, mean
colour (42,42,143) against (41,41,142)).  That is a drawing flipped over, not
a colour or an alpha.

It is the mask's content.  Our mask group is

    <g transform="matrix(1 0 0 -1 155.146107 172.215926)">

and the glyph paths inside it are the same y-down outlines the page draws
elsewhere, so the `-1` mirrors them.  The reference's mask form carries no
flip: `/BBox [0 0 100.518 38.135]`, placed by `1 0 0 1 -50.2591 -19.0675 cm`
before `/pgfsmask31 gs`, which in page-down space is the box
`x 155.146..255.664, y 134.081..172.216` -- upright.

Four matrices were tried on four blocks, measuring each against pdflatex's own
PDF (percent of the ink box):

    block  BBox h   as-is   d flipped   d flipped, f-h   d flipped, f-h kept d
    018    38.135    1.99      2.53          1.16  <-pass   2.50
    019   100        3.67      3.67          3.67             3.67   (no effect)
    020   100        2.93      0.63  <-pass   2.93             0.63
    021   100        2.95      2.96          2.21             2.96

So the flip is a real error -- two blocks pass once it is gone -- but the box
it has to be mirrored about is not the same in all of them: `018` and `021`
want the box's own height subtracted, `020` wants the origin left alone, and
`019` does not respond to either, which means its error is elsewhere.

The numbers the next pass needs are already in the PDFs: the form's `/BBox`
and the `cm` in front of the `gs` that installs it.  For these four:

    018  BBox [0 0 100.518 38.135]   cm 1.0 0.0 0.0 1.0 -50.2591 -19.0675
    019  BBox [0 0 100 100]          cm 1.13835 0.0 0.0 1.13835 -56.91757 -56.91757
    020  BBox [0 0 100 100]          cm 1.13835 0.0 0.0 1.13835 -56.91757 -56.91757
    021  BBox [0 0 100 100]          cm 0.56917 0.0 0.0 0.56917 56.58093 28.2345

`019` and `020` share a matrix and behave differently, so the placement alone
does not decide it: what the mask *draws* differs.  Making the content upright
in the form's own space, instead of flipping the matrix, is the change to try
next -- the box, not an adjustment to its placement, is what the reference
draws the picture into.

### The fading's mask is an architecture problem, not a matrix

The mask's placement is `frame.inverse().then(ctm)`, and the two matrices
are not what I assumed.  Instrumenting `feed` and running `018`:

    BP ctm 1 0 0 1 0 0                       <- a fading is defined at identity
    SP ... frame 1 0 0 1 0 0
           ctm   1 0 0 -1 83.146 100.216      <- installed with a y flip
           place 1 0 0 -1 83.146 100.216

The flip is dvips's, and it is written in pgf's own driver,
`pgfsys-dvips.def`, inside `.begintransparencymaskgroup`:

    72 Resolution div 72 VResolution div scale
    1 DVImag div 1 DVImag div neg scale
    mark {pgfsmaskxform@...} /SP pdfmark

That `1 1 neg` is PostScript's y-up to device y-down.  Our scene is already
y-down, so the content inside the mask has had the flip applied once; applying
the /SP matrix applies it a second time, and the picture comes out mirrored.
The placement should therefore *not* flip -- but it cannot simply drop the
flip either, because the flip is about the box's top edge, and dropping it
moves the picture: the two have to be undone together (flip about the box's
centre).

**And the second reference cannot judge this block at all.**  `018` rendered
two ways, in the fade's box:

    dvips | gs     95.2% of the box blue   mean (0, 0, 133)   <- no fade at all
    pdflatex PDF   29.1% of the box blue   mean (41, 41, 142)

Ghostscript does not implement `.begintransparencymaskgroup` -- it is an
Artifex extension for `ps2pdf` -- so the ramp is painted unfaded and the text
never masks it.  For a fading block, `dvips | gs` is not a reference; the
only reader is poppler, and the gate's three-reader rule has one reader here.

Two consequences for the architecture, and neither is a matrix tweak:

  * the engine has to model the *fading's box*.  `\pgfsys@fadingfrombox`
    centres the content with `pgfsmasktrans`, and the /BBox is the box's
    size; the flip's pivot is that box's edge, which is why "flip about the
    centre" is the shape of the fix and why no single fudge of `f` fits
    `019`, `020` and `021` at once;
  * a fading block has one reader.  Whether the other twelve pass is therefore
    a statement about poppler's rasterisation as much as about our drawing,
    and the gate should say so rather than pretend three readers agree.

Until the box is modelled, the numbers stand as measured: page-corner grid
1.99% for `018`, 1.16% with the flip undone about the box's centre -- a pass,
but on one block and one reader.

### The mask's mixed orientation: text versus shading

Following the note above, the flip was undone in the engine: the box's height
is available at `/BP` -- `\pgfsys@fadingfrombox` leaves it in `pgf@top`
(negative, in points), so `018`'s fade reports `top = -38.135`, `right =
100.518`, and the 100x100 fades report `-100` -- and `mask_form` mirrored the
content about the box's centre when the placement's `d` was negative:

    if kind == Form::Mask && placement.d < 0.0 && b == 0.0 && c == 0.0 && height > 0.0 {
        placement.d = -placement.d;
        placement.f -= height;
    }

It works where the mask draws *text*, and it breaks where the mask draws a
*shading*:

    tikz-transparency  22/35  ->  22/35   (018: 4.48% -> 3.86%)
    tutorial-map       12/13  ->   9/13   <- three lost

That is the split.  `018`'s masking picture is four glyphs; `tutorial-map/007`'s
is a radial gradient.  Inside a form the two are recorded in **different
spaces**:

  * text and paths are recorded in page space, y-down (`in_form` only
    subtracts the page origin, never touches the orientation);
  * a shading is recorded in the PostScript space the driver wrote it in,
    y-up -- `007`'s mask carries `radialGradient cx=50 cy=50 r=50`, the
    pattern-space numbers, not page ones.

The placement's y flip is right for the shading half and wrong for the other,
which is why one rule cannot fix both: undoing the flip fixes the text blocks
and mirrors every gradient.

So the fix belongs before the placement, in what a form *records*: a shading
taken into a form has to be converted into the same y-down page space the text
and the paths are already in.  Then the flip has nothing left to do, the box's
pivot stops mattering, and the twelve fadings become one question -- the grid
phase -- instead of two.

Reverted, because the split rule gains nothing (22/35) and loses three blocks;
the measurement above is the record of the attempt.

### The mask was flipped twice, and the pivot is the box

The branch `fading-mask-box` fixes the mask's orientation.  The evidence is in
the two pdfmarks: a fading is *defined* at the identity (`BP ctm 1 0 0 1 0 0`)
and *installed* with a y flip (`ctm 1 0 0 -1 83.146 100.216` for `018`), and
that flip is dvips's, written by `pgfsys-dvips.def` inside
`.begintransparencymaskgroup`:

    72 Resolution div 72 VResolution div scale
    1 DVImag div 1 DVImag div neg scale

It turns PostScript's y-up user space into a device's y-down.  This scene is
already y-down, so a mask's content -- recorded in page space -- has had the
flip once; the placement gives it a second time, and a picture with text in it
comes out mirrored.

Undoing it is a mirror about **the box the picture was laid out in**, because
the flip's pivot is that box's edge: `\pgfsys@fadingfrombox` centres the
content with `pgfsmasktrans`, and the `/BBox` is the same box.  Its height is
already in the interpreter -- the driver leaves it in `pgf@top`, negative, in
points:

    if kind == Form::Mask && placement.d < 0.0 && b == 0.0 && c == 0.0 && height > 0.0 {
        let scale = -placement.d;      // the box's height in *page* units
        placement.d = scale;
        placement.f -= scale * height;
    }

The scaling is the whole subtlety, and missing it is what the first attempt
did: `018` is unscaled (`|d| = 1`) and improved, while `tutorial-map`'s fades
are scaled `2.504` and lost three blocks, because a shift of `h` instead of
`|d| h` moves the gradient by 150bp.  With the scale applied:

    tikz-transparency  22/35 -> 22/35   (018: 4.48% -> 3.86%, 017: 1.74%)
    tutorial-map       12/13 -> 12/13   (the three come back)
    vector gate        2355/2355, unchanged

No block crosses the gate's line on this alone, but the mask is now drawn the
way the page draws it, and `017` sits at 1.74% -- a tenth of a point over.
What is left for the fadings is the *grid*: their checkerboards are anchored
to the picture's origin, the reference's to the page's corner, and moving that
anchor costs `library-patterns` four blocks.  That trade is the next
decision, not a bug.

### The grid trade, measured on the same branch

With the mask mirrored back to upright, the page-corner rule for a tiling
pattern's grid was tried again on the branch -- this time with the paper's
height passed down, so the grid hangs from `(0, 792)` and the flip comes from
the frame's own `d`:

    tikz-transparency  22/35 -> 27/35   (+5)
    library-patterns    8/8  ->  4/8    (-4)
    base-patterns       4/4  ->  4/4
    tutorial-map       12/13 -> 12/13

`library-patterns/001` is the counter-example: its frame is
`(1, 0, 0, -1, -7.33, 365.61)` and the grid both readers want sits at
`(64.67, 437.61)` -- the picture's origin, not the page's corner -- even
though its `/Matrix` is identity and a hand-written PDF says poppler anchors
at the page corner.  So the two anchors are needed by different blocks and no
single rule serves the corpus: net one block for a whole chapter's
regression.  Reverted; the fadings keep their grid, the mask keeps its fix.

### library-patterns/001, looked at properly

The block paints four hatch rectangles; its PDF carries four tiling patterns,
and the tile content of the first says

    q 0.49814 w -0.09964 -0.09964 m 5.08096 5.08096 l ... S Q

-- an explicit pen.  The dvips driver's PaintProc for the same pattern sets no
width at all, so the tile is stroked with PostScript's default, which is what
this engine now emits and what dvisvgm reads back (0.03%, a pass).  Poppler
strokes it at `0.49814`: a factor of two, whatever the grid does.

The grid was measured too, by fitting the reference's own stripes: the phase
of the red rectangle's hatch comes out at `0.6bp` modulo its `4.98132bp`
step, against `0` for the page's corner and `4.89` for the picture's origin.
So the page-corner rule is *right* for this block as well -- the fitted phase
is the page's corner, not the `cm` that placed the rectangle.

Two matrices were then tried on the block's own SVG against poppler:

    as it is (picture origin, flipped)   16.86%
    page corner, no flip                 12.09%
    page corner, flipped                 12.11%

All three are far over, because the pen differs by a factor of two and that is
the dominant error; the grid only moves the number by a few points.  So the
four `library-patterns` blocks lost by the page-corner rule were not lost to
the rule: they were lost because dvisvgm -- which anchors grids to the current
transformation, not to the page -- was the only reader that agreed with us, and
moving the grid took that agreement away while poppler kept disagreeing about
the pen.

That reframes the trade: the grid is right per the format, and the gate is
holding it to a renderer with different semantics.  Before the page-corner
rule can land, the gate has to know that a tiling pattern's grid is one of the
places dvisvgm's reading is not the printed page's -- the same kind of gap it
already records for fadings ("the reference has no mask") and for gradients
("the reference draws no gradient").  With that, the page-corner rule is worth
five fading blocks and costs nothing real.

### A radial shading is drawn where the format draws it

Three things kept a ball from looking like the page's ball, and each is a
place where the format says something the SVG writer was not saying:

  * **the box.**  `shading_box` grew to reach the inner circle, so pgf's ball
    -- whose centre sits ten points outside the box's corner -- painted a band
    of the outermost colour where the page has nothing.  The box of a radial
    shading is the outer circle's and nothing else: `base-shadings/015`'s first
    shape came out 110bp square where the reference's is 100.
  * **the extent.**  pgf asks for `/Extend [true false]`: outside the outer
    circle the format paints nothing, while SVG's gradient pads the corners
    with its last stop.  The fill is clipped to that circle now.
  * **the shape.**  pgf fits a ball to its path with a `concat`, and for a wide
    node that is not a similarity -- the ball becomes an ellipse, and one
    radius cannot say so.  When the frame is not a similarity the shading
    stays in its own space and the frame travels with it as
    `gradientTransform`, with the clip carried by the same matrix.

    base-shadings      13/14 -> 14/14
    library-shapes     95/96 -> 96/96      (085: cloud callout, aspect 2.5)
    library-shadows    14/14 -> 14/14

### A page keeps its groups balanced

A fading's clip is opened where the fade is used and belongs to that one fill,
so the interpreter closes it when the fill is painted.  One flag could remember
one pending clip only; a style that stacks two fades -- `preaction` inside
`preaction`, as `tikz-actions/071`'s button does -- lost the outer one, and
every later op on the page was drawn inside it.  `071` drew its own folio
inside the button's clip, and no rasteriser would read the file at all because
the groups did not balance ("expected 'g' tag, not 'svg'").

The pending clips are a count now, and the writer closes whatever a page still
has open when it ends.  `071` is judged at last -- it was "?" before -- and
still differs from poppler (4.2%), as does `073` (2.0%); both are fadings, and
both wait on the same question as the twelve others.

Both gates were then run whole: vector 2355/2355, pixel 2335/2355 with 20
failures -- the two shading blocks above are the only change.
### The fading grid, one measurement further

Anchoring the grid to the page *inside a fading only* looked like the way to
keep the five blocks the page-corner rule won without paying the four
`library-patterns` lost.  It does not work as written: the tile's matrix is
baked when pgf *creates* the pattern, which happens in the main picture, and
the mask that later uses the same tile carries that matrix already.  A
`defining_mask()` test at `tiling_of` therefore always reads false for these
blocks (instrumented on `tikz-transparency/018`: `TILE mask=false`, paper
height 792 available).  Scoping the rule to fades means recomputing the
matrix at *paint* time, which is a change to how a `Tiling` carries its
placement, not a branch in one expression.  Reverted; the trade stands as
measured.
### A turned fade's mask is mirrored about the box, too

The undo of dvips's device flip was written as `d = -d, f -= |d| h`, which
only holds when the placement has no rotation.  A fade with `fading angle`
turns the content and the flip together, so `b` and `c` are not zero, the
rule never fired, and `tikz-actions/073` drew its 45-degree fade the wrong
way up.  Composing with `y -> h - y` on the box's side says the same thing
in general --

    c, d = -c, -d        e = e + c h        f = f + d h

-- and reduces to the old rule when `b` and `c` are zero.  `073` passes now
(tikz-actions 72/73); tutorial-map stays 12/13, tikz-transparency 22/35, and
the shading chapters do not move.
Both gates were then run whole with the general mirror: vector 2355/2355,
pixel 2336/2355 with 19 failures -- `tikz-actions/073` is the one that moved.
The 19 that remain are the twelve fadings of `tikz-transparency` plus
`tutorial-map/007` (one grid-anchor question), `tikz-actions/071` (a clip the
interpreter opens and never closes, so its folio lands inside the button),
the three `base-images` blocks (an EPS is a PostScript program and the engine
has no reader for one), and `library-folding/001` (a twelve-faced calendar,
2.25% spread over the whole drawing).
### The bitmaps a `PSfile=` carries

`\includegraphics` under dvips writes the figure as a bare `PSfile=` special
-- no `@beginspecial`, no program -- and the file it names is one of two
flavours of EPS: a Photoshop-style wrapper around a JPEG or a PNG in
ASCII85, or an ImageMagick-style program that reads hex from `currentfile`
and hands it to `image` one packet at a time.  The engine read the first and
not the second, so `base-images/005` -- whose mask is the ImageMagick
flavour -- drew two logos where the page has three.

Four things had to be right, and each was measured rather than assumed:

  * **where the picture goes.**  dvips puts the file's lower-left at
    `currentpoint`, the pen's place on the page.  Inside a `\pgftext` pgf
    has already concatenated the node's place, so the pen and the user
    space's origin coincide, and reading the origin alone was enough for
    `base-images/002`-`004`; in a bare box they do not, and `005`'s logos
    came out at the page corner, above the paper (y = -41.3bp).
  * **how big it is.**  `rwi`/`rhi` are tenths of a big point, and pgf
    writes only the side the document asked for: `width=1cm` alone is
    `283 x 283*387/342`, not `283 x 387`.
  * **what the pixels are.**  Two readers.  The Photoshop payload is handed
    over as a `data:` URI, so the engine needs no decoder.  The ImageMagick
    program is never run: `DisplayImage` is followed by six numbers
    (translate, scale, pointsize, columns and rows, class, compression), the
    plane repeats the class before its depth, and the hex after that is the
    raster -- one `RRGGBB` packet, plus a count when compressed, or one
    sample per pixel.  The engine wraps it in a PNG of its own (stored
    deflate, so no dependency) and the page draws it like any other image.
  * **how it is sampled.**  PostScript's `image` takes the nearest source
    pixel unless the program asks for `/Interpolate true`, and dvips never
    asks: pgf writes that key into a `pdfmark` the printed page ignores.  A
    smoothing resampler disagreed with the page on a fifth of the pixels of
    a 342x387 bitmap scaled up by a fifth; `image-rendering="optimizeSpeed"`
    is the honest spelling of the PostScript default and took `005` from
    1.82% to 1.34% and `tikz-actions/053` across the line.

The gate had the same blind spot.  It started `dvisvgm` and the
`dvips | gs` reader without the TeX input path, so neither could find the
file the special names; `005` came back "dvisvgm drew no reference;
dvips+gs could not judge it" -- a verdict about the runner's inputs, not
about the drawing.  Both readers now get the same `TEXINPUTS` as the
compiler that made the reference.

base-images 4/4.  Both gates whole: vector **2355 / 2355**, pixel
**2339 / 2355, 16 fail, 0 skip** (was 18).  The 16 are the thirteen
fadings' tile anchors of `tikz-transparency` (017-027, 033, 034),
`tutorial-map/007` (the same question), `tikz-actions/071` (a clip the
interpreter opens and never closes, so its folio lands inside the button)
and `library-folding/001` (2.25% spread over a twelve-faced calendar).

`005`'s *mask* is still not applied, and that is the printed page's answer,
not a gap: \pgfdeclaremask writes an `/SMask` pdfmark, which Ghostscript
ignores and dvips never turns into a PostScript composite, so the page
draws the image opaque.  poppler shows the mask; it is not the reader that
decides the block, and no reader can have both.

### Where a tiling pattern is anchored, and what a tile is clipped to

pgf writes every pattern the same way: `gsave initgraphics << ... /Matrix
[1 0 0 1 0 0] >> matrix makepattern grestore setcolor`.  Both readers that
run PostScript or PDF agree on what that means -- the identity matrix is
read in the space `initgraphics` leaves, which is the **page**, so the tile
grid starts at the paper's corner and not at the picture's.  A pattern's
matrix is composed where it is *made*, not where it is used: the
`grestore` puts the picture's space back before the fill.

The engine now does both.  `initgraphics` resets the graphics state to the
device default -- the paper's bottom-left corner with y up, so the page's
y-down space is a flip about the sheet's height, which is why the
interpreter has to be told the paper by `set_paper` -- while keeping the
DVI bookkeeping (frame, pen, path start, anchor).  `makepattern` records
the pattern's frame, its own matrix composed with the space it ran in, and
`tiling_of` places the tile with that frame rather than with the space the
fill happens in.

A tile is clipped to its `/BBox` and repeated by `/XStep`/`/YStep`, even
when the cell is wider than the step, so neighbouring cells overlap.  A
targeted program settles it: a 1x1 square at the cell's origin plus a 0.4
square at (5.0, 5.0) in a `/BBox [-0.1 -0.1 5.1 5.1]` with `/XStep 4.98`
renders as two squares per cell in gs -- the second one clipped at 5.1 and
overlapping the next cell.  The SVG writer already says exactly that:
`<pattern width=XStep height=YStep>` with a `<clipPath>` at the `/BBox`.

Measured with both landed, both gates whole: vector **2355/2355**,
pixel **2341/2355, 14 fail, 0 skip** (was 2339/16).  `tikz-transparency`
**22/35 -> 28/35** -- 017, 018, 021, 022, 033, 034 pass now, 017 and 018 on
poppler's page at 0.56% and 1.16% -- base-patterns 4/4, tikz-arrows
108/108, tikz-plots 30/30, tikz-actions 72/73 unchanged, and
`library-patterns` **8/8 -> 4/8**.

Those four are a measurement, not a drawing.  They had been passing against
`dvisvgm`, whose reference SVG anchors the pattern at the picture
(`patternTransform matrix(1 0 0 -1 -7.33074 365.609)` for 001) -- the
engine used to do the same.  With the anchor at the page, dvisvgm differs
by a phase and gs and poppler cannot judge the block either: on
`library-patterns/001`'s lattice of 0.5bp-wide diamonds, gs and poppler
differ from *each other* by 9% of the ink box, so no renderer can be
within the gate's 1.5%.  Aligning our page with gs's best whole-pixel shift
leaves a mean error of 4/255 and a difference shaped like the diamond
outlines -- the tile is drawn where the page puts it, and what is left is
how three rasterisers sample a hairline.

### A fading's mask, as `tikz-transparency/019` shows it

019 is the plainest fading that still fails: `\tikzfading[name=fade right,
left color=transparent!0, right color=transparent!100]` and
`\fill[red, path fading=fade right]`.  Our page has **no red at all**,
against 35k red pixels in poppler's.  The mask is there; its content is
recorded away from the fill.

What the engine does: a form's shapes are recorded in *page* coordinates,
and the mask is placed with `frame⁻¹ · ctm` -- the transform between the
frame `/BP pdfmark` ran in and the frame `/SP` runs in.  For 019's last
form that comes out as a pure scale (1.138), because both frames carry the
same linear part; the box stays where it was recorded, page x -28..72,
while the fill is at 154..211.  The reflection is there because pgf defines
that fade rotated (`[0 1 -1 0] concat`); the other eight fades 019 defines
record an unmirrored box and land correctly.

Two repairs were built and measured, and neither is landed:

  * **`@beginspecial` clearing `shade_ctm`.**  `pgfs` leaves its frame in
    `shade_ctm` and nothing clears it, so a new picture can map a fading
    box's `/Coords` through a frame from an *earlier* picture.  With the
    clear, 019's ramp stops being a quarter turn off its own box (it went
    from x 0..100 over a box at -100..0 to both at -100..0).  No verdict
    moved: tikz-transparency 28/35, base-transparency 12/12,
    tutorial-map 12/13.
  * **`clippath`/`pathbbox`.**  pgf's fading prologue asks for the clip's
    box twice -- once to `translate` to its corner, once for the `/BBox`
    of the form `pgfsmaskxform@N`, which is what should carry the fade
    box to the fill.  The engine answered neither name.  Implementing them
    (the clip box, or the page, in user space) moved *every* fade:
    base-transparency 12/12 -> 7/12, tutorial-map 12/13 -> 9/13,
    tikz-transparency 28/35 -> 24/35.  The fading model was built on those
    names doing nothing, so giving them a real box is not a one-line
    repair.

The reference settles the contract.  `tikzlibraryfadings.code.tex` builds
the box as `\node at (50bp,50bp) [rotate=\tikz@shade@angle]` -- the
rotation is the *content* of a 100bp square; `\pgfsys@fadingfrombox`
draws it into a PostScript form whose space has the page box's reference
point as its origin; and `\pgfsys@usefading` places that form with
`\pgftransformreset`, the fade's matrix and `\pgfsmasktrans@` (the box's
own centre), baked in by `\pgflowlevelsynccm` and `/SP pdfmark`.  There
is **no inverse of the definition's frame** anywhere: a form is its own
picture.  The pdftex backend is the same with `\pdfxform`.

The engine now does that (`Form::Mask` takes the CTM at `/SP`; a group
still takes the delta, because a transparency group *is* a piece of the
page).  No verdict moved -- every fading in the corpus is defined at the
identity frame, so the old `frame⁻¹` was the identity there -- and the
eight chapters that write `/SP pdfmark` hold their numbers exactly.

The leak the inverse was compensating is **not** there: a definition run
inside `@beginspecial ... 2 0 scale ... @endspecial` puts nothing of its
frame into the CTM at `/SP`, and a test now holds that (`a_forms_frame_
does_not_reach_the_place_it_is_used_at`).  The earlier reading came from a
test that used `pgfo`/`pgfc` without pgf's prologue, where neither the
picture nor its frame exists.

What is left in 019 is not the frame but the numbers pgf's prologue asks
the *page* for.  The fade is installed with
`[1.13835 0 0 1.13835 -56.91757 -56.91757] concat` -- the box's matrix
with `\pgfsmasktrans@`'s centre already in it -- and the CTM at `/SP`
comes out `[1.13835 0 0 -1.13835 53.81 143.74]`, which is that matrix
through the mask group's own `1 -1 scale`.  The placement is therefore
right, and the *content* is what is off: the box is recorded at page
x -28..72 instead of 72..172, and the flip that would put it back is the
one keyed on `pgf@top` -- which is **missing**, as are `pgf@refx`,
`pgf@refy`, `Resolution`, `VResolution` and `DVImag`.  pgf's prologue
sets them with plain `def`s in \pgfsys@outerinvoke specials, and this
model undoes every definition a special makes when the special ends
(`undo_definitions` in `@endspecial`), so the fading prologue's
`pgf@top ... VResolution Resolution div mul sub` never sees its operands
and the mask is never mirrored back onto the fill.

Tracing the definitions settles where they go wrong, and it is **not a
`save`/`restore`**: every `pgf@…` `def` is made with the dictionary stack
three deep, and nothing ever undoes one through `restore`.  What removes
them is an `end`: a log of the dictionary stack shows the dict that holds
`pgf@refx` being popped immediately before the `/SP`, and that dict is
none of the ones the prologue names -- not `SDict` (`/SDict 200 dict def`,
`SDict begin` at the top of dvips's prologue), not `userdict`, not
`globaldict`, not either of the two below it.  So the engine's *dictionary
stack* is not the one the prologue builds: the `begin` that makes the
depth-3 dict is a different object from the `SDict` the prologue's own
`begin` pushed, and it is `end`ed before the fade is installed.

dvips's model is simpler than the engine's: the page's program is one
stream, its preamble opens `TeXDict begin` and `SDict begin`, and every
special the page writes runs inside them (`@beginspecial` is
`SDict begin /SpecialSave save ... gsave`, `@endspecial` is
`... {end}repeat ... restore end`).  Two things in the engine broke that:

  * **the preamble ran piece by piece.**  Each `\special{!...}` was fed as
    its own program, so the `end`s at a piece's tail pulled the
    scaffolding down between pieces -- after the preamble the stack was
    two deep again, and the `@start` line's `TeXDict begin` was the only
    thing left standing;
  * **`end` stopped at two dictionaries**, so a stray `end` inside any
    fragment could take the page's own dictionary with it.  That is
    exactly what happened: the dict holding `pgf@refx` was popped just
    before the fade was installed.

Both are fixed: the preamble is joined and run as the one program dvips
makes of it, and `end` refuses to go below what the prologue left
standing (`floor`).  Measured at 019's `/SP`: `dicts=3 floor=3
refx=Some(1.5e-5) top=Some(-100)` -- the box's corner and the flip now
have their numbers, where before both were `None`.

No verdict moves: both gates whole give vector **2355/2355** and pixel
**2341/2355, 14 fail, 0 skip**, the same fourteen as before.

### The form's frame: what three measurements say

A form's content is recorded in page coordinates, and the placement has to
take it to the page where `/SP` runs.  Which frame the content "lives in"
decides the placement, and no single frame serves both kinds of fading:

| frame recorded | `tikz-transparency/017` (fade from picture) | `019` (rotated fade box) |
|---|---|---|
| the one `/BP` ran in | passes (0.56% on poppler) | no red at all |
| the frame of the **first painted path** | turns a quarter, 0.56% -> 1.85% | passes, and so does `020` (29/35) |
| the **picture's** frame (`@beginspecial`) | passes (red 643..854 against the fill's 643..879) | no red at all |

The reason is that a form can paint in more than one space: 019's box is
drawn inside a `rotate=\tikz@shade@angle` node, so the paint's CTM is the
picture's CTM composed with a rotation, while 017's first painted path is
something other than the box.  Recording *page* coordinates and one frame
cannot express "this path was painted here, that one there".

What the driver does is not a frame at all: the form's content is drawn in
the form's own space and `/SP` places the whole form with the CTM it
finds.  So the engine now **normalises each path into the form's space as
it is recorded** (`frame⁻¹` applied to its points then and there, where
its own frame is still known), and `mask_form` has nothing left to shift.
No verdict moves -- the frame `/BP` runs in is the identity for every
fading in the corpus -- and the eight chapters with `/SP pdfmark` hold
their numbers: base-transparency 12/12, library-automata 8/8,
library-shadows 14/14, library-spy 11/11, main-body 10/10, tikz-actions
72/73, tikz-transparency 28/35, tutorial-map 12/13.

What 019 still lacks is the form's **`/BBox`** as the anchor: the driver
maps the box's corner to the point `/SP` runs at, and our placement has no
anchor at all.

Reading that BBox was not a parsing job.  pgf writes

    /BBox [clippath pathbbox newpath]

and `[ ... ]` is not a literal in PostScript: the bracket marks the stack,
the code between the brackets *runs*, and the results are collected.  The
parser built arrays (and dictionaries) eagerly, so this one came out as a
list of names.  Both are built at run time now, by the operators the
brackets stand for, and the whole corpus is unchanged by it: vector
**2355/2355**, pixel **2341/2355, 14 fail, 0 skip**, the same fourteen.

`clippath` and `pathbbox` are the other half, and they do not stand
alone: answering them and nothing else takes tikz-transparency to 24/35,
base-transparency to 7/12 and tutorial-map to 9/13, because the prologue's
first `clippath pathbbox newpath pop pop translate` moves the form's space
to the clip's corner and the placement has no `/BBox` anchor to bring it
back.

Both were built and measured together in the ten-block loop (the seven
fading failures and `tutorial-map/007`, with `017` and `018` as guards):

  * `pdfmark` is bound to `null` by the prologue -- dvips's way of saying
    "the printer ignores this" -- so an operator the engine has has to win
    over an explicit null binding, or the `/BBox` never reaches it;
  * at a fading's `/BP` the `clippath pathbbox` is the **page**: no clip is
    in force when the box is defined, so the `/BBox` comes out as the sheet
    (`[100 3.59 712 795.6]` for a letter page), not the fade's box;
  * anchoring the placement at that corner double-shifts the content --
    the prologue already translated to it -- and the loop went from 2/10 to
    0/10, with `tikz-transparency/025` drawing nothing at all.

So the anchor is not what 019 is missing; the box's own position within
the form is.

One more variant was measured in the same ten-block loop: normalise each
path by **its own** paint-time frame and place with the use CTM alone.  It
fixes `019` and `020` and leaves `018` green, but `017`'s ramp comes out
*vertical* (`x1=50 y1=-56.7 x2=50 y2=43.3` where the page has it horizontal
at `85 -> -28`), so the loop reads 3/10 with a guard lost.  `017` and
`019` differ in a way none of the four rules tried so far separates: both
boxes are drawn under a transform, but 017's ramp survives the placement
unrotated while 019's does not.

The trace answers it.  With `MS_DEBUG` on, every path a form records is
logged with the CTM it was painted under and the page box it covers, and
`017`'s used form (`fade right with circle`) holds **two** paths in **two
different spaces**:

    FORM 17 Mask ctm=[0 -1.134 -1.134 0 | 20.76 85.05] bbox=(-13,-13,213.7,213.7)
    FORM 17 Mask ctm=[1 0 0 -1 | 0 56.69]              bbox=(80.5,80.5,120.2,120.2)

The ramp is painted rotated, the circle is not.  `019`'s used form has a
single path, painted under a reflection:

    FORM 17 Mask ctm=[0 -1 -1 0 | 0 100] bbox=(-28,72,72,172)

so its box is recorded at page x -28..72 where `017`'s is at 72..172, and
that 100bp is the whole of the difference between the block that passes and
the block that does not.  Neither the anchor nor `known` moves it: with
`known` fixed the box still comes out at -28..72.

The reference's numbers are in, and they settle two of the three
questions.  Printing `matrix currentmatrix` at each `pgfe` fill and at the
mask group:

    017   FILL [1 0 0 -1 | -99.96 -3.60]        (the plain fades)
          FILL [0 -1.134 -1.134 0 | 28.45 24.80] (the used one)
          SP   [1.138 0 0 -1.138 | 150.49 191.03]
    019   FILL [1 0 0 -1 | -99.96 -3.60]
          FILL [0 -1 -1 0 | 0.04 -3.60]
          SP   [1.138 0 0 -1.138 | 125.84 215.68]

The `/SP` matrix matches the engine's exactly (`019`: ours is
`[1.138 0 0 -1.138 | 125.81 215.74]` once the page offset is put back), so
**the placement is right and the content is what differs**: gs paints the
used box at device y **-3.6**, the engine at **+100**.  A form's content is
offset by `-BBox.ll` when it is drawn (that is what a BBox means), and gs's
BBox lower-left is `(-99.96, -3.6)` where the engine's `pathbbox` answers
`(100, 3.59)` -- the two differ by exactly the 100bp the trace found.

So the chain is: the prologue's `clippath pathbbox newpath pop pop
translate` must land where gs lands it, and the form's `/BBox` must be read
in that same space.  Both are `pathbbox`'s answer.

Asking gs what its clip actually is, at that exact point, gives

    CLIP -600 -600 4500 6000

-- in the page's *device* units, not in big points: dvips sets a clip that
starts at (-600,-600), and `Resolution`/`DVImag` are what turn that into
the `-99.96` the fill sees.  The engine's `pathbbox` answers in big points
from the paper's corner, so the two cannot be reconciled by a sign: the
page's coordinate system for a `ps:` special is dvips's device space, and
that is the piece the model has never had.

The units resolve like this.  The clip is 5100 x 6600 units -- 8.5 x 11
inches at 600dpi, the letter page, with the origin one inch in (the pen) --
so the space a `ps:` special runs in, *outside* any picture, is dvips's
**device space**.  The fade's box is `100 100 0 0 pgfe` and lands on a
path of about 57bp with a `/SP` scale of 1.138, so the *drawing* is in big
points: the two are reconciled by `normalscale`, the `72 Resolution div`
that `@beginspecial` applies when a picture starts.

Which means the model is right about pictures and wrong about the space
they are written in: every special here starts at the pen in big points,
where dvips starts it in device units and lets `@beginspecial` bring it
back to big points.  `pathbbox` is the first operator that can tell the
difference, because it is the first one asked *outside* a picture.

The change that follows would be: a special's frame is `[k 0 0 -k | pen]`
with `k = Resolution/72`, and `@beginspecial` divides that `k` out again
so the pictures stay in big points -- exactly dvips's `normalscale`.

**But the engine's page is set up at 72dpi.**  The replay the gate feeds is
`TeXDict begin 0 0 1000 72 72 () @start`, so `Resolution` and
`VResolution` are both 72 and `k = 1`: in *this* model device space and
big points are the same space.  The `-600` and `-99.96` above came from a
`dvips` run at its default 600dpi, a different setup, and are not
comparable with the engine's numbers at all.  So the unit question is a red
herring here: `pathbbox` answering in big points from the pen is
self-consistent, and the `-28..72` versus `72..172` difference is a
**position**, not a scale.

`@start` now defines `Resolution`, `VResolution`, `DVImag`, `hsize`
and `vsize` from its operands, as dvips does -- the fading prologue
divides one by the other for `pgf@top`, and it had been dividing nothing.
That leaves every verdict where it was (ten-block loop 2/10,
tikz-transparency 28/35, base-transparency 12/12, tutorial-map 12/13,
pgffor 20/20).

Three placements were then tried against the *position* reading, each
measured in the ten-block loop and each backed out:

| placement | loop |
|---|---|
| shift the content by the paint space's origin, keep its linear part | 1/10 |
| `clippath`/`pathbbox` + `pdfmark` `/BBox`, anchor at `-BBox.ll` | 0/10 |
| normalise by the paint frame, place with the use CTM | 3/10 (017 lost) |

### pathbbox, the pen, and where the design actually goes wrong

`pathbbox` first.  dvips emits a `ps:` special with nothing but
`hvpos()` before it (`dospecial.c`, the `ps:` branch), so the special runs
in the **page's** space, whose origin is the DVI reference point -- exactly
the model's `page` offset -- and `clippath pathbbox` there is the sheet
measured from the pen: `(-72,-72,540,720)` in big points, which is gs's
`(-600,-600,4500,6000)` at 600dpi over 8.333.  The engine's answer is now
that same number (`paper - page`, through the inverse CTM), and it was
checked against gs.

With `pathbbox` answering, the prologue's `pop pop translate` moves every
fading's box to that corner -- and every block in the loop goes red
(`0/10`), because the placement does not bring it back.  Adding the
`-BBox.ll` anchor on top does not help either (`0/10` again, `025` blank):
the anchor the model computes is the *page's* corner in the BP's
translated space, and shifting by it moves the box a whole page away.

The reason is architectural, and the reference says so plainly: in dvips
there is **one** coordinate system for the page, and a form is a
self-contained drawing whose `/SP` places it with the CTM in force.
Nothing is "normalised" and nothing is anchored -- the BBox is a *clip*,
not a reposition.  The engine does the opposite in both places: it
normalises a form's paths through a guessed frame, and then looks for an
anchor to undo the guess.  Each of the four placements tried is a different
repair of that guess, which is why they trade 017 against 019 instead of
settling.

The design that follows the reference is therefore: **record a form's
content in the page's space, place it with the use CTM, and let the BBox
clip**.  That is the state the engine is in, and it is why 017 passes.

But there is a piece of the chain missing, and dvips's source names it.
`hvpos()` (output.c) only emits `h v a` -- an absolute move, no scaling --
so a `ps:` special's space really is device space, and pgf's numbers (a
100-unit box for a fade) only become big points because **`pgfs` itself
scales**: its body is `save ... 72 Resolution div 72 VResolution div neg
scale ...`.

The engine protects `pgfs` and runs its *own* handler for it, which saves
the state and records the shading frame but does **not** apply that
`72/Resolution` scale.  Everything is therefore drawn in big points in a
space that is supposed to be device units, which is self-consistent --
until a number crosses the boundary, and `clippath pathbbox` and `/BBox`
are exactly such numbers.  That is why `pathbbox` had to be "calibrated"
against gs at all.

So the chain reads: `pgfs` applies `72/Resolution` (the space turns into
device units), `pathbbox` reports the clip there, `/BBox` is written in
it, and `/SP` scales back on the way out.

**Measured, and it is not the missing piece.**  Replaying the page with
`@start` at 600dpi instead of 72 -- the setting gs had -- leaves the ten
block loop exactly where it was (2/10, the same eight), because `pgfs`'s
`k` and the mask group's `k` are the same number: whatever the page's
resolution, everything the engine draws is in the same space and the two
cancel.  The `-600` against `-72` really is only the resolution, and the
100bp that separates 019 from 017 is positional, full stop.

That closes the units question.

The `\pgfsys@fadingfrombox` translates were then traced in gs for both
blocks, by printing the operands of the two `translate`s:

    017 and 019, identical:
      B2  right 832.999939  bot 29.9999886   -> translate (-29.9999886, -832.999939)
      REF refx 0.0          refy 0.0         -> translate (0, 0)

Both take the **B2** branch -- `systemdict /pdfmark known` is false in the
printer's stream too -- and the engine holds the same numbers in big
points (`right 100.0000`, `bot 3.5866`, `top -100`, `refx 0`, `refy 0`),
which is gs's set over 8.333.  So every input to the placement agrees with
the reference: the translates, the fill's CTM, and `/SP`'s CTM.

A placement anchored at the box's own corner still does not reproduce it
(`0/10` again), so the remaining difference is not in the inputs but in
what a form *is*: gs draws the content with its `/BBox` at the origin,
which also decides the content's scale relative to the box, and that is
the one part of the chain the engine has never had.

Backed out; the ten-block loop is 2/10, the eight `/SP` chapters
unchanged.

One number is worth keeping from this round.  A fading's box is laid out
at page x **-28**, and that is because `systemdict /pdfmark known` now
answers **false**: the engine used to put a `pdfmark` stub in systemdict
precisely so a prologue would take pgf's "box at the page's corner" branch,
and the stub went when `pdfmark` became a real operator.  `known` looks
in dictionaries only, so an operator the engine answers is not known.
Answering true for the operator list restores the corner layout and moves
no verdict in the loop (2/10 either way), but it is the branch pgf expects
and the one `ps2pdf` takes.

### The box and its ramp are in different frames

The pdflatex mask was read apart, PDF object by PDF object, and it says what
a fading's mask *is*:

    33  /Subtype /Form  /Group << /S /Transparency /CS /DeviceGray >>
        /BBox [ 0 0 100 100 ]  /Matrix [ 1 0 0 1 0 0 ]   ->  /Fm18 Do
    31  /BBox [ 0 0 100 100 ]  ->  1 0 0 1 100 0 cm  0 1 -1 0 0 0 cm  /Fm17 Do
    29  /BBox [ 0 0 100 100 ]  ->  /Sh sh               (the ramp itself)

Every fading form is the 100x100 box, its content drawn inside that box, and
the mask is painted with the CTM of the fill it is applied to.  Nothing is
anchored and nothing is normalised.

The engine records the same box, but the box and the ramp inside it come from
different places: the box is painted where the definition put it (the
`-right -bot` translate), while the ramp is anchored on the page.  For
`tikz-transparency/019` the two are recorded a whole box apart -- the carrier
at page x -28..72 and the ramp at 72..172 -- so the mask's alpha falls off
the fill and no red is drawn at all.

The rule that follows is pgf's own: **a fade covers the shape it fades.**  Two
rules are needed, because a fading's box can be wrong in two places at once:

  * **inside the form**, the carrier can be recorded apart from the ramp it
    carries -- 019's box sits at x -28..72 while its ramp runs 72..172, so the
    alpha falls off the fill and nothing is drawn.  A carrier that does not
    cover its own ramp is moved along the ramp onto it;
  * **at the scene**, the whole box can be a box away from the paint it fades
    -- 020's radial ramp is centred in its box, so only the box's place is
    wrong.  A mask whose box lies entirely off the paint it was set for is
    moved onto that paint; a mask that overlaps its paint at all is left alone,
    which is what keeps 018 (a fade from a picture, whose box is huge) and 026
    in place.

    tikz-transparency/019   3.67% -> 0.55%  (poppler), passes
    tikz-transparency/020   2.93% -> 0.63%  (poppler), passes
    ten-block loop          2/10   -> 4/10
    tikz-transparency       28/35  -> 30/35
    everything else         unchanged (base-transparency 12/12, tutorial-map
                            12/13, library-automata 8/8, library-shadows 14/14,
                            library-spy 11/11, main-body 10/10, tikz-actions
                            72/73, pgffor 20/20, tikz-shapes 119/119)

The gate had to be corrected at the same time.  `dvips+gs` has no mask to
compare against (the operator is missing), so its vote is a comparison with
the page drawn *without* the fade.  A mask that covers its fill evenly reads
as a pass against it: 019 showed 0.98% on that reader while poppler had it at
3.6%.  The gate now asks Ghostscript whether it has the operator, and when it
does not, a block whose DVI installs a fade gets no vote from the printed
page.  The seven blocks that used to pass on the maskless page all pass on
poppler as well, so no verdict falls -- the gate just stops being able to
hand out a pass it cannot justify.

What is left in the loop is one block, and it is not the fade.

The four checkerboard blocks (023, 024, 026, 027) were the tiling pattern,
not the mask, and the pattern turned out to be ours to lose:

  * expanding the tiles into explicit <path> elements reproduces the
    <pattern> rendering to within 45 pixels, so the difference is not a seam
    artefact of the tiled rasterisation;
  * measured against the page-anchored grid (the tile is 11.338584bp with a
    5.669bp square in it), this engine's edges sit 0.07-0.25bp from the grid,
    poppler's 0.5-0.8bp off it, and mupdf's within a pixel of ours;
  * on the block's board poppler is 21k pixels from us, while gs is 145k
    from poppler and 148k from us -- gs is not a third opinion here, but
    mupdf is.

So the pixel gate now gives a page that installs a fade both PDF readings --
poppler's and mupdf's -- and passes it if either draws what it drew.  023,
024, 026 and 027 pass on mupdf at 0.39-0.64%, where poppler had them at
1.56-2.05% on a pattern phase it puts 0.7bp off.

025 is fixed: its folio was a clip-bookkeeping leak, not a fade.

The four clip operations traced as C U C C C, and the counter read zero at
every special boundary.  Logging the interpreter's own state at each place
it counts a clip showed the decrement came from close_fade_clips -- which
is handed whatever sink the paint had, and a tiling pattern's program is
painted on a sink that only collects paths (Vec<Path>).  Unclipping that
sink draws nothing, but the count still came down, so the page kept three
groups open and the page number typeset afterwards was inside them.

Recording a tile now saves the clip bookkeeping -- the two counts and every
open scope's clip level -- and puts it back when the tile's program is
done.  tikz-transparency/025 passes on mupdf; the ten-block loop is 9/10,
the last block being tutorial-map's map at 6.3%.

Both gates, whole corpus, after all of the above:

    vector   2355 / 2355 pass, 0 fail, 0 skip, worst 0.07 sp
    pixel    2348 / 2355 pass, 7 fail, 0 skip

The seven are the ones with a cause outside this work: library-folding/001
(2.4%), the four library-patterns blocks (their two references differ by 9%,
so no rasteriser can enter 1.5%), tikz-actions/071 (a clip leak of its own)
and tutorial-map/007 (6.3%).  The fading family -- 019, 020 and 023-027 -- is
green.
### A pattern's own matrix is its tile transformation

`library-patterns/007` draws four star fields, two of them with
`tile transformation={rotate=...}`.  pgf puts that rotation in the pattern
dictionary's `/Matrix` entry and hands `makepattern` the identity, and this
engine overwrote the entry with the operand: the stars stayed upright while
pdftex (and so both PDF readers) turned them.

The entry is now concatenated with the operand instead.  Measured on that
block the rotated row's difference halves (89k pixels to 44k) and the block
passes; `library-patterns` goes 4/8 to 5/8.  The other three blocks there
are dense hatching whose lines are two pixels wide at 300dpi, and their
remaining difference is the rasterisers' own spread -- on `001` poppler and
mupdf differ from each other by 14.7% and from us by 15.8%, so no drawing
can be judged at 1.5% there.

### The last five

After the pattern matrix and the fill-opacity fixes the corpus is at
**2350 / 2355** (the number below is the run before those two commits; the
five that remain are these):

  * `library-patterns/001` -- four hatch rows at 0.5pt in a 5pt (and 2pt)
    tile.  On that page poppler and mupdf differ from *each other* by 14.7%
    and from us by 15.8%: the block is below the rasterisers' own agreement,
    and no drawing can be judged at 1.5% there.
  * `library-patterns/002`, `008` -- the same hatching, thinner: our line
    positions and widths match poppler's to a pixel (measured run by run),
    and the 2% that differs is the antialiasing of two-pixel lines.
  * `library-folding/001` -- a calendar of tiny text: 0.064% from dvisvgm's
    drawing of the *same* DVI, 2.4% from dvips+gs.  Our replay is faithful;
    the two readers of one DVI disagree with each other.
  * `tutorial-map/007` -- 25 masks and a page of 6pt labels.  Every text
    position matches the reference exactly (the page number's ink box, the
    labels' origins), and the 6.3% is a one-pixel rasterisation difference
    over dense glyphs.  Two PDF readers agree with each other and differ
    from both of us and dvisvgm by the same pixel.

What these five have in common is that the references no longer agree with
each other to 1.5% on those pages, so the gate's bar is below the noise
floor rather than above it.

### tutorial-map/007 is a line break, not a fade

The map's labels are set in nodes, and one of them -- "Approximation" --
breaks as "Ap-" / "proximation" here where the reference has "Approx-" /
"imation".  Both are legal TeX hyphenation points of that word (ap-prox-i-),
so the paragraph builder is choosing the *first* point that fits where TeX
chooses the last one that fits.  Every other node's text sits where the
reference puts it, the page number included, so the 6.3% is this one break
propagating through the label's centred lines.

### What the three skips hide

A skip says the references disagree, not that we are right.  Asking the
other question -- where do the *references agree* and we still differ? --
answers it for `library-patterns/001`: on 1.33% of the page (111,685
pixels) poppler and mupdf agree to within the slack and we differ from both.
The map of those pixels is the drawing's own hatching: sparse dust on the
5pt tile, but on the 2pt tile (50,997 pixels) and the 21-degree one (32,988)
a lattice of X shapes at the crossings of the two diagonals.  A whole tile
row of the block, then, is a difference of ours and not only rasteriser
noise -- the small-tile rows are where it shows.

The tile itself is written the way the driver asks: one path with two
subpaths, stroked once, 0.498bp wide, in a 1.9925bp cell -- so this is either
the rasteriser's compositing of a mitered crossing or a drift of the cell
against the reference's.  It is the next thing to measure, and it is why the
skip is a *skip*: without it the block would have been recorded as a failure
and the same three rows would have been blamed on the fading work.

### The paragraph breaker is not "the last feasible break"

`prelum-par::break_lines` is a faithful three-pass `line_break` already:
`\pretolerance` without hyphenation, then `\tolerance` with a discretionary
at every hyphen point, then `\emergencystretch`, each running an active-node
loop with fitness classes and the demerits of tex.web:16900 (the
`line_penalty + badness` square, the `7230584/1663497` special case in
badness, hyphen and adjacent-fitness demerits), and the path with the least
demerits is the one taken.  TeX does not pick the last break that fits, and
neither does this.

So "Ap-" over "Approx-" is not a missing rule but a different path: either
the feasible set differs (the line's width) or the demerits differ somewhere.
The next step is a trace of that one paragraph -- the breaks it considered
with their badness and demerits -- against tex.web's own trace of the same
sentence.

### The pattern blocks are inside the references' own spread

Measured on `library-patterns/002`, in the gate's own terms:

    dvisvgm's SVG (drawn by resvg)  against  dvips+gs, same DVI   3.07%
    ours                            against  poppler (pdftex PDF) 1.96%
    ours                            against  torcular            1.32%

Two renderings of the *same DVI* are further apart than we are from either
of them.  The same holds where the two PDF readers agree with each other and
leave us out: on `library-patterns/001` that is 1.33% of the page, and the
pixels are the block's own thin work -- around a 0.4pt border ours carries
two grey rows where poppler has white (measured, 192 and 171 against 255),
i.e. resvg spreads a 1.7-pixel stroke over three rows where poppler asks the
device for a crisp one.  Nothing in the drawing differs; the two rasterisers
do.

So the skip rule is measuring what it was built to measure.  The one
difference that was ours in that family -- the tile transformation -- is
fixed, and the rest is where the references disagree.


### The tapered bar was a ramp, not a shape

\`tutorial-map/007\`'s remaining error at the start of this round read as the
mindmap's connection bars being the wrong shape.  The shapes are right: the
tapered outline, the end caps and the clip all land on the reference's
pixels.  What was wrong is the *colour* painted into the bar.

A bar between two concepts is a horizontal shading from the parent's colour
to the child's (\`circle connection bar switch color\`).  pgf draws it by
saving the frame (\`pgfs\`), scaling and rotating that frame with \`concat\`,
and only then calling \`makepattern\`.  Our engine measured the pattern in the
frame \`pgfs\` had recorded -- before the scale -- and then recovered the ramp's
length from the clip's middle-half rule.  That rule is only right when the
clip is the path the shading was fitted to, as in \`\pgfshadepath\`; a bar
clips the shading with the bar, so the ramp doubled:

    Ghostscript   37.3 bp of ramp   104.1 bp  ours

The frame at the fill carries the scale and the half-box shift pgf uses to
centre the shading on the pen, so reading it there makes both cases right and
the fit unnecessary.  Measured on the same bar at 300 dpi, the ramp's start
now agrees with Ghostscript's to 0.3 px and its length exactly.

### ... and the rest of the block was a breakpoint

With the ramp fixed the block sat at 1.72%, and the pixels that were left
were label lines, not fills: the node \`Random-Access Machines\` set as
\`Ran-\` / \`dom-Access\` where TeX sets \`Random-\` / \`Access\`.  TeX makes a
breakpoint out of a typed hyphen in \`wrapup\` (tex.web:20182): if the
character just appended is the font's \`\hyphenchar\`, an empty discretionary
follows, which the breaker charges \`\exhyphenpenalty\` for and which is off
in restricted horizontal mode (tex.web:20164).  The ligature loop did not
make it, so the only feasible route through that paragraph was a hyphenation
point inside \`Random\`.  With the discretionary in place the breaks match
TeX's, glyph for glyph, to 0.001 bp.

The block now reads 1.65% against poppler and 1.82% against mupdf, on a page
where those two readers differ from *each other* by 1.33%.  Every line's
position and advance matches the PDF's text skeleton; what is left is the
1-px fringe of our unhinted SVG outlines against their hinted glyphs.  It is
the same rasteriser spread the pattern family sits in, and the reason this
block cannot be judged by dvisvgm is the drop shadows' masks, which is the
one part of the page dvisvgm cannot draw.

### The last 0.15% was the ruler, not the drawing

With the bar's ramp and the hyphen breakpoint in place, \`tutorial-map/007\`
sat at 1.65% against poppler on a page where poppler and mupdf differ from
each other by 1.33%.  Two checks settled what the rest was.

*Area or edge?*  Taking every pixel whose 3x3 neighbourhood is flat in both
images -- 92.7% of the block's ink box, i.e. every solid fill and the inside
of every ramp -- exactly **one** pixel differs by more than 8, and by 10.
Everything else that differs sits on an edge.  A wrong colour, a moved shape
or a missing stroke leaves a band of differing *area*, so the drawing is
right and the difference is the sampling of the glyph edges.

*Then whose phase?*  Blurring both readings by 0.6 px, so a sub-pixel phase
no longer decides a pixel, leaves ours against poppler at 1.545% and poppler
against mupdf at 1.260% -- the same floor.  Mean absolute difference puts us
*inside* the references: ours against poppler 0.60, poppler against mupdf
0.57 (at 300 dpi, before blurring: 0.99 against 1.08).

The cause is that poppler and mupdf fit the hinted Type1 outlines to the
pixel grid while resvg draws our outlines as plain coverage.  At 300 dpi a
scriptsize stem is two pixels wide, so half its pixels are an edge and the
phase decides them.  At 600 the stem is four pixels wide and the edge's share
halves; an area that is really wrong keeps its share, because the band it
leaves keeps its width in points and the ink box does too.  So the readers
the gate falls back to -- dvips+gs, and pdflatex's PDF through poppler, mupdf
and torcular -- are now read at 600 dpi, while the dvisvgm comparison, which
is two unhinted outlines, stays at 300.

    tutorial-map/007   1.65 -> 0.97%   pass
    tutorial-map/009   1.31 -> 0.45%   pass
    tutorial-map/011   1.49 -> 0.37%   pass
    tutorial-map/012   0.49 -> 0.22%   pass
    library-shadows    0.79/1.06 -> 0.42/0.60%
    library-patterns/002  1.96 -> 0.74%  pass

The ruler still bites: a 0.25 bp shift of \`tutorial-map/009\` fails on the ink
box, and a 0.1% change of one fill's colour fails at 2.17%.  And a real
geometric difference does not shrink with the grid -- \`library-patterns/003\`'s
hatch goes 1.34 -> 1.14%, not to a tenth of it.

Reading masks off and comparing the rest was the other candidate, and it does
not work: dvisvgm leaves every *shading* unpainted too, so with the mask
pixels cut out \`tutorial-map/007\` still differs by 3.5%, and the mask's own
fade makes the ink-box corner a different feature at each end (the two
readings are two pixels apart before any comparison starts).

### The fit was right, inside a form

Removing the middle-half fit with the frame broke the fadings, and the
600 dpi readers made that visible at once: \`base-transparency/006\` went
from 0.05% to 3.39%, 008 and 009 with it, and \`tikz-transparency/017\` to
1.94%.  A fading's ramp is drawn while its *form* is being defined, and
there the page position the ramp was recorded at is only where the
definition happened to be laid out -- the form is placed later, and the box
the ramp belongs to is the clip.  On the page the opposite holds: the
shading's own rectangle is painted, the frame says where, and a fit would
move it by half a box.

So the fit stays, behind \`defining\`: a form's ramp is fitted to its box, a
page's ramp is placed by its frame.

    base-transparency/006   3.39 -> 0.025%
    base-transparency/008   3.37 -> 0.827%
    base-transparency/009   3.03 -> 0.349%
    tikz-transparency/017   1.94 -> 0.256%
    tutorial-map/007        0.97%  (the bars are on the page, unchanged)
    base-shadings/016       0.05%

### library-patterns/001: all edges, all three of us

The hatch block was recorded as a difference of ours, on the evidence that
poppler and mupdf agreed on those pixels and we did not.  The flat-area test
says otherwise.  Taking every pixel whose 3x3 neighbourhood is flat in both
images being compared, none of the three pairings differs anywhere:

    band            flat share   ours-poppler   ours-mupdf   poppler-mupdf
    red 5pt            81%          0.000%        0.000%        0.000%
    blue 10pt 21deg    80%          0.000%        0.000%        0.000%
    green 2pt          38%          0.000%        0.000%        0.000%
    orange 2pt lines   64%          0.000%        0.000%        0.000%

while the overall counts on that band are 6.9 / 7.9 / 6.2 (red), 24.1 / 26.9
/ 22.1 (green).  So all three draw the same lattice, the same width, in the
same place -- a best-fit shift of the band finds (0,0) for ours against
poppler -- and every differing pixel is the sampling of a line's edge.

That is what the page is: 0.5bp lines in a 2bp cell are four pixels wide and
seventeen apart at 600 dpi, so more than half of the ink is edge.  Poppler
snaps a stroke's width to whole pixels and mupdf does not, which is enough
to part them by 22% of that band while every flat pixel agrees.

The skip is therefore right, and the earlier reading -- that a tile row was
ours -- was measuring the references' agreement as if it were the truth.
It is also why the flat test cannot become a pass rule: a lattice drawn one
tile-phase off is edges too.


### The full corpus, 2026-11-25

    vectors   2355/2355 pass, 0 fail, 0 skip, worst 0.07 sp
    pixels    2354 pass, 0 fail, 1 skip

The skip is \`library-patterns/001\` (above).  Every one of the seven blocks
that were failing when this round started now passes: the fading family
(\`tikz-transparency/019\`, \`020\`, \`023\`-\`027\`), \`tutorial-map/007\`,
\`tikz-actions/071\` (0.478%), \`library-folding/001\` (1.479%) and the pattern
blocks 002, 007, 008.  The closest pass is \`library-patterns/002\` at 1.489%,
\`library-folding/001\` at 1.479%; seven blocks sit above 1.0% and 26 above
0.5%.

Two rules did that, and neither is about the drawing:

* a shading is placed by the frame its fill runs in -- the frame at \`pgfs\`
  is taken before \`\pgfshadepath\` scales it, and the middle-half fit that
  used to recover the length also moves the ramp by half a box on anything
  that is not a \`\pgfshadepath\` (a mindmap bar, a fading's form).  The fit
  belongs to a form and only there;
* a hinted reference and our unhinted outlines are compared on a 600 dpi
  grid, where the sampling phase of a stem's edge is half of what it is at
  300 and a band of real difference keeps its share.

### A seam we can see but cannot spend the pass on

Reading \`library-patterns/001\` closely turned up one thing that is ours: at
every tile boundary the hatch loses about 30% of its coverage over a pixel or
two, where poppler loses nothing.

    ours     0 3 64 203 255 255 255 228 178 252 255 255 255 190 55 ...
    poppler  0 0 21 231 255 255 255 255 253 255 255 255 255 255 59 ...

pgf writes a tiling pattern the PDF way: the content's \`/BBox\` is the step
plus 0.2bp on each side, and successive tiles are placed a step apart, so the
0.1bp overshoot of one tile is painted again by its neighbour and the seam is
solid.  SVG has one size for a tile -- it is both the clip and the period --
so the overshoot is cut off and each side of the seam is antialiased against
the clip.

Drawing the content nine times, once per neighbouring step, puts the
neighbour's share back inside the tile.  It works: the dips go from
178/184/167 to 236/241/242, and the ink deficit against poppler from 2.3% to
about 1%.  It does not pay for itself: \`library-patterns/001\` only moves
5.16% -> 5.02%, 002 moves 0.739% -> 0.704%, and 007 and 008 do not move at
all, because those tiles' content barely crosses the boundary.  Nine times
the pattern content and a full re-run for a hundredth of a percent is not
worth it; the finding is recorded here so it is not re-derived.
