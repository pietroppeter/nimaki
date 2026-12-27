## devlog: 22 Dec 2026 B | nimaki and Nimaid | Nimaid is another Mermaid renderer written in Nim. This post puts the two side by side, with numbers only: what each draws and outputs, how each does on nimaki's corpus, and how long each takes.
## kind: research
import std/[algorithm, json, math, os, sequtils, strformat, strutils, tables]
import nimib
import tabelline, tabelline/nimib
import ../blocks, ../pele
import nimaki/version

nbInit
nb.usePost()

# Every number below comes from the files that `data/nimaki_and_nimaid/measure.sh` writes: which
# corpus cases each renderer draws, and how long each takes on the cases both draw.
const
  docs = currentSourcePath().parentDir.parentDir
  here = currentSourcePath().parentDir / "data" / "nimaki_and_nimaid"
  repo = docs.parentDir

let
  nk = parseJson(readFile(here / "nimaki.json"))
  nd = parseJson(readFile(here / "nimaid.json"))
  tNk = parseJson(readFile(here / "time-nimaki.json"))
  tNd = parseJson(readFile(here / "time-nimaid.json"))
  nimaidLines = readFile(here / "nimaid-lines.txt").strip.parseInt

proc thousands(n: int): string = insertSep($n, ',')
proc ms(x: float): string = thousands(int(round(x))) & " ms"
proc each(x: float): string = formatFloat(x, ffDecimal, 2) & " ms"
proc times(x: float): string = formatFloat(x, ffDecimal, 1) & "×"

# The four outcomes of a case: drawn by both, by nimaki only, by Nimaid only, by neither.
type Tally = object
  both, nkOnly, ndOnly, neither: int
var byType = initOrderedTable[string, Tally]()
var total: Tally
for id, r in nk:
  let kind = r["type"].getStr
  let a = r["ok"].getBool
  let b = nd[id]["ok"].getBool
  var t = byType.getOrDefault(kind)
  if a and b: inc t.both; inc total.both
  elif a: inc t.nkOnly; inc total.nkOnly
  elif b: inc t.ndOnly; inc total.ndOnly
  else: inc t.neither; inc total.neither
  byType[kind] = t
let
  cases = total.both + total.nkOnly + total.ndOnly + total.neither
  valid = total.both + total.nkOnly
  share = $int(round(100 * total.both / valid))
  timed = tNk["cases"].getInt
  rounds = tNk["rounds"].getInt
  render = tNk["ms"]["render"].getFloat
  public = tNd["ms"]["public"].getFloat
  fontOnce = tNd["ms"]["fontOnce"].getFloat
  fontOnceText = tNd["ms"]["fontOnceText"].getFloat

# nimaki's own lines of Nim, counted the same way as Nimaid's (every line of every .nim file).
var nimakiLines = 0
for path in walkDirRec(repo / "src"):
  if path.endsWith(".nim"): nimakiLines += readFile(path).countLines - 1

# The first line of Nimaid's errors on the cases Pele draws, most frequent first.
var ndErrors = initCountTable[string]()
for id, r in nk:
  if r["ok"].getBool and not nd[id]["ok"].getBool:
    var msg = nd[id]["error"].getStr
    let colon = msg.find(".mmd: ")
    if colon >= 0: msg = msg[colon + 6 .. ^1]
    ndErrors.inc msg
ndErrors.sort()

proc nimaidSvg(name: string): string =
  ## Nimaid's drawing of one of its own examples, as its tool wrote it. Its ids (`g1`, `g2`...)
  ## get a prefix, so two drawings on one page do not share them.
  readFile(here / name & "-nimaid.svg").multiReplace(
    ("id=\"", "id=\"nimaid-" & name & "-"), ("href=\"#", "href=\"#nimaid-" & name & "-"),
    ("url(#", "url(#nimaid-" & name & "-"))

nbText: &"""
## The findings, first

[Nimaid](https://github.com/ghazalialshafi/nimaid) is a Mermaid renderer written in Nim by
Ghazali, [announced on the Nim forum](https://forum.nim-lang.org/t/14285) on 16 November 2026.
Like nimaki, it reads Mermaid text and writes a drawing, without a browser. The two were made
from different starting points: Nimaid from Mermaid itself, nimaki from Pele. This post compares
Nimaid 0.6.1 (3 December 2026) with nimaki {nimakiVersion}.

- **Diagram types**: Nimaid draws 18 of Mermaid's types; nimaki draws all 33 that Pele draws.
- **Output**: Nimaid writes PNG, GIF and SVG; nimaki writes SVG, and the diagram as data.
- **The corpus**: of the {thousands(valid)} diagrams of nimaki's corpus that are of Nimaid's 18
  types and that Pele draws, Nimaid draws {thousands(total.both)} ({share}%) without an error.
- **Speed**: on the {thousands(timed)} diagrams both draw, nimaki takes {ms(render)} in all and
  Nimaid {ms(public)} with its public function, or {ms(fontOnceText)} when the font is loaded
  only once and letters are written as text.
- **Look**: Nimaid follows Mermaid's colours and themes; nimaki follows Pele's.
"""

