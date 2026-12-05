# Math: a standalone crate

Math mode is not built inside the interpreter.  It is a crate of its own,
`crates/prelum-math`, so that a caller with a formula and no document can
use it: a Markdown renderer, a slide tool, a test harness.  The interpreter
depends on it; it does not depend on the interpreter.

## Why not in `prelum-expand`

KaTeX, `katex-rs` and MathJax all take an expression and return something
drawable; none of them needs a page builder, a format, an eqtb or an output
routine.  TeX's math mode is the same computation: a math list becomes a
horizontal box with the styles, the spacing and the scripts resolved.  The
only thing it shares with a document is the font metrics and the box model,
and those are already separate crates.

## What it may depend on

`prelum-box` (nodes, dimensions, packing), `prelum-font-tfm` (metrics, the
lig/kern program, math extension and italic-correction parameters),
`prelum-type1` (outlines), and — for output — `prelum-scene`,
`prelum-svg`, `prelum-woff2`.  It must **not** depend on `prelum-expand`,
`prelum-format` or the CLI: those are the interpreter state machine (eqtb,
token stream, macro expansion, grouping, error recovery, ~12k lines) and a
formula has none of them.

`tools/check-layers.py` enforces these edges from the manifests, so a new
dependency cannot quietly pull the engine into the crate.

`prelum-par` is different.  It is a pure line breaker (862 lines, one file,
depending only on box/font-tfm/hyphen), so math *could* depend on it.  A
formula does not need it by default: `\hbox` is an unbreakable box packed
by `hpack` (in `prelum-box`), not by `line_break`.  The character-to-node
work a text box needs is `prelum-font-tfm::set_word`, which the font crate
already exports for exactly this kind of sharing (the interpreter and the
hyphenation pass are its two callers).  So the algorithms a text box needs
are already separate crates; `prelum-expand` is only the state machine that
drives them with an eqtb, and no `xxx-core`/`xxx-base` crate is needed.

Full text mode — paragraphs in a formula, broken into lines — is the
optional `text-mode` feature.  It adds `prelum-par` and nothing else; even
then the graph is `prelum-box` + `prelum-font-tfm` + `prelum-par` (which
pulls in `prelum-hyphen`).  `prelum-expand` never enters it: the eqtb, the
token stream and macro expansion belong to the caller, and `break_lines`
takes a list that is already built.  The feature is off by default so a
renderer that only sets `\text{...}` does not pay for a line breaker.

## Shape

```
input:  the tokens of a formula (or a math list, for callers that build one)
        plus a font table: text, script, scriptscript and extension fonts
output: Node::HList, ready to place -- or a <math> element for a
        semantic consumer (`to_mathml`)
```

The tokens are read by a small math-list builder (TeX's `mlist`): atoms with
their classes (ord, op, bin, rel, open, close, punct, inner), `^` and `_`
attachments, `\over`/`\atop`/`\above`, `\left`/`\right`, `\mathchar`
and `\delimiter`.  Converting the list to a box applies TeX's rules in order:
the four styles and their sizes, the three inter-atom skip tables
(tex.web:18020), the fractions (tex.web:18650), the radicals, the big
operators with their limits, and the script placement of
`make_math_accent`/`sub_sup` (tex.web:18260).

## The interface

A Markdown renderer has the text between the delimiters and wants something
to place.  The crate's door has the shape KaTeX's `render`/`displayMode` and
MathJax's `tex2svg`/`display` have:

    let formula = Formula::parse(r"\alpha + \beta")?;  // read once
    let hlist = formula.layout(Style::Display, &fonts); // set at any size
    // or in one call:
    let hlist = render(r"\alpha + \beta", false, &fonts)?;

`display` selects display style; `Style` is there for a caller that wants one
of the other three.  The fonts are a `MathFonts` table, so the caller decides
where the metrics come from: a TFM store, a test fixture, or an OpenType
reader later.  Nothing here reads a file, an eqtb or a document.

The parser carries plain TeX's math codes (`src/symbols.rs`, generated from
plain.tex): a letter is a variable in family 1, a digit in family 0, and the
170 commands plain.tex defines are the symbol table.  `\alpha` and `α` set
the same glyph; `\mathbin{+}` changes a class; `\bf x` changes a family for
the rest of the group; `x^2_i` attaches a field to the atom before it, and
`x^{a+b}` sets the group at the script style rather than at the style of the
atom.  `a\over b`, `a\atop b`, `a\above 1pt b` and `\frac{a}{b}` build a
fraction; `\dfrac` and `\tfrac` set the group's style first; `\sqrt{x}`
sets the body in the cramped style under a radical sign sized for it.

