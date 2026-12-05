# 09 — Profiling memory and time

Status: **working notes**.  The rules are in `docs/04-roadmap.md`; this file is
how to see where the bytes and the cycles go.

Two numbers matter and both have a ceiling.  Memory: a real input should stay in
the tens of megabytes — `\input expl3-code` is 72 MB, a 1,200-paragraph
`cmr10` document is 52 MB — and a run that reaches a gigabyte is a bug (an
unbounded stack or a loop), not a big document.  Time: the hot path should be
the typesetter, not the writer.

## Tools

| What | Where | Job |
|---|---|---|
| **jemalloc** | `libjemalloc2` (already installed) | samples every allocation; `LD_PRELOAD` is enough, no code change |
| **jeprof** | `libjemalloc-dev` (`apt install`) | turns a jemalloc dump into a table, collapsed stacks, or a call graph |
| **perf** | `linux-tools` | samples user-mode cycles |
| **inferno** | `cargo install inferno` | `inferno-collapse-perf`, `inferno-flamegraph`; also draws the jemalloc stacks |
| **graphviz** | optional (`dot`) | jeprof's caller/callee SVG; without it the script prints the table instead |

Nothing here is a workspace dependency: the profilers are external and the
binary is unchanged.  That keeps the zero-dependency rule intact.

## Running it

```sh
prelum/tools/profile.sh heap doc.tex            # heap-flame.svg, heap.txt
prelum/tools/profile.sh cpu  doc.tex -T dvi     # cpu.svg, ten hottest frames
```

The script builds `target/profile/debug/prelum` with two flags that the profile
needs, runs the document, and writes into `target/profile-work`:

- `-C relocation-model=static` makes the binary non-PIE, so the addresses in a
  jemalloc dump are the addresses in the file.  A PIE binary is mapped
  somewhere else and every symbol resolves to the wrong place.
- `-C force-frame-pointers=yes` gives perf a call chain.  Without it the stacks
  stop at `lang_start` (Rust's default x86-64 code has no frame pointer), and
  DWARF unwinding on this kernel produced only leaf frames.

Fonts default to the two TeX Live directories a `cmr10` document needs;
`PRELUM_PROFILE_FONTS` takes a colon-separated list instead.

## What the two modes do

**heap.**  jemalloc is told `prof:true,prof_gdump:true,lg_prof_sample:12`: it
samples one allocation in 4 KB and writes a dump each time the heap grows.  A
batch program frees almost everything before it exits, so the exit dump is
useless (80 KB of a 52 MB peak); the script keeps the *largest* dump, which is
the peak, and deletes the rest.  `heap.txt` is jeprof's table by call site;
`heap-flame.svg` is the same data as a flame graph.

**cpu.**  perf records `cycles:u` at 999 Hz with frame-pointer call chains, then
`inferno-collapse-perf` and `inferno-flamegraph` turn the samples into
`cpu.svg`.  perf refuses to profile unprivileged when
`kernel.perf_event_paranoid` is above 1; the script raises it for the run and
puts the old value back.

Use `-T dvi` when the question is about the *engine*: the SVG target embeds the
font as WOFF2 and brotli is ~70% of the CPU of a text document, which buries
everything else.  The DVI target writes the page list and nothing else.

## Reading a flame graph

Width is cost, not time on the clock: a frame that is twice as wide costs twice
as much.  The x order is alphabetical, not temporal.  Click a frame to zoom.
For memory, "cost" is bytes live at the peak; for CPU, samples.

The first measurements with these tools:

- `doc.tex`, 1,200 paragraphs, `-T svg`: 6.7 s, ~70% inside brotli
  (`UpdateNodes`, `BrotliPopulationCost`, `HistogramAddHistogram`) while
  embedding the WOFF2 font.
- The same document, `-T dvi`: 1.2 s, and the hot frames are the engine's
  (`lig_kern_start`, `char_info`, `set_word`, `break_paragraph`).
- Heap at the peak: 52 MB, 74% in `Vec` growth (`try_allocate_in`,
  `finish_grow`), with `break_paragraph` accounting for about half of it.

## Cautions

- Run the profiler inside the same memory cgroup as everything else
  (`systemd-run -p MemoryMax=1G`); a profiled binary is still the binary.
- The profilers slow the program down (jemalloc's sampling a little, perf
  almost nothing, a debug build a lot).  Compare shapes, not wall times.
- The heap dump is a snapshot at a growth event, so "peak" means the largest
  dump written, not the exact maximum RSS.
- `heap.*.heap` files are deleted after the SVG is written; the run writes
  thousands of them and they are only useful to jeprof.
