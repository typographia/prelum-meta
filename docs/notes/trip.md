# trip.tex: the frontier

M0's exit criterion is "trip.tex reaches the first divergence, and that
divergence has a written explanation".  This is that explanation, kept current
as the frontier moves.

## Reproducing

```sh
cd prelum && cargo test -p prelum-expand --test interp -- --nocapture
```

`trip_dumps_at_line_92` runs the interpreter over `trip.tex` and asserts that
it dumps; `trip_dumps_and_the_dump_carries_the_second_pass`, in
`prelum-format`, loads that dump into a fresh engine and runs the rest of the
file to the end.  Both skip themselves when `refs/` is not checked out.

## The starting point

The CLI and the tests start from `CatcodeTable::plain()` — INITEX's table plus
the first twenty lines of `plain.tex`.  This matters: `trip.tex` opens with
``\immediate\catcode `{ = 1`` precisely because INITEX does *not* make `{` a
brace.  From `plain()` that assignment is a no-op; from `initex()` the first
divergence would be that very `{`, at byte 81, line 2, column 21.

## The frontier

**The end of the input: the transcript is the frontier.**

The first pass still dumps at line 92.  The second pass, loading that dump,
now runs `trip.tex` to its last line.  Three things closed the way there:

- `\-` is a primitive, not a plain.tex macro: it appends a discretionary
  whose pre-break list is the current font's hyphen (tex.web:21399).
  `trip.tex` uses it at line 248.
- An undefined name is reported as "Undefined control sequence" and
  skipped (tex.web:22915).  The engine used to stop the run on one, which
  made an undefined active character at line 294 the wall.  Stopping was a
  frontier marker while primitives were missing; every primitive is
  implemented now, and TeX itself recovers, so the marker is gone.
- A `$` with no group left drops the token ("Extra $", `off_save` at
  `bottom_level`, tex.web:20661) instead of being pushed back and read
  again for ever.  `trip.tex` reaches that state on line 294 through its
  deliberately unbalanced braces.

Reaching the end is not passing trip: trip.tex is written to provoke a
specific transcript.  The reference `trip.log` has 182 `!` blocks, 168 of
them complaints and 14 `! OK.` lines from `\showbox`/`\showlists`; the second
pass of this engine reports 93 `!` lines (83 diagnostics and 10 `OK`s).  The
log is in
`refs/engines/texlive-source/texk/web2c/triptrap/trip.log`.  Compare the
second pass's complaints with `PRELUM_TRIP_DIAGS=1 cargo test -p
prelum-format --test format ... -- --nocapture` — normalising away the `.`
that TeX's `error()` appends to every line — and `PRELUM_TRIP_TRACE=<path>`
writes the whole transcript, so the `% t=` lines of `\tracingpages` can be
diffed against trip.log's.  That diff is what located the page builder's
measure-before-break order (2026-11-08).

The first fourteen complaints now agree with trip.log:

1. `Bad number (-7)` — `scan_four_bit_int` (tex.web:8643) reports both a bad
   stream number and a bad math family; the engine used a separate "Bad
   stream number" wording.
2. `Missing number, treated as zero`.
3. `Insertions can only be added to a vbox` — the `\box<n> is an \hbox`
   detail is help text, not part of the `!` line (tex.web:19398).
4. `Infinite glue shrinkage inserted from \skip100`.
5. `OK` — `show_whatever` falls through to <Complete a potentially long
   \show command> for `\showbox` and `\showlists`, which prints `! OK.`
   (tex.web:23729); `\show` and `\showthe` goto `common_ending` and do not.
   These are not errors, so they live in an ordered `complaints()` channel
   rather than in `diagnostics()`.

`\box255 is not void` is now reported too: `fire_up` checks that the
register is void before it stores the page (tex.web:19772), and the end of
an output routine checks that the routine emptied it (tex.web:19966).

Two page-builder details moved the frontier from the sixth complaint to the
fifteenth:

* A glue that waits for the next box is measured when a penalty arrives:
  `append_penalty` calls `build_page` (tex.web:21251), so the `\vskip`
  before a penalty joins the total before that penalty's break is costed.
  Without this the `\vskip 1000pt` on line 150 was invisible to the
  `\penalty-333` behind it, the page looked 4.5pt overfull instead of
  1005pt, and no page fired there — the next complaint was the dimension
  error from line 151.
* `\vsplit` writes its register at the level the box already has
  (tex.web:19063): the old box is not saved, and a save an earlier
  `\setbox255=\copy255` made is not superseded.  The output routine ends
  with the page back in `\box255`, which is what makes TeX report
  `Output routine didn't use all of \box255`.

**The frontier is the display that will not end.**  The first thirty-one
complaints agree with `trip.log`, which includes the three `Math formula deleted`
blocks: `after_math` checks the fonts before it looks for the second `$`
of a display (tex.web:22413), and checks them once more for the equation
number (tex.web:22422), so a display with `\eqno` reports the deletion
twice.  The harness also grew a file system: `trip.tex` writes
`tripos.tex` with `\openout` and three `\write`s, closes it inside a
`\shipout` and `\input`s it again at line 211, and the test's
`TripFiles` map serves both directions, so the "I can't find file
`tripos'" that used to end the comparison is gone.  Font messages now
name the size TeX names ("Font ?=xyzzy at 10.0pt not loadable") and an
improper `at` size is reported while it is scanned, before the file is
looked for (tex.web:23392).  `\the`'s error names the token now, "You
can't use `math shift character $' after \the" (tex.web:8597), and a
backtick before a multi-character control sequence is "Improper
alphabetic constant" with the value `0` and the token read again
(tex.web:8746).  A `\begingroup` is now a group of its own (code 14,
tex.web:5884): only `\endgroup` closes it, a `}` in one is "Extra }, or
forgotten \endgroup", and `\currentgrouptype` answers 14 -- which
LaTeX's `\@endpetrue` reads to carry the end-of-paragraph flag past a
list.  A `$` inside a `\left` body inserts `\right.` and reads the `$`
again (off_save, tex.web:20687).  `off_save` is now one routine
(tex.web:20659) that every caller shares, and `\halign` uses it too: a
display holds an alignment only when the `$` level is the current group
(tex.web:21625), so `\begingroup\halign` inserts `\endgroup` first and
reads the `\halign` again, which is what `trip.log` shows.

The next line parts company inside the alignment: `trip.log` reports
"Missing number, treated as zero" and "Improper \setbox" from
`\global\setbox=` on line 253, while the port says the display has no
closing `$$` and then "A <box> was supposed to be here".  The display's
state after an alignment has been spliced into it is the question now,
not the messages.

The page traces put the first difference on the first page's break costs:
`\insertpenalties` (`c` in the `% t=` lines) stays at -50 where TeX goes on
to -5, and the engine then splits `\insert100` where TeX does not
(`% split100 to 535.3,267.7 p=-100` against no split).  The -50 is the
document's own doing: trip.tex line 131 says `\insertpenalties=-50`.  On
the next page build TeX adds 45 to it and the port adds nothing.  Class
100 floats with `\floatingpenalty=100` and class 200 with 3, and no split
is traced in between, so neither of the two places that write the counter
accounts for 45 yet.  `\holdinginserts` was part of the picture and is
fixed: with it positive the page builder used to fill the class box, where
TeX leaves the node in `\box255` and counts nothing (tex.web:19759); that
did not move these costs.  A split adds `float_cost` of a
later insertion of the same class (tex.web:19610) or the penalty at the
break in the insertion's own vlist (tex.web:19677); both are implemented,
so what differs is *which* insertion the class split and where its
`vert_break` landed.  The goal height of the page that follows is
918.56927 against 924.23029, which is the same 5.66pt question seen from
the other side.  Beyond the page builder come differences in the math-font
section: TeX deletes three formulas with `Math formula deleted: Insufficient
extension fonts` (twice) and `Insufficient symbol fonts` (once), where the
port sets them.  Both `Infinite glue shrinkage found in a paragraph`
(`check_shrinkage`, tex.web:16281) and the vertical-mode `\valign` were
missing and are in.  The deletions need the check in
`after_math` (tex.web:22433); a first attempt at it deleted every formula
in the unit tests, whose fixtures load no symbol font, and pdftex did not
report the error in a minimal document either, so it was put back until
what gates the check is understood.  Two messages now carry the detail
TeX's do: `Improper `at' size (-10.0pt), replaced by 10pt` names the size
it rejected, and `Font \mumble=mumble not loadable` names the control
sequence `\font` was defining as well as the file.

The seven `Misplaced alignment command`s that used to sit here were a
`\valign` in vertical mode: TeX puts the token back and starts a
paragraph (tex.web:21104) so the second reading is `hmode+valign`, and the
port was dropping it.  That is fixed, and with the paragraph-shrink check
the complaints went from 98 to 92.

What follows is the history of how the frontier moved here.

Lines 76-78 are the alignment the note used to stop on: `\valign{#\cr ... \cr}`
inside an `\hbox` is built -- its preamble scanned, its one column packed and
its rows stacked in a vbox -- then an entry is set, box 0 is unpacked into it
with `\unhbox0`, and `\showlists` prints the nest.  Line 79's `\showbox0`
prints the box itself, so the wall is now `\dump` rather than a way of looking
at the page.

Line 22 loads a font: `\font\trip = trip\relax` scans the target `\trip`, an
optional `=`, the file name `trip` (the space ends it), and then sees `\relax`,
which is neither `at` nor `scaled`, so the design size recorded in the file is
used.  The TFM is parsed by `prelum-font-tfm` and `\trip` becomes a font
identifier.  The engine does no I/O of its own: the host hands it the bytes
through `FontSource`, which keeps the core wasm-ready and leaves path lookup to
the CLI.

Line 23 begins `^^?trip`: line 20 made DEL an escape character, so that is
`\trip`.  Executing a font identifier is a `set_font`, not an expansion: it writes the
current-font slot, which the save stack restores (`spec/curfont.allium`).  The rest of the line loads
`\smalltrip=trip scaled 500`, the same metric file at half size.  `scaled n`
keeps `design*n/1000` scaled points, and every fix_word is rescaled with TeX's
staged `store_scaled` (`tex.web:11124`) rather than a single multiply, because
the intermediate truncation is part of what the format means.  Line 24 then
gives that font a twenty-second parameter, globally.

Line 25 fills the math font table: `\textfont2`, `\scriptfont2` and
`\scriptscriptfont2` are three arrays of sixteen families in the eqtb, not
registers, and each holds the font number `\font` produced.  Assigning one is
an ordinary eqtb assignment, so a group restores it and `\global` beats the
group; reading one with `\the` inserts the identifier `\font` defined, not
the file name and not the alias the assignment used; and
`\fontdimen22\textfont2` reaches the font in the slot, because the font
scanner accepts a math font.

Line 21 also still runs: `\fontdimen12\nullfont=13pt` gives the null font a
twelfth parameter, because the last font loaded may grow (`tex.web:11286`), and
the test asserts the value.

Line 26's first token was the wall until the four interaction modes were
bound.  They exist to change how TeX reports errors, and this engine has no
interactive loop: it collects diagnostics and keeps going, so the mode is
recorded and nothing else.  The line then does what trip.tex wants it to:
`\lccode256-0` reports "Bad character code (256)" and uses 0, and
`\mathchardef\a="8000` reports "Bad mathchar (32768)" and makes `\a` zero
before the `\def` on the same line redefines it.

Line 27 is a trap that does not spring: `\font\rip=trip\a` looks like a font
at `scaled 32769`, but line 16 made `E` catcode 12, so the keyword scanner
reads `SCAL`, not `scaled`, and gives up.  `\rip` is therefore `\trip` at
its design size, which is what the comment says, and the leftover `ED 32769`
is typeset as characters.  Line 28 sets `\skewchar\rip` to a backtick-B and
defines `\countz` as `\count0`; the bare `\countdef` reads `\def` from the
next line, reports "Missing number" and uses zero, as in TeX.

Line 29's `\toksdef\tokens=256` reports "Bad register code (256)" and means
`\toks0`, which is what trip.tex expects.  Line 30 reads the current font and
the page dimensions: `\showthe\font` prints `\trip`, which line 23
selected, and `\showthe\pageshrink` and `\showthe\pagegoal` print 0.0pt
and 16383.99998pt.  Those are the empty page's values: while no page has
begun, TeX does not read `page_so_far` at all and reports max_dimen for the
goal and zero for the rest (`tex.web:8497`).

Line 31 loads `\bigtr^^@p` at 20pt — the control word contains a NUL, which
line 20 made a letter — and puts it in `\textfont3`.  Line 32 is the glue that
the conditionals were built for.

Line 32 is `\skip200 = 10pt plUs5fil\ifdim\hsize<\hsize\fi lllminus 0 fill`,
and it is the reason conditionals now live in the expander: `\ifdim` sits in
the middle of the `fil` keyword, and only a scanner that *executes* a
conditional can see the `lll` that follows.  The glue itself works now
(`spec/glue.allium`): the line scans as 10pt plus 5filll minus 0fill, which is
5.0filll of stretch.

Line 33 is the list builder (`spec/lists.allium`):
`\setbox200=\vbox{\hrule\vskip\skip200}` opens a box group, switches to
internal vertical mode, appends a rule whose width is running and whose height
is the default 0.4pt, appends `\skip200` as 10pt of glue, packs the list to a
height of 681574sp (0.4pt + 10pt) and a width of 0 because the rule is
running, and stores it in register 200.  `\wd200-2pt` then overrides the
width; the test checks the stored node list, not only the dimensions.
`\setbox100=\hbox{A}` resolves the character through the current font's TFM,
so the hbox holds a glyph of the trip font and is 2pt wide.

Lines 34-37 are the arithmetic, and they work too (`spec/arithmetic.allium`).
Line 34 gives `\skip100` the value -18pt plus 2fil minus 10fil, where the 2
comes from a catcode query in the middle of the keyword.  Line 35 advances it by
`\skip200`, so the stretch becomes 5filll — the higher order wins — and sets
`\count33` to -196608, which is -3pt in scaled points.  Line 36 divides by
that and line 37 multiplies back, leaving -6.0pt plus 3.0filll minus 9.0fil,
which is what the comment on line 37 says.  `\divide` truncates toward zero,
which is why the width goes through 2sp rather than 3sp.

Lines 42-49 are the glue and dimension parameters (`\lineskip`,
`\baselineskip`, `\parskip`, ...), and they work now
(`spec/parameters.allium`).  The block is run verbatim by
`trip_parameter_block_lands`, which pins the values in isolation: `\belowdisplayskip 3pt plus 44pt minus\baselineskip` takes
the width of `\baselineskip`, and `\belowdisplayshortskip -\count33sp plus
46pt` is 0pt plus 46pt, because `\count33` is zero in that fragment.

Lines 51-53 are the mu glue parameters, and they work now
(`spec/muglue.allium`): `\thinmuskip 1mu plus 2fill minus 3mu`,
`\medmuskip 2mu minus 3mu` and `\thickmuskip -4mu` print as 1.0mu plus
2.0fill minus 3.0mu, 2.0mu minus 3.0mu and -4.0mu.  A mu is stored like a
point, so `\dimen0=\thinmuskip` reports "Incompatible glue units" and keeps
the numbers.

Line 55 is `\everypar{...}`, and it works now (`spec/tokspar.allium`):
the list is stored unexpanded and `\the\output` on line 60 reads an empty
list.  `\show` prints a token parameter as its own name, so the harness
checks the list through `\showthe` instead.

Lines 58-60 are `\def\weird#1{...}` and the `\message` that calls it, and
they work now (`spec/string.allium`): `\string` reads one token unexpanded and
inserts the characters that print it, so `\weird\one` builds the name
`\one \csname` out of `\string\one` and `\string\csname`.  That needed
`\csname` to read its characters with `get_x_token`, which it now does, and
`\edef` (used at line 338) is `\def` with the body expanded as it is scanned.
The block is run verbatim by `trip_weird_builds_its_name`.

Line 60 is `\message{\the\output\weird\one on line \the\inputlineno}`, and it
runs whole now: `\inputlineno` is the line counter of the innermost file
(`spec/interp.allium`), so the message ends "on line 60".  `trip_line_60_message_lands`
checks the line without the page builder.

Lines 61-71 are plain eqtb assignments: the penalty parameters, `\mag`, the
delimiter and `\showbox` parameters, the tracing switches fed from `\day` and
`\year`, and `\chardef\nul0` with `\def\0{\nul}`.  Line 71 defines `\?` as a
character, maps `A`, makes `\^^bb` a copy of the letter `b` with `\let`, and
sets `\hyphenchar\trip`.  Nothing there needs a new subsystem.

Lines 72-75 enter the hyphenation data (`spec/hyphen.allium`).  Line 72
sets the language to -1, which is language 0, and `\hyphenation\relax{...}`
works because `scan_left_brace` allows `\relax` before the brace; the word
is assembled from letters, hyphens as positions, a `\chardef` character and
`\char` with a backtick, and `\^^bb` is the letter b because line 71 let it
to one.  Line 73 defines `\\` as skip 8 and gives it 0.01015pt, and line 74's
`\patterns{\the\\}` therefore scans the characters of that value: the two
"1"s are letters, because line 72 gave them an `\lccode`, and only the full
stop is reported.  Line 75 sets the language to 256 (again 0) and enters
patterns that produce a `\?` character command, which `\patterns` refuses,
and a duplicate: 0B2B0 is the same pattern as bb1 once `\lccode` has made B
a b.

Stopping is deliberate (`spec/interp.allium`, rule
`AnUnimplementedPrimitiveStopsTheRun`): skipping would mean guessing the
primitive's arity, and a wrong guess corrupts the token stream silently.  A
stop makes the frontier a fact instead of a guess.

## The divergence this note was written for

**Line 4, column 40, byte 158** — the `$` inside `\gdef\dol{$}` — *was* the
first divergence while only L0 existed.  Two tokens earlier, ``\catcode`$`` set
`$` to catcode 13, so in TeX it is an **active character**; L0 has no
interpreter, so its table never changed and it reported `math_shift`.

With the driver in place the assignment is executed, the group restores it
afterwards, and the token inside the body is active — as in TeX.
`trip_dol_body_holds_an_active_dollar` asserts exactly that.

The same cause produced the second divergence: line 20 is
``\catcode `\^^? = \badness``, which makes DEL (0x7F) an escape character, so
line 23's `^^?trip` is `\trip`.  The value is `\badness`, which is zero at
top level — that is its value in TeX before any paragraph exists — so the
assignment evaluates without a paragraph builder.  Both reductions
(`^^?` → DEL, and `^^A` → 0x01 on line 18) are the two cases a naive `^^`
implementation gets wrong.

## What now agrees

Everything through line 91, including the iniTeX branch of the `\ifx` on line
11 and every assignment in it:

| Line | What it establishes |
|---|---|
| 1 | a comment runs to the end of the line; the endline character goes with it |
| 2 | `\immediate`, `\endlinechar=13` |
| 4 | `\catcode` inside a group, and inside a `\gdef` body where it must not run |
| 8 | `\outer\xdef`: the body is expanded at definition time |
| 10 | ``\defaulthyphenchar=`-``, `\defaultskewchar=256` |
| 11 | `\ifx\initex\undefined` — true, so the branch is taken |
| 12-20 | twelve `\catcode` assignments, including ``\catcode`U=\catcode`#`` (a query) and ``\catcode `\^^? = \badness`` |
| 21 | `\fontdimen12\nullfont=13pt`: the null font grows to twelve parameters |
| 22 | `\font\trip = trip\relax`: a font loaded from a TFM at its design size |
| 23 | `^^?trip` selects it (DEL is the escape character); `\smalltrip` is the same file at `scaled 500` |
| 24 | `\global\fontdimen22\smalltrip 7pt`: a real font's parameter is set globally |
| 25 | `\textfont2`, `\scriptfont2` and `\scriptscriptfont2` fill family 2 of all three tables |
| 26-30 | the interaction modes, the two out-of-range codes, the bare `\countdef`, the selected font, and the empty page's two dimensions |
| 31 | `\font\bigtr^^@p=trip at20pt`: a name containing a NUL, and `\textfont3` |
| 32 | the glue the conditionals are for |
| 33 | `\setbox200=\vbox{\hrule\vskip\skip200}` and `\setbox100=\hbox{A}`: a box group, a running rule, and a glyph resolved through the TFM |
| 34-37 | the arithmetic that turns `\skip100` into -6.0pt plus 3.0filll minus 9.0fil |
| 42-49 | the glue and dimension parameters, including `\belowdisplayskip ... minus\baselineskip` |
| 51-53 | the mu glue parameters |
| 55-60 | `\everypar`, `\weird`, `\message`, `\inputlineno` |
| 61-71 | penalties, `\mag`, delimiter and show parameters, tracing switches, `\chardef` and `\let` |
| 72 | `\hyphenation` after a `\relax`, with a `\chardef` character and `\char` in the word |
| 73-75 | `\patterns`, including `\the\skip8` expanded into pattern characters and a duplicate pattern |
| 76 | `\valign` inside an `\hbox`: a preamble, a row, and the box the alignment packs |
| 77 | an alignment entry, `\unhbox0` splicing the box line 76 stored into it, and the `\language` assignment before `\noboundary` |
| 78 | the rest of that entry, `\patterns` in horizontal mode (INITEX accepts it), and `\showlists` |
| 79 | `\showbox0` prints the box line 76 built, and `\hyphenchar` is set on the font |
| 80-84 | the show limits, the hyphen minima, `\nulldelimiterspace`, `\mathcode`, and a dimension assembled out of nested conditionals |
| 85-86 | `\overfullrule` and `\voffset` |
| 87-89 | a recursive macro: `\sh` grows `\a` by `\xdef` until `\count4` passes ten |

The test checks the resulting table directly: `{`, `}`, `&`, `$`, `%`,
`#`, `U`, `^`, `|`, `~`, `*`, `E`, `\@`, 0x01, 0x00 and 0x7F all
have the catcodes TeX would give them.

Paragraphs are not part of this list.  Everything trip.tex writes before the
wall sits inside an `\hbox`, where the mode is restricted horizontal, so the
builder is never asked for a line break; it has its own spec,
`spec/par.allium`, and its own referent — `pdftex`'s `\showbox` of a probe
paragraph, which the box tree matches line for line.

## What this does and does not establish

It establishes that the interpreter reads and acts on the first ninety-one
lines of `trip.tex`, and that the first place it disagrees with TeX is a primitive it
does not implement rather than a defect in what it does implement.

It does not establish that those lines are *correct* in TeX's sense.  The
referent for that is the web2rust translation (W2), which does not exist yet;
the tests here encode what `tex.web` says, checked against `pdftex` where the
two could differ.

## The replay harness that was rejected

A text-only replay harness was considered and rejected (2026-11-01).  The plan
was to pattern-match `\catcode`/`\endlinechar` assignments textually, apply
them, and walk the whole file without an interpreter.  It stalls at line 20:
the value there is `\badness`, a register, so the harness would have to
evaluate registers — at which point it is an interpreter with a hard-coded
subset.

That is not a smaller version of the real interpreter; it is a different program
that shares its input, because a shim matches token *sequences* while an
interpreter executes tokens in *order* and dispatches on meaning.  Nor is it
cheaper: the same few hundred lines spent on the driver buy something permanent.
And its product — a token dump — has no independent referent, so it can freeze a
bug but not find one.  It also has to know that `\catcode` inside a `\def`
body is not executed now (line 8) but `\catcode` inside a group is (line 4),
which is the definition scanner, i.e. L1 again.

So the frontier moves by building L1, not around it.  `prelum-expand` now has
the eqtb, the save stack, `\def`/`\let`/`\global`, macro calls with
parameters, `\csname`, `\expandafter`, the driver that executes assignments
and conditionals, the register file, `\fontdimen`, `\string`, `\edef`,
`\romannumeral`, `\uppercase`/`\lowercase`, `\noexpand`, `\meaning`,
`\aftergroup`, `\afterassignment`, `\if`/`\ifcat`/`\ifodd`/`\ifcase`,
`\inputlineno`, active characters, `\escapechar`, and the printer — `\the`, `\number`, `\message`, `\show` and
`\showthe`.  Font loading is now the L2 crate `prelum-font-tfm`, and `\font`
is the L1 primitive that calls it.

That last point is worth stating plainly: the wall moved from a file to a
primitive.  Lines 22-24 load and select real fonts; line 25 is the math font
table, which is an eqtb structure rather than a metric file.

## What L1 still owes

`\dump` is now a primitive and `prelum-format` writes the tables, so the wall
is `\write` on line 93.  Everything before it is L1, the three L2 crates and
M1's line breaker, plus the alignment machinery of `spec/align.allium`, the
unboxing of `spec/unbox.allium`, the node printer of `spec/showbox.allium`,
and the ligature and kern step of `spec/ligature.allium`: a word is set as a
whole, `fi` is one glyph, and `AV` carries its kern.  `\noboundary` now
cancels a boundary program the font really has, which is what trip.tfm's left
boundary exercises.  A ligature node keeps no component list, so the parts of
`fi` cannot be hyphenated later; that is the one thing in this area L1 still
owes.

The eight page dimensions are reads here, and read as the empty page's values;
assigning one stores into `page_so_far` and is page-builder state, but trip.tex
assigns none of them before the wall, so this does not bite yet.

Beyond the wall, `\write` on line 93 and `\openout` on line 94 need an
output-file layer, and the `\special` and box-printing tests after them need a page
builder.  The printer itself is not exact yet: a horizontal level's
`\spacefactor` line is missing from `\showlists`, because Prelum does not track
space factors.
Report a scanner's diagnostic where TeX reports it, and name what is met

Four things the trip transcript was out of step on, all in how a message is
*named* and *ordered* rather than in what the engine does:

- An active character is one of the three namespaces and prints as itself,
  with no escape (`sprint_cs`, tex.web:5622).  `\catcode`?=13 \font?xyzzy`
  says `Font ?=xyzzy`; the engine said `Font \?=xyzzy`.  `Interner::kind`
  now answers which namespace a name is in, and both `sprint_cs` and the
  font message use it.
- A scanner reports into the expander's own list, which reaches `complaints`
  at the next `absorb` -- a coarser step than the scan.  So `\setbox=\eqno`
  printed `Improper \setbox` before the `Missing number` the scan had already
  raised.  `diag_at` now takes the expander's pending diagnostics first.
- An alignment that ends a display and is not followed by `$$` is
  `Missing $$ inserted` (`@<Pontificate about improper alignment in
  display@>`, tex.web:22637), not `Display math should end with $$` -- that
  one belongs to a formula's own `$$`.
- `\eqno` and `\leqno` outside a formula name the mode they were met in:
  `You can't use `\eqno' in horizontal mode` (`you_cant`, tex.web:20436).

trip.tex's second pass now agrees with trip.log on the first **36**
complaints, up from 23, and reports 102 of them (the reference has 182).
The next divergence is `$ \right\relax ...`: TeX reports `Missing delimiter
(. inserted)` and `Extra \right`, the port `Missing number, treated as zero`
and two `Illegal unit of measure` -- a `\right` with no `\left` is the
frontier.

**`\right` without a `\left`, and what follows it.**

`math_left_right` (tex.web:22370) takes the `right_noad` branch when the
group is not `math_left_group`.  TeX scans the delimiter into a throwaway
field -- which is where `Missing delimiter (. inserted)` comes from, and the
offending token is read again -- and only then says `Extra \right`
(tex.web:22386).  The port scanned the delimiter and said nothing about the
command; the delimiter scanner also swallowed the token instead of reading it
again, and never looked past a `\relax` the way `scan_delimiter` does.  All
three are in now, and the scanner's complaint is `MissingDelimiter` rather
than whatever the number scanner would have said.

Then the fraction operators: a second `\over` in one list is
`Ambiguous; you need another { and }`, said *after* the second operator's
delimiters and thickness have been scanned (tex.web:22283), and a unit that is
not a math unit says `(mu inserted)`, not `(pt inserted)` (tex.web:8973).

The first **43** complaints now agree with trip.log, up from 23 at the start
of this round, and the port reports 106 of the reference's 182.  The next
divergence is typesetting-time, not scanning-time: after the formula ends TeX
says `\scriptfont 0 is undefined (character ?)` from `famine` (tex.web:14235)
-- a character whose family has no font -- where the port reports `Missing
character: there is no character 200 in the current font` from the glyph
path.  That is the frontier: `famine` has to complain where `mlist_to_hlist`
meets the character, naming the font kind and the family.

**The typesetting-time complaints: `fetch`.**

`fetch` (tex.web:14219) is where a formula's atom becomes something to set,
and it has two complaints of its own: no font for the family at this size
is `famine` -- `\scriptfont 0 is undefined (character ?)` -- and a font
without the character is `char_warning` -- `Missing character: There is no
v in font trip!`.  `prelum-math` is a standalone crate and must not know
about diagnostics, so `MathFonts` grew one hook, `lost(Lost)`, which names
which of the two it is; the default does nothing and the interpreter's
`EqtbFonts` collects them in a `RefCell` and reports them once the box is
made.  TeX clears `math_type` after complaining, so a field is reported once:
the ligature pass likewise empties the nucleus it has complained about, and
`make_accent` reports a missing accentee itself rather than letting the
`clean_box` after it say the same thing twice.

Three things about *characters* came out of the same complaint:

- `char_exists` is `b0>min_quarterword` (tex.web:10837), the **width
  index** of the character's word, not the whole word.  trip's font has
  holes in it on purpose: `0`, `Z` and 58 others have no character at all.
  `Tfm::char_exists` is now the test, and `char_info` still answers with the
  metrics because a zero width is a real thing for a font's origin entry.
- `char_warning` prints the character the way `print` does: a code above
  127 comes out as `^^c8`, and the message names the font it looked in
  (tex.web:11303).  `print_ascii` in `diag.rs` is the rule.
- `famine` names the size table with `print_size` -- `\textfont`,
  `\scriptfont`, `\scriptscriptfont` -- then the family, then the character.

**What else the hairy display turned up.**  Each of these is a case the
port was taking the other branch of:

- a field command in `scan_math` that is not a math character is a braced
  subformula -- `back_input; scan_left_brace` (tex.web:21915) -- so
  `\mathord \radical"161` is `\mathord {\radical"161}` and says
  `Missing { inserted`.  `\char` in a field is `char_num` (tex.web:21893)
  and must be read again as `char_given`, not treated as a field command.
- `\vadjust` is legal in a formula (tex.web:21191: `mmode+vadjust`); the
  adjust node stays in the mlist (tex.web:14358).
- `\discretionary` is built in a formula where it stands
  (`mmode+discretionary`, tex.web:21394); in a vertical mode it starts a
  paragraph instead.  The port started a paragraph in math too, which left
  math mode behind and set the third list as text.
- that third list must be empty in a formula: `Illegal math \discretionary`
  and TeX drops it (tex.web:21440).
- `\limits` and `\nolimits` need an operator as the last noad: `Limit
  controls must follow a math operator` (tex.web:22028).
- `You can't \insert255` is the whole message; `I'm changing to \insert0;
  box 255 is special` is `help1` text (tex.web:21203).

The first **69** complaints now agree with trip.log, up from 43 when this
note was started, and the port reports 117 of the reference's 197 (the
reference count includes `char_warning`'s warnings, which this port now
reports where TeX does).  l.285 -- `$\expandafter$\csname!\endcsname`, which
took the count from 56 to 69 -- is explained in the last section.  The
divergence after it is on l.298, `\leqno\mathchardef A`: TeX says `Missing
number, treated as zero` and then two `Missing \right. inserted`, while the
port goes straight to `Missing \right. inserted`; not yet traced.

**Where the `\expandafter$\csname` frontier stands.**

trip.log's trace for l.285, in order, is

    {math shift character $}
    ! Missing } inserted.                      <- off_save, cur_group=simple_group
    {end-group character }}                    <- the inserted brace
    {math shift character $}
    {display math mode: \expandafter}
    {\csname}
    Missing character: There is no v in font trip!

so after the recovery the `$` does *not* finish the display: TeX still has
display math in force when it expands `\expandafter`, and the character `v`
is set somewhere between `\csname` and the restore of `\!`.  The port says
`Display math should end with $$` at that `$` instead.

One thing is ruled out: `\aftergroup` order.  `\aftergroup\a\aftergroup\b
\aftergroup\c` comes out `A B C` in TeX, and the port's log says the same --
`after_tokens` is a FIFO and `end_group` puts the run back in order
(tex.web:2789).

The `off_save` idea above -- that closing the group with `end_group` instead
of inserting the matching token with `ins_list` (tex.web:20678) lands the
line-279 `\aftergroup` tokens in the wrong place -- was tried and refuted;
see the last section.  Nothing about l.285 needs `off_save` to insert
anything, because no `\aftergroup` token is registered on the group it
closes.

## l.285: the `$` closes the equation number, not the display

The recovery at l.285 is not a brace story at all.  `\eqno` on l.280 has
already started an **ordinary-math group** for the equation number
(`start_eq_no`, tex.web:21745: `saved(0):=cur_chr`, then `@<Go into ordinary
math mode@>`), so everything from l.281 to the `$` on l.285 is the number's
list and the display body is the list set aside.  That is what gives the
trace above its shape:

1. the `$` on l.285 is seen with `cur_group=simple_group` -- the brace
   `\radical\"161` made TeX insert on l.272 -- so `off_save` inserts `}`
   and says `Missing } inserted` (tex.web:20659, 20693).
2. the inserted `}` closes that group, and the `$` read again has
   `cur_group=math_shift_group`, so `mmode+math_shift` calls `after_math`
   (tex.web:22401).  There `m:=mode` is the number's `-mmode`, and
   `fin_mlist` pops it back to the display's `+mmode`, so `mode=-m` is true
   and the **end-of-equation-number** branch runs (tex.web:22418).
3. that branch starts with `@<Check that another $ follows@>`, which is
   `get_x_token` (tex.web:22477) -- **expansion included**.  `\expandafter`
   holds the `$` it was given, expands `\csname!\endcsname` (which defines
   `\!` as `\relax` at the number's level, hence `{restoring \!=undefined}`
   at the unsave below), then backs the `$` up in front; the check sees a
   math shift and there is no `Display math should end with $$`.
4. `mlist_to_hlist` then converts the **number** (`cur_style:=text_style`),
   and that is where `v` from l.282 is fetched from font `trip`, which has
   no `v` (`char_warning`, tex.web:14227).  Then `unsave` closes the
   number's group: `{restoring \!}`, `{restoring \fam=-1}`.
5. only then is the body popped (`m:=mode; p:=fin_mlist(null)`) and set:
   `(character 7)` -- the digit `\the\prevgraf` makes on l.262 -- then
   `^^c8`, `-`, `A`, `9` and the space.

Two port differences followed from that, both in `interp/math.rs`:

- `expect_math_shift_or` read the second `$` with `next_token`, so it met
  `\expandafter` and complained; it now reads with `next_expanded`
  (tex.web:22477).
- `close_math` converted the body before the number; it now converts the
  number first, packs it and closes its group, then converts the body
  (tex.web:22418).  That is what moves `no v in font trip` ahead of the
  `\textfont 0` complaints.

The `off_save` hypothesis recorded above is **wrong** and should not be
re-derived: `{end-group character }}` and the next `{math shift character $}`
are adjacent in the transcript, so no `\aftergroup` token is inserted on the
way.  The `\expandafter` that is expanded next is the literal one on l.285,
not the `\aftergroup\expandafter` of l.279; that one surfaces much later, in
horizontal mode, as `Undefined control sequence: \!` after the display's own
unsave.

## `\prevgraf`: three places the port was losing it

The digit in step 5 is `\the\prevgraf` on l.262, and three things had to be
true before the port could read the same number:

| Where | What TeX does | Anchor measured with real tex |
|---|---|---|
| `resume_after_display` | `prev_graf:=prev_graf+3` (tex.web:22529): a display counts as three lines | `\hsize=100pt ab$$x$$c\message{[\the\prevgraf]}d` gives 4 |
| `break_paragraph` | `line_break` numbers lines from `prev_graf+1` and leaves `best_line-1` (tex.web:17272, 17283), so the count runs on across a display | in a two-line paragraph a display leaves 5, and one more line of text then `\par` reads 6, not 1 |
| a formula's level | the enclosing count is visible inside it, although `push_nest` zeroes the field (tex.web:4379) | a display in a two-line paragraph reports 2, and so do a `{...}` and a `\left..\right` inside it; an inline `$...$` after that display reports 5; `\vcenter` is the one that reports 0, because it is a box level |

## The caveat: 68 and 69 agree by arithmetic coincidence

**`\prevgraf` is not aligned with TeX, and this note does not claim it is.**
The port now reads 7 at l.261 exactly as TeX does, but for a different
reason:

- the reference engine's two segments are **3 lines and 1 line** (measured
  by inserting `\message{[\the\prevgraf]}` after l.247's `$$`, which reads
  3, after that display, which reads 6, and at l.262, which reads 7);
- the port's two segments are **1 line and 3 lines** (its own `break_lines`
  over the same lists);
- so both paths give `segment + 3 + segment = 7` while the per-display
  reads disagree.  Any other paragraph would put the divergence back.

Smallest reproduction of the underlying difference, no math involved:

```tex
\font\tenrm=cmr10 \tenrm \hsize=40pt \parindent=0pt
aaa bbb ccc ddd eee fff ggg
\par \showthe\prevgraf
```

real `tex` prints `> 3.` and packs a 30.94pt-high vbox; the port prints
`> 4.` and a 42.94pt one.  It is not a global off-by-one: the same seven
words at `\hsize=120pt` come out three lines in both, so the difference is in
`prelum_par`'s break decisions on narrow measures, not in `\prevgraf`.

One case of the same family is still open and untouched: inside a formula,
`\hbox{...}` reports the enclosing count in TeX -- 1 in the paragraph above --
because a brace-delimited box is built in the current nest, whereas the port
pushes a level for it and `push_level` zeroes `\prevgraf`, so the port prints
0.  That affects `\the\prevgraf` inside a formula only; it does not move the
complaint sequence.


## The command trace is comparable now

`\tracingcommands` (all three levels), `\tracingrestores` and the trace
format live in `print.rs` (`trace_token`, `trace_cs`), `expand.rs`
(`trace_prefix`, the level-2 expansion trace) and `interp.rs`
(`trace_command`, `restore_value`).  The transcript written with
`PRELUM_TRIP_TRACE=/tmp/trace.txt cargo test --release -p prelum-format
--test format trip_dumps` now starts exactly like `trip.log`:

    {vertical mode: \tracingrestores}
    {\write}
    {blank space  }
    {\openout}
    ...
    {restricted horizontal mode: \vrule}
    {end-group character }}
    {vertical mode: blank space  }
    {\penalty}
    ...
    {\def}
    {internal vertical mode: end-group character }}

