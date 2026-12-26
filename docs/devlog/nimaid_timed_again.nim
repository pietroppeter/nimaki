## devlog: 26 Dec 2026 A | Nimaid 0.6.2, timed again | Nimaid 0.6.2 is a release of performance improvements. Timed again next to 0.6.1 and nimaki, on one machine, it draws the same diagrams three to five times faster, and four changes explain most of it.
## kind: research
import std/[json, math, os, sequtils, strformat, strutils]
import nimib
import tabelline, tabelline/nimib
import ../blocks

nbInit
nb.usePost()

# Every number below comes from the files that `data/nimaid_timed_again/measure.sh` writes.
const here = currentSourcePath().parentDir / "data" / "nimaid_timed_again"

let
  tNk = parseJson(readFile(here / "time-nimaki.json"))
  tOld = parseJson(readFile(here / "time-nimaid-0.6.1.json"))
  tNew = parseJson(readFile(here / "time-nimaid-0.6.2.json"))
  steps = (1 .. 4).mapIt(parseJson(readFile(here / &"time-step-{it}.json")))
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
proc saved(i: int, key: string): string =
  ## How much change `i` takes off, as a share of what was left before it.
  $int(round(100 * (1 - step(i, key) / step(i - 1, key)))) & "%"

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
"""

nbText: &"""
## How it was measured

The same program as in the post *nimaki and Nimaid*, `measure.nim`, unchanged, built three
times: with nimaki, with Nimaid 0.6.1 and with Nimaid 0.6.2. Each drew the {thousands(timed)}
cases of the corpus that both nimaki and Nimaid draw, as SVG, kept in memory, {rounds} times
over; the table shows the fastest pass, and its last two columns how much faster 0.6.2 is than 0.6.1 (gain) and how much slower than nimaki. The three ran one after the other on the same cloud
machine ({tNk["cpu"].getStr}), on one core, so the numbers compare with each other. They do not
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
  proc cell(i: int, key: string): string = ms(step(i, key)) & " (−" & saved(i, key) & ")"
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
In brackets, how much of the time left before it each change takes away. The order matters: a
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

What is left after the four groups ({ms(step(4, "public"))} for the public call, against
{ms(new("public"))} in 0.6.2) is in the other files of the commit, such as the handling of the
emoji font, and was not looked at closely.
"""

nbText: """
Only the time was measured. Whether the drawings of 0.6.2 are the same as those of 0.6.1 was not
checked; which diagrams each version draws without an error was, and it is the same list.

## What this changes for the port

Nothing in the port. The post *nimaki and Nimaid* keeps its numbers of 22 December, for 0.6.1,
and now links here.

## Sources

- Nimaid at commit `5015709` (version 0.6.2, 25 December 2026) and `bd5d7cb` (0.6.1):
  [its repository](https://github.com/ghazalialshafi/nimaid) and its CHANGELOG. MIT,
  Copyright (c) Ghazali.
- The forum thread where the update was asked: [nimaki on the Nim forum](https://forum.nim-lang.org/t/14345).
- The numbers: `docs/devlog/data/nimaid_timed_again/measure.sh`, which builds
  `docs/devlog/data/nimaki_and_nimaid/measure.nim` three times and writes `nimaid-0.6.2.json`
  and the three `time-*.json` files in its folder, then once for each step of *How it got
  faster* (`time-step-1.json` to `time-step-4.json`; `--steps` runs only those).
- The changes: Nimaid's commit [f8bcc9a](https://github.com/ghazalialshafi/nimaid/commit/f8bcc9a);
  the code quoted above is Nimaid's, MIT, Copyright (c) Ghazali.
"""

nbSave