nbText: """
## Two renderers

Both are Nim libraries that turn Mermaid text into a drawing. Most of what differs follows from
what each one copies. Nimaid copies **Mermaid**: its flowchart reader is a port of Mermaid's
grammar, its layout repeats Mermaid's use of dagre (a layout library for graphs), and its
colours are those of Mermaid's five themes. nimaki copies **Pele**, Obsidian's renderer, byte for
byte, so it has Pele's look and Pele's diagram types.

A **rasteriser** is the part that turns shapes into pixels, for a PNG or a GIF. Nimaid has its
own, written in Nim, and its own font reader, so it measures text with a real font file and can
write each letter as a shape. nimaki writes text as text and measures it with Pele's table of
letter widths, so it needs no font file.
"""

nbText: &"""
| | Nimaid 0.6.1 | nimaki {nimakiVersion} |
|---|---|---|
| Copies | Mermaid | Pele {peleVersion} (Mermaid {mermaidVersion}'s types) |
| Diagram types | 18 | 33 |
| Output | PNG, GIF, SVG | SVG, and the diagram as data (`parse`) |
| Text in the SVG | letters as shapes by default, or as text | text, measured with Pele's table |
| Emoji | drawn in colour from a font it ships | left to the reader's font |
| Themes | Mermaid's five, and `themeVariables` | Pele's colours as CSS variables, light and dark |
| Colours in the SVG | plain colours | CSS variables, or plain colours with the option `standalone` (page [Using nimaki](../../using/)) |
| From the command line | yes | no |
| From other languages | C, Python, WebAssembly (npm) | C, Python |
| In a web page | WebAssembly | JavaScript (`nim js`) |
| Dependencies | none | nitely's `regex` |
| Lines of Nim | {thousands(nimaidLines)} | {thousands(nimakiLines)} |
| Tests against | Mermaid's parser tests, images it keeps | Pele, byte for byte, on the corpus |
| Licence | MIT | MIT |

The 18 types of Nimaid are flowchart, sequence, state, ER, class, gantt, git graph, mindmap,
pie, XY chart, timeline, quadrant, user journey, packet, kanban, radar, treemap and sankey.
Pele draws all of them, and 15 more.
"""

nbText: """
## The same diagram, twice

Two of Nimaid's own examples, first as Nimaid's command line tool draws them, then as nimaki
does. Nimaid's drawings keep their own white background, in both modes of this site.
"""

let complexText = readFile(here / "complex.mmd")
let kanbanText = readFile(here / "kanban.mmd")
nbSvg nimaidSvg("complex"), "A flowchart with two groups, drawn by Nimaid."
nbMermaid complexText, "The same flowchart, drawn by nimaki."
nbSvg nimaidSvg("kanban"), "A kanban board, drawn by Nimaid."
nbMermaid kanbanText, "The same board, drawn by nimaki."

nbText: &"""
## The corpus

nimaki's corpus is the set of test diagrams that nimaki is checked on, taken from Pele's own
tests (post [The referee](../the-referee/)). Kept to the 18 types Nimaid knows, it has
{thousands(nk.len)} cases. Each renderer drew each
case once. A case has one of four outcomes:

- **both draw it**: {thousands(total.both)};
- **only nimaki draws it**: {total.nkOnly}. Pele draws these, and Nimaid stops with an error;
- **only Nimaid draws it**: {total.ndOnly}. Pele stops with an error on these, so nimaki does too;
- **neither draws it**: {total.neither}. Many of Pele's tests check that bad text gives an error.

"Draws it" means that it returns a drawing without an error. It does not say that the drawing is
right: Nimaid's drawings were not compared with Mermaid's here.
"""

block:
  type Row = object
    diagram, both, nkOnly, ndOnly, neither: string
  var rows: seq[Row]
  var kinds = toSeq(byType.keys)
  kinds.sort()
  for k in kinds:
    let t = byType[k]
    rows.add Row(diagram: k, both: $t.both, nkOnly: $t.nkOnly, ndOnly: $t.ndOnly,
                 neither: $t.neither)
  rows.add Row(diagram: "all", both: $total.both, nkOnly: $total.nkOnly, ndOnly: $total.ndOnly,
               neither: $total.neither)
  let t = tabella(rows, rownameCol = "diagram"):
    tabHeader "The corpus, type by type", &"{cases} cases"
    colsLabel {"both": "both", "nkOnly": "nimaki only", "ndOnly": "Nimaid only",
               "neither": "neither"}
    optCssTheme()
  nbTable t

