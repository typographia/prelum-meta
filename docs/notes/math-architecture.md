# Math in the engine: a nest level, not a reader

Status: accepted (2026-11-07), implemented in stages 1-6.  It replaced the
adapter described in `docs/notes/math.md` (the `MathState` reader in
`crates/prelum-expand/src/interp/math.rs`).

## The problem

`prelum-expand` reads a formula with recursive Rust functions: `math_token`
dispatches a control sequence to `math_command`, a `{` calls `read_math_group`,
`^` calls `read_math_field`, `\left` calls `math_left`, and each of those loops
over tokens itself.  Every one of them is a *second* token loop that does not
know what the interpreter's loop knows, and each gap has had to be patched:

* a box inside a `\left` body, a braced group or a script field is not read by
  the main loop, so `run_until_level` was added to drive the interpreter from
  inside the reader;
* `\bgroup`/`\egroup` are control sequences, not the brace characters the
  readers compare against, so `as_brace` was added in five places;
* an `\egroup` produced *by a macro* cannot tell the reader which group it
  closed, so `math_closed` was added as a global flag — and a macro that closes
  a field it opened (`plain.tex`'s `\prim@s`, and so `$f'(x)$`) still runs
  away, because the flag cannot say *which* reader to stop;
* `\halign` in a formula needed its own handshake with the mlist.

These are not independent bugs.  They are one design error: **the engine has a
nest of levels, and the formula is kept beside it instead of on it.**

## What the TeX engines do

`tex.web` never reads a formula with a recursive function.  `scan_math`
(tex.web:21884) reads *one* field and returns; when the field is a braced
subformula it pushes a math level and lets `main_control` read the tokens
(tex.web:21923):

    save_ptr := save_ptr + 1; saved(0) := p; saved(1) := f;
    push_math(math_group);

and `handle_right_brace` (tex.web:20716) calls `fin_mlist` for the
`math_group`, `math_shift_group` and `math_left_group` cases alike.  The group
*code* on the save stack is what says which construct is ending — the same
mechanism that ends a `\vbox`, an `\halign` and a `\left...\right` pair.

`retex`, the LuaTeX-compatible engine under `refs/engines/retex`, is the same
design in Rust: `crates/retex-engine/src/math.rs:246` is

    fn push_math(&mut self, c: GroupCode, style: i32) {
        self.push_nest(Mode::Math);
        self.cur_list_mut().incompleat_noad = NodeRef::NULL;
        self.cur_list_mut().math_style = style;
        self.new_save_level(c);
    }

and `scan_math` (math.rs:690) pushes `GroupCode::Math` for a braced field
rather than reading it.  A formula is a level of the same nest as everything
else, so `\bgroup` in a macro, a box inside `\left`, `\halign` in a display and
the prime definitions of plain.tex all work for the same reason: they are group
codes and levels, not special cases.

## What the render libraries do

KaTeX, MathJax and `ratex` are *expression* parsers: they take the text between
the delimiters and run a recursive-descent `parse` over it (`refs/render/ratex/
crates/ratex-parser/src/parser.rs`).  They have no eqtb, no macros, no
`\bgroup`, no `\halign` — so a recursive parser is the right shape for them, and
`prelum-math::Formula::parse` is our copy of that shape.  It is not the shape
for an engine, which is why the adapter built on top of it keeps breaking.

The split that survives is the one `prelum-math` already has:

* `prelum-math` owns the **mlist to hlist** half (`mlist_to_hlist`, tex.web
  §1207 and after) and the standalone string parser;
* `prelum-expand` owns the **tokens to mlist** half.  Today that half is the
  adapter; the proposal is that it becomes `main_control`.

## The design

### A math level

`Mode` gains `Math`.  A level whose mode is `Math` carries an mlist:

    struct Mlist {
        style: Style,
        items: Vec<Item>,
        /// The numerator `\over` took, and its bar.
        numerator: Option<Vec<Item>>,
        bar: Option<Bar>,
        delims: (Delimiter, Delimiter),
        /// The field `scan_math` is filling, and the noad it belongs to.
        field: Option<(usize, Field)>,
        /// `\eqno`/`\leqno`: the display's number, set aside.
        eqno: Option<(bool, Vec<Item>)>,
    }

`Field` is `Nucleus | Sup | Sub`; `(usize, Field)` indexes the noad already
pushed on the parent level, which is how TeX's `saved(0)`/`saved(1)` work
without pointers.

`Group` gains `Math { code: GroupCode }` with

    enum GroupCode { MathShift, Math, MathLeft, Align, ... }

and `push_math(code)` = `push_level(Mode::Math)` + `push_group(Group::Math { code })`.

### The main loop reads the formula

`execute_token` already switches on mode.  It gains the math arm:

* a letter or other character: `set_math_char(eqtb.math_code(ch))`, which is
  where the active-character rule lives (math code ≥ 0x8000 → expand the
  active meaning, tex.web:21910);
* `^` and `_`: `scan_math(field)`.  `scan_math` reads **one** non-blank token;
  if it is `{` it pushes `GroupCode::Math` and returns, exactly as tex.web
  does.  A script that is one character finishes at once;
* `{` and `\bgroup`, `}` and `\egroup`: ordinary group handling.  A `}` whose
  group code is `Math` calls `fin_mlist`;
* `\left`: scan the delimiter, push `GroupCode::MathLeft`; `\right`: finish the
  level, scan the right delimiter, build one `Nucleus::LeftRight`;
* `\over`, `\atop`, `\above`, `\overwithdelims`: set the incompleat noad —
  the list so far becomes the numerator (tex.web:22253);
* `$`: `fin_mlist` on the `MathShift` level, then the display or inline finish
  that already exists in `close_math`;
* everything else — `\hbox`, `\vcenter`, `\halign`, `\setbox`, macros — is
  already a level or a dispatch, and works because it is one.

`fin_mlist` is the only exit from a math level: it pops the level, builds the
fraction if a bar was seen, writes the result into the parent mlist's field
when the level was a subformula, and — for `MathShift` — hands the list to
`mlist_to_hlist`.

### What is deleted

`read_math_group`, `read_math_field`, `read_math_nucleus`, `math_left`,
`math_script`, `math_control_sequence`, `as_brace`, `math_closed` and
`run_until_level`.  The `MathState` struct stays, but as the payload of a
math level rather than a field beside the nest.  About 600 lines went and
about 500 arrived; the difference is that the new code is one loop with group
codes instead of five loops that guess.

## Migration

The work happened on a branch `math-nest`, in stages, each a commit; the
engine's math tests went through a red phase between stages 2 and 4:

1. **Levels exist.**  `Mode::Math`, `Mlist`, `GroupCode`, `push_math`,
   `fin_mlist`; `$...$` opens and closes an empty level.  The old adapter still
   runs the tokens inside it.
2. **Characters and scripts** move to the main loop (`set_math_char`,
   `scan_math`).  `^x` and `_{x}` work; `a+b`, `\alpha` and the class table
   make the old `math_token` cases dead.
3. **Groups**: `{`, `}`, `\bgroup`, `\egroup` become level pushes and pops;
   the recursive readers are deleted.  `${\hbox{x}}$`, `\left\{\vcenter{...}
   \right.` and `$f'(x)$` start working as a consequence, not as patches.
4. **Fractions, radicals, `\left`** move to the main loop.  `\eqno` and the
   display finish stay where they are.
5. **`\halign` in a formula** drops its special case: the alignment is a level
   in the same nest, and `fin_align` appends to the enclosing list as it always
   did.
6. **The spec catches up**: `mathmode.allium`'s rules are rewritten against
   `scan_math`/`fin_mlist` (the triggers stay; the prose and the failure cases
   change), and `docs/notes/math.md` is rewritten around the new shape.

Until stage 6 the math tests in `crates/prelum-expand/tests/math.rs` are
expected to fail in bulk; they are the checklist, not the gate.  The gate is
`prelum-math`'s 222 tests (untouched — the mlist to hlist half does not move),
`cargo test --workspace` for everything else, and a new set of small tests for
each stage: `$a$`, `$a^2$`, `$a^{b+c}$`, `${\hbox{x}}$`, `$\left(x\right)$`,
`$a\over b$`, `$f'(x)$`, `$$\eqalign{...}$$`.

## The Markdown boundary

`prelum-math` may be pulled out and used beside a Markdown renderer, so the
refactor stops at the crate edge.  What stays where:

* `prelum-math` keeps `Item`, `Formula::parse` (the standalone string front
  end), `mlist_to_hlist`, `MathFonts` and `Parameters`.  It must not learn about
  tokens, an eqtb, groups or levels: a Markdown caller has none of them.
* `prelum-expand` keeps every engine concept — `Mode::Math`, `Mlist`,
  `GroupCode`, `fin_mlist` — and builds `Item`s for the crate to lay out.
* The dependency edge is one way: `prelum-expand → prelum-math`.
  `tools/check-layers.py` fails when a Cargo.toml grows an edge back.

The two front ends then differ only in *input syntax*: a string and a `MathFonts`
table for Markdown, tokens and an eqtb for the engine.  The layout half, which
is where the tests live, is shared.

## The acceptance test

`prelum-cli/tests/article.rs` dumps the LaTeX format, sets a document and
compares the DVI with pdflatex command by command.  A math document is the
finish line for this refactor, and it is in `DOCUMENTS`:

    \documentclass{article}\begin{document}
    Inline $a+b$ and $\frac{a}{b}$ and $\sqrt{x}$.
    $$\int_0^1 x^2\,dx = \frac{1}{3}$$
    \end{document}

The port writes the same 151 DVI commands as pdflatex, down to the final
`down` of the page.

Getting there needed three format-facing fixes outside the nest:
`\everymath` and `\everydisplay` are now inserted when a formula starts
(LaTeX runs `\check@mathfonts` there), `\fam` starts at -1 as in TeX, and
`\globaldefs` overrides `\global` both ways, which is how NFSS's
`\glb@settings` makes the `\textfont` assignments stick.

Two engine fixes closed the last differences.  A display is a box on a
vertical list like any other, so `append_to_vlist` puts the interline glue
in front of it -- `\baselineskip`, or `\lineskip` when the formula is tall
-- and the box's depth decides the glue before the next line
(tex.web:22592).  And `\lastskip`, `\lastkern`, `\lastpenalty` and
`\lastnodetype` read the tail of the *current* list (tex.web:8543); they
used to be remembered at the last push and leaked across a level boundary.
LaTeX's `\para_end:` therefore saw a glue node (`\lastnodetype` 11) on the
empty paragraph after a display, inserted `\hskip 0pt`, and made an empty
line that pushed the whole page down.

Four layout bugs were fixed on the way: the radical's two families were
reversed (the small variant is the symbol font's, not the extension font's),
`half` rounded down instead of using TeX's `(x+1) div 2`, `rebox` stretched a
fraction's narrower half instead of centering it with `\hss` glue, and an
inline formula was packed into a box instead of being spliced into the
paragraph.

The environment form (`\begin{equation}`, `\begin{pmatrix}`) is still out
of reach: `amsmath` expands those through `\begin`, which is a format-layer
macro this port has not implemented, so they are not in the gate document.

## Trade-offs

* The diff is large and lands in the most load-bearing file of the engine.
  Mitigated by staging behind `Mode::Math` and by keeping `prelum-math`'s API
  and tests untouched.
* `Item` stays the boundary type between the two halves, so the box model does
  not move; if anything it gets simpler, because the engine no longer needs
  `Nucleus::List` as a way to smuggle a reader's output.
* `prelum-math::Formula::parse` stays as the standalone front door.  It is a
  second front end, as KaTeX is to TeX; the duplication is in *input syntax*,
  not in layout, and the layout is the part with the tests.
* Performance: a nest level is a `Vec` on a stack, cheaper than the current
  recursion plus saved states.
* The reward is not "prime works": it is that the next ten gaps do not need a
  new special case each.  `\bgroup`, `\egroup`, active characters, `\halign`,
  boxes in fields and macros that close their own groups are all the same
  mechanism once the formula is a level.
