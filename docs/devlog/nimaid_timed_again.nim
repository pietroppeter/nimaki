## devlog: 26 Dec 2026 A | Nimaid 0.6.2, timed again | Nimaid 0.6.2 is a release of performance improvements. Timed again next to 0.6.1 and nimaki, on one machine, it draws the same diagrams several times faster. Four changes explain most of it, and a few more could follow.
## kind: research
import std/[json, math, os, sequtils, strformat, strutils]
import nimib
import tabelline, tabelline/nimib
import ../blocks

nbInit
nb.usePost()

# Every number below comes from the files that `data/nimaid_timed_again/measure.sh`, `next.sh` and
# `profile.sh` write. A time is the fastest of three rounds (each of them the fastest of five
# passes): a shared machine is slower at some moments than at others.
const here = currentSourcePath().parentDir / "data" / "nimaid_timed_again"

proc fastest(name: string): JsonNode =
  ## The three rounds of one build, as one result whose times are the fastest of the three.
  result = parseJson(readFile(here / &"{name}-1.json"))
  for r in 2 .. 3:
    let other = parseJson(readFile(here / &"{name}-{r}.json"))
    for k, v in other["ms"]:
      result["ms"][k] = %min(result["ms"][k].getFloat, v.getFloat)

let
  tNk = fastest("time-nimaki")
  tOld = fastest("time-nimaid-0.6.1")
  tNew = fastest("time-nimaid-0.6.2")
  steps = (1 .. 4).mapIt(fastest(&"time-step-{it}"))
  next = (0 .. 4).mapIt(parseJson(readFile(here / &"next-{it}.json")))
  profile = parseJson(readFile(here / "profile.json"))
  timed = tNk["cases"].getInt
  rounds = tNk["rounds"].getInt
  render = tNk["ms"]["render"].getFloat

proc thousands(n: int): string = insertSep($n, ',')
proc ms(x: float): string = thousands(int(round(x))) & " ms"
proc times(x: float): string = formatFloat(x, ffDecimal, 1) & "×"
proc old(key: string): float = tOld["ms"][key].getFloat
proc new(key: string): float = tNew["ms"][key].getFloat
proc step(i: int, key: string): float =
  ## The time after the first `i` changes (0: 0.6.1 itself).
  if i == 0: old(key) else: steps[i - 1]["ms"][key].getFloat
proc change(now, before: float): string =
  ## A change as a share of what it was: "−43%", or "+3%" when it went up.
  let pct = int(round(100 * (now / before - 1)))
  (if pct < 0: "−" & $(-pct) elif pct > 0: "+" & $pct else: "0") & "%"
proc less(now, before: float): string =
  ## How much smaller `now` is than `before`, as a share: "14%".
  $int(round(100 * (1 - now / before))) & "%"
proc saved(i: int, key: string): string =
  ## How much change `i` takes off, as a share of what was left before it.
  $int(round(100 * (1 - step(i, key) / step(i - 1, key)))) & "%"
proc nextTime(i: int, key: string): float =
  ## The fastest of the three timed runs of step `i` of next.sh.
  result = Inf
  for run in next[i]["runs"]: result = min(result, run["ms"][key].getFloat)
proc nextIns(i: int, way: string): float = next[i]["instructions"][way].getFloat
proc pct(key: string): string = $int(round(profile[key].getFloat)) & "%"

nbText: &"""
## The findings, first

[Nimaid](https://github.com/ghazalialshafi/nimaid), the Mermaid renderer written in Nim by
Ghazali, published version 0.6.2 on 25 December 2026, a release of performance improvements.
Ghazali [asked on the Nim forum](https://forum.nim-lang.org/t/14345#87283) for the speed numbers
of the post [nimaki and Nimaid](../nimaki-and-nimaid/) to be updated, so this post times nimaki,
Nimaid 0.6.1 and Nimaid 0.6.2 again, one after the other, on the same machine.

- **The public call**, `renderMermaidToSvg`: {ms(old("public"))} with 0.6.1,
  {ms(new("public"))} with 0.6.2, {times(old("public") / new("public"))} faster.
- **The font loaded once, letters as text**, the way closest to what nimaki does:
  {ms(old("fontOnceText"))} with 0.6.1, {ms(new("fontOnceText"))} with 0.6.2,
  {times(old("fontOnceText") / new("fontOnceText"))} faster. nimaki takes {ms(render)}.
- **What it draws** did not change: 0.6.2 draws exactly the same cases of nimaki's corpus as 0.6.1.
- **How it got faster**: it stopped copying its font, measures text without drawing it first,
  writes numbers with its own code, and reads the text in one pass instead of many. Section
  [How it got faster](#how-it-got-faster) times each change.
- **What could come next**: keeping the font loaded between calls of the public function makes
  it {times(nextTime(0, "public") / nextTime(1, "public"))} faster, with the same SVG to the
  byte. Section [What could come next](#what-could-come-next) tries four ideas.
"""