## Where it starts

The adapter is in place for the core of a formula.  `prelum-expand` scans
`$...$` and `$$...$$`, builds `prelum_math::Item`s from the tokens (a
character through its `\mathcode`, a `\mathchardef` control sequence, `^`
and `_`, braced groups, the four style commands and the `\over`/`\atop`/
`\above` bar, `\left`/`\right`, `\radical`, `\limits`, `\mathaccent`,
`\mathchoice`, the eight class commands, `\overline`/`\underline`, the
three delimited bars, `\mathchar`, `\mkern`/`\mskip`, `\nonscript`, and
`\hbox`/`\mbox` as one atom of the formula, and `\vcenter` centered on
the axis) and
calls `mlist_to_hlist` with a `MathFonts` view of the eqtb's three font
tables and the six math parameters.  An inline formula is spliced into the
list it stands in, as `Finish math in text` does (tex.web:22461), so the line
breaker sees its atoms; a display formula is one box
`\displaywidth` wide with `\eqno`/`\leqno`'s number at its right or left
edge, placed in the vertical list between `\abovedisplayskip` and
`\belowdisplayskip`: the paragraph the display interrupts is cut into lines
first, and the text after it starts a new paragraph without an indent.  The
box takes the interline glue of any box on a vertical list, `\baselineskip`
or `\lineskip` when the formula is too tall for the baseline skip, and its
depth is what the line after it measures from.

`to_mathml` writes the same list as MathML, which is the output a
screen reader or a browser engine wants; `\boxed` and `\cancel` keep
their `menclose` notation there even though the box model has turned them
into rules, and an environment becomes an `mtable` whose `columnalign`
carries the alternation of `align`.