TeX's rules that matter for the format, and that the port now follows:

- The mode prefix appears only when `mode` changed since the last line
  (`shown_mode`, tex.web:6423), and `no mode` is a mode of its own while a
  `\write` text is scanned (`mode:=0`, tex.web:24881).
- A prefix command is one trace line: `prefixed_command` reads the
  assignment itself, so only `{\global}` shows at levels 1 and 2.  e-TeX's
  level 3 adds the assignment back (etex.ch:2743).
- `&`, `\cr` and `\span` that end an alignment entry are consumed by
  `get_next`; `\endtemplate` becomes `endv` and prints
  `{end of alignment template}`.
- The glue after `\leaders`, the token after `\immediate`, and the
  opening brace of `\output` are all read by a scanner, never by
  `main_control`, so they have no line.
- `show_eqtb` cuts a token list at 32 printed characters and appends
  `\ETC.`; a global assignment after a save prints `{retaining ...}`.

The first trace divergence is at the first `{end of alignment template}`:
TeX ends an alignment column's group there (`fin_col` does `unsave;
new_save_level(align_group)`, tex.web:15614), so assignments made in the
template are restored at the end of that column.  The port opens one eqtb
group for the whole alignment, so those `{restoring \box2=void}`-style lines
appear at the alignment's end instead.  The trace makes this visible; the fix
belongs to the alignment's group model, not to tracing.

Comparison used here (trace lines only, so error text does not perturb the
alignment):

    python3 - <<'EOF'
    import difflib
    def traces(p):
        return [l.rstrip("\n") for l in open(p, errors="replace")
                if l.startswith("{") and l.strip().endswith("}")]
    a = traces("/tmp/trace.txt")
    b = traces("refs/engines/texlive-source/texk/web2c/triptrap/trip.log")
    print(len(a), len(b), difflib.SequenceMatcher(None, a, b, autojunk=False).ratio())
    EOF

That reports about 0.73 with the current engine: 1291 trace lines against
1980, with the first 377 identical and most later blocks re-synchronising
after the alignment-group and paragraph-start differences.


**l.298: `\mathchardef` without a control sequence, and two more rules.**

`agree` moved 69 -> 72, and the first divergence is now #72, where the
reference reports `Improper \spacefactor` from a `\write` that is expanded
by the output routine and the port reports it four complaints later.

Three fixes, each a rule the port had the other way:

- `get_r_token` does not stop on a token that is not a control sequence
  (tex.web:22789): it puts a *character* back, substitutes the frozen
  `\inaccessible`, and reads on.  So `\mathchardef A\/...` defines
  `\inaccessible` and then the scanner sees `A` again, which is what makes
  `Missing number, treated as zero` and the letter `A` follow.  The port
  returned `None` and dropped the rest of the assignment, so `l.298` was one
  complaint short.  The port has no frozen table, so `\inaccessible` is an
  ordinary name here -- the only visible difference is that a document may
  redefine it.
- `\ ` in a vertical mode starts a paragraph: `vmode+ex_space` is in the
  list that backs the token up and calls `new_graf` (tex.web:21105).  The
  port dropped the space instead, which loses the word space *and* hides the
  paragraph: `\setbox0=\vbox{\ }` was an empty box where tex builds the
  paragraph's line.  This was the first divergence in the trace (493 -> 496
  identical lines) and the spec rule said the wrong thing; it is now
  `AControlSpaceInVerticalModeStartsAParagraph`.
- `\spacefactor` is `abs(mode)<>m`, and a `\write`'s text is scanned with
  `mode:=0` (tex.web:24881), so `\the\spacefactor` inside a write is
  improper even when the list around it is horizontal.  The port only
  looked at the mode.

plain's `\uchyph=1` (plain.tex:315) was missing from `Interpreter::plain`,
which is why a restore printed `\uchyph=0` where tex prints 1.

**What #72 now needs, and two things it turned up.**

The missing complaint is not a scanner rule: the `\write` on the page that
`l.298`'s `$$` fills is expanded by the output routine, and the port runs
that routine later (it reports the same complaint at #79).  So the next step
is page-building parity, not another scanner case.

**Two more rules, found on the way.**

- **A group saves a slot once.**  `eq_word_define` saves only while
  `xeq_level[p]<>cur_level` (tex.web:6004), so a second assignment to the
  same slot in the same group pushes nothing.  The port pushed on every
  local assignment: `\begingroup\looseness-10 \uchyph=1 abc\par\endgroup`
  restored `\looseness` before `\uchyph`, because the `\par`'s
  `normal_paragraph` added a second save, where tex restores `\uchyph`
  first.  `int_par_levels` and `dimen_par_levels` now carry `xeq_level` for
  the two parameter tables (the dimension *registers* already had it), and
  `\global` sets the level to one so the save gives way -- the same
  `{retaining ...}` rule the registers use.

  That exposed the same hole in the integer *registers*: `\advance\count15`
  goes through `word_define`, which is `eq_word_define` locally
  (tex.web:22774), so two `\advance`es in one group are one save.  The port
  pushed one per assignment, which put `\count15` after `\splitmaxdepth` in
  the output routine's group and parted the transcript at line 293.
  `count_levels` now carries `xeq_level` for the registers too, and the
  transcript is back to 496 identical lines.  `\currentgrouplevel` is not
  the culprit: at top level, in a `\begingroup`, in an `\hbox` and in a
  `\vbox` the port answers 0, 1, 2, 2, exactly what `etex` answers.
- **`\prevdepth` has no mode test.**  It is a `DimenPar` here, so
  `\the\prevdepth` outside a vertical mode read a value where tex says
  `Improper \prevdepth` (tex.web:8465); and `\prevdepth=` outside one is
  `You can't use `\prevdepth' in <mode>`, which `report_illegal_case`
  prints with `print_mode`'s name for the list -- `restricted horizontal`
  inside an `\hbox`, `internal vertical` inside a `\vbox`.  Both modes are
  now named, and `\spacefactor` reads the same names: a trip.tex complaint
  at :6026 is exactly the restricted-horizontal one.

**Two more frontier steps: `\vadjust` clears the paragraph shape, and
`\eqno` is ordinary math.**

`begin_insert_or_adjust` calls `normal_paragraph` once the brace is scanned
(tex.web:21209), *before* the list inside is built.  `\insert` did;
`\vadjust` did not, so inside `\vadjust{...}` a `\looseness` was cleared
after the first assignment in the braces instead of before it, and the
`{restoring}` lines came out in the other order:

    \begingroup \looseness-10 \uchyph=1 A\vadjust{\uchyph=0 B}\par \endgroup

tex restores `\uchyph` then `\looseness`; the port had them the other way
round.  With the call in place the transcript went 496 -> 542.

Then `\eqno`: `start_eq_no` is `push_math(math_shift_group)`
(tex.web:21721), i.e. the number is ordinary math, so `^` inside it traces
as `math mode` and not `display math mode`.  The port kept the display flag
set through the number; it now clears it when the number starts and sets it
back when `close_math` converts the body.  That is 542 -> 544, and the next
divergence is the `$` that ends the number: TeX pops the number's own nest
there, so the mode is *still* math when the `$` is traced, while the port's
`pop_level` (which recomputes the flag from the enclosing level) has already
said display.  Modelling `\eqno` as a nest of its own rather than a flag on
the display's level is what the next step needs.

**The display's parameters belong to the display's group.**

`push_math` writes `\fam`, `\predisplaysize`, `\displaywidth` and
`\displayindent` *inside* the `math_shift_group` it opens, in that order
(tex.web:21770).  The port wrote the three dimensions before the group
existed, so they were saved one level out and restored at the enclosing
group's end, and `\fam` was written after them, which reversed the
`{restoring ...}` lines.  Doing it as tex does moves the transcript to 544
identical lines with the complaints unchanged at 72.

**`\eqno` is a nest of its own -- tried, and reverted.**  Giving the number
its own math level, its own `math_shift_group` (which is what makes `\fam`
save and restore around it) and its own nest took the transcript from 544 to
603: the `$` that ends the number stays in math mode, `{restoring \fam=-1}`
comes out, and the display's four restores follow in the right order.

But it also broke the *complaint* sequence -- 72 agreed fell to 56 -- because
the `$` at l.285 then closes the number by popping two levels, and
`close_math` still calls `close_display_shift`, which reads a second `$`
that the display has already taken.  The fix is not in the level model but
in `math_shift`: a `$` seen in a number's level has to close the number and
then let `after_math` read the display's closing `$` as tex does.  Until
that is written, the change is out of the tree; the numbers above are what
it buys when it is.

**Complaint 72: the missing `Improper \spacefactor` is a mode difference.**
The reference emits two of them (indices 67 and 72); the port emits the
first and not the second.  The second is `\mark{\the\spacefactor}` at
l.293 of trip.tex.  The port *does* complain for that construct in vertical
mode (a unit test pins it), so the difference is the mode at that point:
after the unmatched `}`, trip's `\aftergroup\lccode\aftergroup`\endgroup
A`a` leaves TeX in vertical mode when the mark is scanned, while the port
has already typeset the `A` and is horizontal.  Inserting that complaint
would line complaints 73-80 up one for one; the port's one extra
`Improper \spacefactor` then belongs to the deferred `\write` at l.292,
which the reference emits later, while the port emits it at shipout.
The next tractable frontier is therefore the mode after that
`\aftergroup`/`\endgroup` sequence, not the space-factor scanner.