nbNote """
The first version of this post (26 December) and the post *nimaki and Nimaid* (22 December)
timed Nimaid built with nimaki's own settings. `measure.nim` sits inside nimaki's repository,
and Nim reads the `nim.cfg` of every folder above the program it builds. nimaki's `nim.cfg`
changes the hash functions of Nim's tables (decision 0017, for nimaki's JavaScript build), and
Nimaid is slower with them, mostly when the font is loaded once. Since 27 December Nimaid is
built with `--skipParentCfg`, with Nim's own settings, as its users build it, and every number
of this post was measured again that way. It was found while trying the ideas of
[What could come next](#what-could-come-next): one of them made Nimaid slower in a way that only
nimaki's hash functions explain.
""", nkWarning, "Correction, 27 December 2026"

nbNote """
**Pietro's question** (review of this post, 27 December 2026): what is this about the hash
functions? And does nimaki change the settings of other projects that use it, such as narry?

**The answer.** A table (a dictionary) finds a key by turning it into a number, its *hash*, which
says where in the table to look; the function that does it is the hash function. Nim has two for
strings and two for integers, chosen when a program is compiled. Its default ones multiply 64-bit
numbers, which JavaScript does slowly, so in November nimaki's `nim.cfg` chose the others, which
JavaScript runs well. It could not choose them for JavaScript only, so the C build got them too,
and so did any program compiled inside nimaki's folder, such as this post's `measure.nim`.

A project that uses nimaki, narry included, never got them: Nim reads the settings files of the
program's own folder and the folders above it, not those of the libraries it imports. Since 28
December the switches apply to nimaki's JavaScript build only, as Pietro asked, and the C build
is as fast with Nim's own hashes. The post [Fast hashes for JavaScript only](../js-only-hashes/)
tells it, with the numbers.
""", nkInfo, "From the review, 28 December 2026"

nbText: &"""
## How it was measured

The same program as in the post *nimaki and Nimaid*, `measure.nim`, unchanged, built three
times: with nimaki, with Nimaid 0.6.1 and with Nimaid 0.6.2. Each drew the {thousands(timed)}
cases of the corpus that both nimaki and Nimaid draw, as SVG, kept in memory, {rounds} times
over, and the three builds did that three rounds in turn; the table shows the fastest pass of
the three rounds, and its last two columns how much faster 0.6.2 is than 0.6.1 (gain) and how much slower than nimaki. The three ran one after the other on the same cloud
machine ({tNk["cpu"].getStr}), on one core, so the numbers compare with each other. Nimaid
was built with Nim's own settings and nimaki with its `nim.cfg`, each as its users build it. They do not
compare exactly with the post of 22 December, which ran on another machine.

Nimaid was timed three ways, as before: its public function, which loads the font file for
every diagram; the font loaded once, with each letter written as a shape; and the font loaded
once, with letters written as text.
"""

block:
  type Row = object
    how, before, after, gain, vsNimaki: string
  proc row(how, key: string): Row =
    Row(how: how, before: ms(old(key)), after: ms(new(key)),
        gain: times(old(key) / new(key)), vsNimaki: times(new(key) / render))
  let rows = @[
    row("Nimaid, public call", "public"),
    row("Nimaid, font once, shapes", "fontOnce"),
    row("Nimaid, font once, text", "fontOnceText"),
    Row(how: "nimaki, render", before: "", after: ms(render), gain: "", vsNimaki: times(1.0))]
  let t = tabella(rows, rownameCol = "how"):
    tabHeader "Drawing the cases both draw", &"{timed} cases, fastest of {rounds} passes"
    colsLabel {"how": "renderer", "before": "0.6.1", "after": "0.6.2",
               "gain": "gain", "vsNimaki": "vs nimaki"}
    optCssTheme()
  nbTable t

nbText: """
## How it got faster

All of 0.6.2's speed-ups are in one commit,
[f8bcc9a "Performance improvements"](https://github.com/ghazalialshafi/nimaid/commit/f8bcc9a),
which changes 17 files. To see which change does what, the files of that commit were put on top
of 0.6.1 one group at a time, each group added to the ones before, and each build was timed the
same way as above. A group is a set of files that only compile together. Four groups explain
almost all of it; the other files of the commit are mostly about PNG and GIF output, which was
not timed.
"""

