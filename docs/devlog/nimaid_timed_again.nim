## devlog: 26 Dec 2026 A | Nimaid 0.6.2, timed again | Nimaid 0.6.2 is a release of performance improvements. Timed again next to 0.6.1 and nimaki, on one machine, it draws the same diagrams three to five times faster.
## kind: research
import std/[json, math, os, strformat, strutils]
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
  timed = tNk["cases"].getInt
  rounds = tNk["rounds"].getInt
  render = tNk["ms"]["render"].getFloat

proc thousands(n: int): string = insertSep($n, ',')
proc ms(x: float): string = thousands(int(round(x))) & " ms"
proc times(x: float): string = formatFloat(x, ffDecimal, 1) & "×"
proc old(key: string): float = tOld["ms"][key].getFloat
proc new(key: string): float = tNew["ms"][key].getFloat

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
  and the three `time-*.json` files in its folder.
"""

nbSave