The adapter now covers what `prelum-math` can set: characters, scripts,
groups, the fraction bars, the style commands, `\left`/`\right`,
`\radical`, `\limits` and `\displaylimits`, `\mathaccent`, `\mathchoice`,
the eight class commands (`\mathord` through `\mathinner`),
`\overline`/`\underline`, `\eqno`/`\leqno`, `\mathchar`, the three
delimited fraction bars, and `\mkern`/`\mskip`/`\nonscript`.  An inline
formula is spaced from the words around it by `\mathsurround`.  A display is
now a line of
its own: the paragraph before it is broken, the box sits between
`\predisplaypenalty` and `\abovedisplayskip` above and
`\postdisplaypenalty` and `\belowdisplayskip` below, and the text after it
resumes in a new, unindented paragraph.  `\predisplaysize` is measured from
the last line of the paragraph it interrupted, so a display that has room
above it takes `\abovedisplayshortskip` and `\belowdisplayshortskip`.
The display line takes its width and indent from `\parshape` or
`\hangindent`, reading line `\prevgraf+2` because a display counts as three
lines.  `\halign` in a formula is one atom of it: the rows are read as text and the
packed alignment joins the list.  As a *displayed formula* the alignment is
the display itself: the pre/post penalties and the above/below skips go
around the alignment rather than around a formula that holds it, and anything
else between the `$$` is deleted with "Improper \halign inside $$'s"
(tex.web:15350, 22622).  `\matrix`, `\cases`, `\pmatrix` and their relatives are plain.tex's
definitions of such an alignment; they live in `crates/prelum-expand/plain.tex`
as TeX source, and `Interpreter::plain` runs that file when it starts, so they
work with no format loaded.  The same goes for `\null`, `\,`, `\quad`,
`\strut`, `\ialign` and `\mbox`: none of them is a primitive, and none is
written in Rust.  The one native version this engine had -- `\mbox` as a
primitive -- is deprecated and only reachable with the `native-plain` feature.
A formula is a level of
the interpreter's nest, not a reader of its own: `$` pushes a math level, a
braced subformula pushes another, and the closing `}` is an ordinary group
close whose group code says where the list goes (`fin_mlist`, tex.web:22210).
So a box, an assignment, a definition or an alignment inside a braced group,
a script field or a `\left` body is run by the same main loop as everything
else, and a `\bgroup`/`\egroup` pair emitted by a macro closes the group it
opened, because the group stack — not a flag — says which one that is.  An
undefined name is reported as "Undefined control sequence" and skipped.  A
template whose braces span the `#` (`$\displaystyle{##}$`, which `\eqalign`
uses) works for the same reason: the group the `u` part leaves open is the
group the `v` part closes.
`\sqrt`, `\root n \of`, `\phantom`/`\hphantom`/`\vphantom`, `\smash`,
`\mathstrut`, `\ooalign`, `\bordermatrix`, `\overbrace`/`\underbrace`,
`\buildrel`, `\cong`/`\notin`/`\rightleftharpoons`, `\dag`/`\ddag`/`\S`/
`\P`/`\copyright`/`\skew`, plain's math-code and symbol tables
(the class and family of every ASCII character, and the 164
`\mathchardef`s of `\alpha`, `\sum`, `\le` and the rest), the
family switches (`\rm`, `\bf`,
`\it`, `\cal`, `\mit`, `\sl`, `\tt`) and the operator names (`\log`,
`\sin`, `\lim`, ...) are plain.tex's definitions too; they need `\setbox`, `\ht`,
`\dp`, `\wd` and `\box`, and a box put into a formula is one atom of the
mlist, and a letter's math code is the variable class, so `\fam` decides its
family.  `\eqalign`, `\displaylines`, `\eqalignno` and `\leqalignno` are plain.tex's
own definitions and run from `plain.tex`; they need its register allocator
(`\newskip`, `\newdimen`, `\newcount`, `\newbox`, `\newmuskip`,
`\newtoks`, `\newread`, `\newwrite`, `\newfam`, `\newlanguage`,
`\newinsert`), `\newif` and `\loop`/`\repeat`, and the registers it
allocates first (`\z@skip`, `\jot`, `\p@`, `\z@`, `\voidb@x`,
`\centering`), which the file also defines.  The active-character path
plain.tex uses for `'` works too: `\mathcode`\'="8000` asks for the
character's active meaning, the meaning opens a group with `\bgroup`, and
the `\egroup` that `\pr@m@s` emits closes that group like any other, so
`$f'(x)$` and `f''` set their primes.  The `equation`, `displaymath`,
`eqnarray` and `eqnarray*` environments work and are in the article gate.
An alignment's rows are spliced into the enclosing list rather than packed
into a box of their own, with the interline glue `append_to_vlist` gives
them, and a display alignment resumes at the depth of its last row
(tex.web:22633), so `eqnarray` matches pdflatex command for command.
`amsmath` loads and its `align` environment also matches pdflatex command for
command: the package builds its preamble in a macro inserted with `\span`,
so the preamble scanner has to expand through `\span`, let a leading `&`
start the periodic part, and read a control sequence that means `#` as the
character.  `pmatrix` and `array` are in the gate as well.  Their
`\@arraycr` hides a group in `{\ifnum0=`}\fi`: the record `insert_relax`
leaves for a delimiter must be cleared when the condition it belongs to is
recorded, or the second condition at the same depth looks like a repeat.
`\\[1ex]` takes the other branch, where `\@xargarraycr` puts a `\vrule`
strut into a formula: `mmode+vrule` appends the rule to the mlist itself
(tex.web:20519), not to the level's node list, and `vmode+vrule` has to put
its token back so `\everypar` runs before `scan_rule_spec` reads the rule's
dimensions (tex.web:21104).  A nested `\halign` saves and restores the
enclosing alignment's `align_state` (tex.web:15284), so an `array` inside
an `align` cell no longer loses the columns after it.  Every entry of a
row takes that row's height and depth (tex.web:15937), which is what lets
the strut in one column size `\hline`'s `|` rules in the next; and braces
around a `\vcenter` stay a sub-mlist (tex.web:22331), because a
`vcenter_noad` is not an `ord_noad` -- it is the hbox that an `array`
nested in `align` would otherwise lose.  A `\left`/`\right` pair also
splices its body's nodes between the delimiters now, which is what TeX's
noads do and what the DVI shows.
trip.tex line 206
(`$$\eqno^{}$$`) now reaches the number and reports the single `$` as
"Display math should end with $$", which is what that line exists to
provoke.

The adapter that used to read formulas with recursive Rust functions is
gone.  [math-architecture.md](math-architecture.md) records why a formula has
to be a nest level rather than a reader, and the evidence that decided it.

## Status 2026-11-06

The crate exists: `crates/prelum-math`, with twenty-two specs
(`spec/mathstyle.allium`, `spec/mathlist.allium`, `spec/mathparse.allium`,
`spec/mathscript.allium`, `spec/mathfraction.allium`, `spec/mathdelim.allium`,
`spec/mathleftright.allium`, `spec/mathoperator.allium`,
`spec/mathligature.allium`, `spec/mathoverline.allium`,
`spec/mathaccent.allium`, `spec/mathroot.allium`,
`spec/mathtext.allium`, `spec/mathphantom.allium`,
`spec/mathmiddle.allium`, `spec/mathbig.allium`,
`spec/mathspacing.allium`, `spec/mathchoice.allium`,
`spec/mathbox.allium`, `spec/mathtextmode.allium`,
`spec/mathml.allium`, `spec/matharray.allium`), 199 obligations and 222
tests.
`Formula::parse`, `Formula::layout` and `render` are the standalone front
door; the parser reads characters, commands, groups, scripts, fractions,
radicals, the `\left...\right` pair with its delimiters, operators with
`\limits` and `\nolimits`, `\overline` and `\underline`, the accents of
`\hat` and the rest, `\binom`, `\choose` and `\genfrac`,
`\operatorname`, `\overset`/`\underset`/`\stackrel`, `\substack`, `\boxed`/`\fbox`, the `\cancel` family, `\sqrt[n]` and
`\root n \of`, `\text{...}` and its `\textbf`-style variants,
`\phantom` and its family, `\middle`, the `\big`
family, explicit mu glues and kerns, `\mathchoice`, `\hbox`/`\vbox`/
`\vcenter`, the class and family commands, the spacing commands, the four
style commands, comments and the common Unicode symbols, the `matrix`,
`pmatrix`, `bmatrix`, `Bmatrix`, `vmatrix`, `Vmatrix`, `cases`, `align`
(and its `aligned` and starred spellings) environments with their `&` and
`\\`, and
refuses `\spread` boxes and an `\end` that names another environment, with
an error that carries the byte offset.

What it does today is the whole of `mlist_to_hlist` for a list of atoms whose
nuclei are characters, groups or ready-made nodes: the four styles and their
three sizes (`Style`, `Size`), the eight atom classes (`Class`), the two
bin-to-ord rewrites, the eight-by-eight spacing table with its conditional
digits, `\thinmuskip`/`\medmuskip`/`\thickmuskip` converted from mu to
scaled points at the current size, the italic correction after a character,
`Item::Style` changing the style in the middle of a list, `make_scripts`
with the sup1..sub_drop parameters, `\scriptspace` and the italic correction
as the superscript's offset, `make_fraction` with num1..denom2, the axis
height, the equal-width halves and the delimiter box around them, `var_delimiter` with the size walk, the
character lists and the extensible recipes, `make_radical` and the index
of a root,
`make_left_right` with `\delimiterfactor` and `\delimitershortfall`,
`make_op` with the display-style enlargement and the five
`big_op_spacing` parameters, `make_ord` with the font's ligature and kern
program, `make_over`/`make_under`, `make_math_accent` with the larger
variant and the skew, text set from `MathFonts::text_font` through
`prelum-font-tfm::set_word` (the font's lig/kern program), and the
phantom boxes of `finph@nt`, `\middle` sized with the pair's delta, and
LaTeX's `\big` family, explicit mu glue and kerns, and
`\mathchoice`'s four branches, the formula boxes of `sub_box`
and `make_vcenter`, and `make_array` — every column as wide as its widest
cell, the rows a baseline apart, the reference point on the axis, and the
delimiter pair of `pmatrix` and its relatives.

What it does not do yet: `\mathon`/`\mathoff`, which TeX puts in the hlist
and this engine does not model.

The fonts come through the `MathFonts` trait — three sizes by sixteen
families — so a caller with no eqtb uses `Families` and a caller with one
implements the trait over its font table.  The crate has no dependency on
`prelum-expand`, `prelum-format` or the CLI, and none on `prelum-par` unless
the `text-mode` feature is on; it needs `prelum-box` and `prelum-font-tfm`
and nothing else.