block:
  type Row = object
    change, public, fontOnce, fontOnceText: string
  let names = ["1. no copies of the font", "2. text measured, not drawn",
               "3. numbers written by hand", "4. text read in one pass"]
  proc cell(i: int, key: string): string = ms(step(i, key)) & " (" & change(step(i, key), step(i - 1, key)) & ")"
  var rows = @[Row(change: "0.6.1", public: ms(old("public")), fontOnce: ms(old("fontOnce")),
                   fontOnceText: ms(old("fontOnceText")))]
  for i in 1 .. 4:
    rows.add Row(change: names[i - 1], public: cell(i, "public"), fontOnce: cell(i, "fontOnce"),
                 fontOnceText: cell(i, "fontOnceText"))
  rows.add Row(change: "0.6.2", public: ms(new("public")), fontOnce: ms(new("fontOnce")),
               fontOnceText: ms(new("fontOnceText")))
  let t = tabella(rows, rownameCol = "change"):
    tabHeader "0.6.1, one change at a time", "each change added to the ones above it"
    colsLabel {"change": "after", "public": "public call", "fontOnce": "font once, shapes",
               "fontOnceText": "font once, text"}
    optCssTheme()
  nbTable t

nbText: &"""
In brackets, how much each change moves the time that was left before it. The order matters: a
change that comes later in the list is measured on a program that is already faster. The four
changes, in plain words:

**1. No copies of the font.** A TrueType font is a file of bytes; to find a letter, Nimaid reads
those bytes. In 0.6.1 three of its font functions started with `let d = f.data`. In Nim a
string has value semantics: `let` of a string makes a copy, so every letter looked up copied the
whole font file first. 0.6.2 writes `template d: untyped = f.data` instead, a second name for
the same bytes, with the comment "`let` would copy the whole font". The public call gains the
most ({saved(1, "public")}), since it also loads the font for every diagram, and loading it no
longer copies it either.

```nim
# 0.6.1
let d = f.data
# 0.6.2
template d: untyped = f.data   # `let` would copy the whole font
```

**2. Text measured, not drawn.** To size a box, a renderer needs the width of its label. 0.6.1
found it by laying out the whole label as letter outlines, turning every curve into short lines,
and taking the box around all the points. 0.6.2 keeps the left and right edge of each letter at
each size, adds them up along the line, and only traces the outermost letters exactly, so the
result is the same to the last digit. It also remembers the width of each label it has measured,
since the layout asks for the same label more than once. This takes off {saved(2, "fontOnceText")}
of the time when letters are written as text.

**3. Numbers written by hand.** An SVG is mostly numbers: coordinates, sizes, the outlines of
letters when they are drawn as shapes. 0.6.1 wrote each with `formatFloat`, then trimmed the
trailing zeros, making two or three strings for each number. 0.6.2 has its own `addNum`, which
writes the digits of a rounded integer straight into the output, and falls back on the old way
only when the rounding is close to a half. Letters drawn as shapes are where most numbers are,
so that row gains the most ({saved(3, "fontOnce")}).

**4. Text read in one pass.** Before drawing, Nimaid reads the Mermaid text. On each line of a
flowchart, 0.6.1 looked for the word `direction` with a search that ran to the end of the whole
text, not of the line. For a text of many lines that is many passes over it: the time grows
with the square of its length, which the commit names: "searching the whole source made lexing
quadratic". Two other places took `text[i .. ^1]`, a copy of the rest of the text, only to
check how it starts. 0.6.2 searches only inside the line and checks in place, and its dagre
layout reuses its lists from one layer to the next instead of making new ones.

The other files of the commit, such as the handling of the emoji font, were not looked at
closely: after the four groups the public call takes {ms(step(4, "public"))}, and in 0.6.2
{ms(new("public"))}.
"""

nbText: &"""
## What could come next

Pietro asked what Nimaid could try next. To find out, the instructions of 0.6.2 were counted
with [valgrind](https://valgrind.org)'s callgrind, a tool that runs a program on a simulated
processor and tells how many instructions each function runs. On the cases both draw, letters
as text, font loaded once:

- **memory**: Nim's allocator takes {pct("alloc")} of the instructions to give out memory and
  {pct("dealloc")} to take it back, and copies of strings ({pct("copyString")}) and pieces cut
  out of strings with `substr` ({pct("substr")}) add more;
- **layout**: dagre, the graph layout, takes {pct("dagre")} of the instructions with what it
  calls; its graph names nodes with strings, so finding one hashes a string ({pct("hashString")}
  of all instructions);
- **writing the SVG** takes {pct("svg")}, and **picking the theme** {pct("theme")}: Mermaid's
  theme is built from its table of colours twice for every diagram.

Four ideas were tried, each on top of the ones before, on 0.6.2. Each was checked to draw the
same SVG as 0.6.2, byte for byte, on every case, the three ways. A time moves from run to run on
a shared machine, by a tenth or more; an instruction count does not, so the table has both: the time of the public call and of
the font loaded once with letters as text, and next to each how the count of instructions
changed. The two
need not agree: a change that also reads less memory saves more time than instructions, as the
first idea does.
"""