block:
  var lines: seq[string]
  for msg, n in ndErrors:
    lines.add &"- {n} × `{msg}`"
  nbFold &"Nimaid's errors on the {total.nkOnly} cases that only nimaki draws":
    nbText lines.join("\n")

nbText: """
Most of the cases that only Nimaid draws are ER diagrams and XY charts whose text Pele's reader
does not accept and Nimaid reads anyway. The cases that only nimaki draws are of two kinds, as
the fold above lists: text Nimaid's reader does not accept, and edge cases, such as a chart with
no data, which Pele draws empty and Nimaid reports as an error.
"""

nbText: &"""
## Speed

Both renderers drew the {thousands(timed)} cases that both draw, as SVG, in one program, {rounds}
times over; the tables show the fastest pass. Nimaid's public function, `renderMermaidToSvg`,
takes the path of a font file and loads that file for every diagram. Its library also lets a
program load the font once and draw many diagrams, so Nimaid was timed three ways.
"""

block:
  type Row = object
    how, total, perCase, ratio: string
  let rows = @[
    Row(how: "nimaki, render", total: ms(render), perCase: each(render / timed.float),
        ratio: times(1.0)),
    Row(how: "Nimaid, renderMermaidToSvg", total: ms(public),
        perCase: each(public / timed.float), ratio: times(public / render)),
    Row(how: "Nimaid, font loaded once, letters as shapes", total: ms(fontOnce),
        perCase: each(fontOnce / timed.float), ratio: times(fontOnce / render)),
    Row(how: "Nimaid, font loaded once, letters as text", total: ms(fontOnceText),
        perCase: each(fontOnceText / timed.float), ratio: times(fontOnceText / render))]
  let t = tabella(rows, rownameCol = "how"):
    tabHeader "Drawing the cases both draw", &"{timed} cases, fastest of {rounds} passes"
    colsLabel {"how": "renderer", "total": "all cases", "perCase": "per case",
               "ratio": "vs nimaki"}
    optCssTheme()
  nbTable t

nbNote """
Nimaid 0.6.2 (25 December 2026) is a release of performance improvements. Timed again next to
0.6.1 and nimaki on one machine, it is three to five times faster than 0.6.1: post
[Nimaid 0.6.2, timed again](../nimaid-timed-again/). The table above keeps the numbers of 0.6.1.
""", nkInfo, "Update, 26 December 2026"

nbNote """
The times of Nimaid above were measured with Nimaid built with nimaki's `nim.cfg`, which
changes the hash functions of Nim's tables (decision 0017), because `measure.nim` sits inside
nimaki's repository. Nimaid is slower with them, mostly when the font is loaded once. The post
[Nimaid 0.6.2, timed again](../nimaid-timed-again/) builds Nimaid with Nim's own settings and
has the corrected times; the table above is left as it was measured.
""", nkWarning, "Correction, 27 December 2026"

nbText: &"""
The last row is the closest to what nimaki does, since nimaki also writes letters as text. Both
ran on the same cloud machine ({tNk["cpu"].getStr}), on one core.

Speed was measured on SVG only. Nimaid also writes PNG and GIF, which nimaki does not, so there
is nothing to compare there.

## What this changes for the port

Nothing in the port: nimaki follows Pele, and the comparison does not change what Pele draws.
Outside the port, Nimaid has three things nimaki does not: PNG and GIF output, a command line
tool, and a WebAssembly package on npm.

## Sources

- Nimaid at commit `bd5d7cb` (version 0.6.1, 3 December 2026):
  [its repository](https://github.com/ghazalialshafi/nimaid), its README and CHANGELOG. MIT,
  Copyright (c) Ghazali. The two examples and their drawings above are Nimaid's.
- The Nim forum thread: [Nimaid, showcase native mermaid diagram in Nim](https://forum.nim-lang.org/t/14285).
- The numbers: `docs/devlog/data/nimaki_and_nimaid/measure.sh`, which builds `measure.nim` once
  with each renderer and writes `nimaki.json`, `nimaid.json`, `time-nimaki.json` and
  `time-nimaid.json` in the same folder.
- The corpus: `corpus/cases.json`, built from Pele's tests at the pin.
"""

nbSave