block:
  type Row = object
    idea, public, publicIns, text, textIns: string
  let names = ["0.6.2", "1. font kept", "2. themes once", "3. --mm:arc", "4. LTO"]
  var rows: seq[Row]
  for i in 0 .. 4:
    var r = Row(idea: names[i], public: ms(nextTime(i, "public")), text: ms(nextTime(i, "fontOnceText")))
    if i > 0:
      r.publicIns = change(nextIns(i, "public"), nextIns(i - 1, "public"))
      r.textIns = change(nextIns(i, "text"), nextIns(i - 1, "text"))
    rows.add r
  let t = tabella(rows, rownameCol = "idea"):
    tabHeader "Ideas for Nimaid, one at a time", "each added to the ones above it"
    colsLabel {"idea": "after", "public": "public", "publicIns": "count",
               "text": "text", "textIns": "count"}
    optCssTheme()
  nbTable t

nbText: &"""
**1. Keep the font loaded.** The public function, `renderMermaidToSvg`, takes the path of a
font file and loads it again for every diagram. Loading it reads the whole file into a new
string and makes a new font, so the outlines and widths that 0.6.2 learned to remember are
thrown away each time. Keeping the font while the path, the time the file changed and its size
stay the same makes the public call {times(nextTime(0, "public") / nextTime(1, "public"))}
faster, almost as fast as loading the font once by hand. It runs
{less(nextIns(1, "public"), nextIns(0, "public"))} fewer instructions, and the time falls by more
than that: the rest is reading the file and filling memory, which an instruction count does not see.
The change is a few lines (`next-font.patch`).

**2. Build each theme once.** Every diagram builds its theme from the table of Mermaid's colours,
and does it twice, once for the drawing and once for its background. Building each of the five
themes once and keeping it saves {less(nextIns(2, "text"), nextIns(1, "text"))} of the
instructions: small, but so is the change (`next-theme.patch`).

**3. `--mm:arc`.** Nim's default memory management, ORC, is reference counting plus a collector
for cycles, objects that point at each other. ARC is the same without the collector, for programs
that make no cycles. It saves {less(nextIns(3, "text"), nextIns(2, "text"))} of the
instructions: not worth the risk of leaking a cycle.

**4. Link-time optimisation.** A C compiler optimises one file at a time; with `-flto` it
optimises the whole program at once, and can inline a small function of one file into another.
Nim makes one C file per module, so this helps Nimaid's many small helpers:
{less(nextIns(4, "text"), nextIns(3, "text"))} fewer instructions, with no change to the code.
It is a flag for whoever builds Nimaid (`--passC:-flto --passL:-flto`), and builds take longer.

Not tried, since each is a larger change: giving dagre's nodes integer ids instead of strings,
and fewer strings made and copied while laying out and writing, which is where most of the
memory work is. The profile above says where to look; it does not say how much each would save.
"""

nbText: """
Only the time was measured. Whether the drawings of 0.6.2 are the same as those of 0.6.1 was not
checked; which diagrams each version draws without an error was, and it is the same list.

## What this changes for the port

Nothing in the port. The post *nimaki and Nimaid* keeps its numbers of 22 December, for 0.6.1,
and now links here, with a note on the correction above.

## Sources

- Nimaid at commit `5015709` (version 0.6.2, 25 December 2026) and `bd5d7cb` (0.6.1):
  [its repository](https://github.com/ghazalialshafi/nimaid) and its CHANGELOG. MIT,
  Copyright (c) Ghazali.
- The forum thread where the update was asked: [nimaki on the Nim forum](https://forum.nim-lang.org/t/14345).
- The numbers: `docs/devlog/data/nimaid_timed_again/measure.sh`, which builds
  `docs/devlog/data/nimaki_and_nimaid/measure.nim` three times and writes `nimaid-0.6.2.json`
  and the three `time-*.json` files in its folder, then once for each step of *How it got
  faster* (`time-step-1.json` to `time-step-4.json`; `--steps` runs only those).
- The ideas: `next.sh` (with `next-font.patch`, `next-theme.patch`, `dump.nim` and `count.nim`)
  writes `next-0.json` to `next-4.json`; `profile.sh` writes `profile.json`. The patches are
  measurements only and are not proposed anywhere.
- The changes: Nimaid's commit [f8bcc9a](https://github.com/ghazalialshafi/nimaid/commit/f8bcc9a);
  the code quoted above is Nimaid's, MIT, Copyright (c) Ghazali.
"""

nbSave
