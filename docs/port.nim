## The page The port, docs/port/index.html: what nimaki is a port of, how it was made, where it
## stands, why, and the name. The home page says what nimaki does; this page says where it comes
## from. Kept up to date: the numbers come from docs/data/.
import std/[strformat, json]
import nimib
import blocks, site, pele

let cov = loadCoverage()
let corpusCount = parseFile(repoDir / "corpus" / "cases.json")["count"].getInt

nbInit
nb.doc.filename = docsDir / "port" / "index.html"
nb.usePage(section = "The port", cadence = "kept up to date", title = "The port · nimaki", homeHref = "../",
           description = "Where nimaki comes from: Pele, the Mermaid renderer, ported from TypeScript to Nim one explained step at a time.")

nbTitle "The port · kept up to date", "Where nimaki comes from", """
nimaki is a port of [Pele](https://github.com/obsidianmd/pele), the Mermaid renderer that Steph
Ango made for Obsidian: the same program, written again in another language, from TypeScript to
[Nim](https://nim-lang.org).
"""

nbToc

nbText: &"""
## How it is made

The port was made one explained step at a time, and each step has a post in the
[devlog](../devlog/). Pele is the original and nimaki follows it: when the two disagree, nimaki is
wrong. A program draws every one of the {corpusCount.thousands} test diagrams taken from Pele with both, and
compares the two drawings byte for byte. Every diagram on this site is checked in the same way when
the site is built.

The same Nim code is then built two ways. The native build is what Nim adds to Pele: Python and
other languages use it too.
"""

nbMermaid """
flowchart TD
  T[Mermaid text] --> N[nimaki, in Nim]
  N -->|nim c| C[native build]
  N -->|nim js| J[JavaScript build]
  C --> P[Nim programs]
  C --> A[other languages, through C]
  J --> W[web pages and Node]
  P --> S[the same SVG as Pele]
  A --> S
  W --> S
""", "One Nim code, two builds, one drawing: the same bytes as Pele's."

nbText: &"""
## Where it stands

The snapshot of Pele is {pin.link}, which draws every diagram type of Mermaid {pin.mermaid}:
{cov.tsCode.thousands} lines of TypeScript, tests not counted. Ported so far: {cov.portedCode.thousands}.
Each island is a shared part of Pele or a diagram type; it glows like lava when its port starts
and cools to olivine when the Nim draws, byte for byte, the same SVG as Pele.
"""

nbModules(cov, "../modules/")

nbText: """
## Why

To learn how diagrams are drawn from text (parsing, graph layout, measuring text, writing SVG)
by porting a renderer that does all of it in a small, readable codebase; to give
[diagrammari](https://github.com/pietroppeter/diagrammari) an engine that needs no JavaScript
runtime (the native build); to see how far an AI model can carry a long port when each step is small, checked byte
for byte against the original, and explained to a person who reviews it; and for the fun of it.

## The name

In Hawaiian stories, Nāmaka is a goddess of the sea and Pele's older sister. The two quarrelled,
and wherever Pele dug a fire pit down the island chain, Nāmaka's sea followed. nimaki is Nim
plus Nāmaka: the sea once more, after Mermaid, Pele and mari. It is a port, not a rival: every
line here exists because Pele was written first, and written well.
"""

nbText: "## Read more"

nbCards "the pages about the port":
  nbCard("Devlog", "../devlog/", "dated posts", nkInfo):
    nbText "Every step, explained: research, plans and the port itself."
  nbCard("Coverage map", "../coverage/", "kept up to date", nkInfo):
    nbText "Pele part by part and diagram type by type (parse, layout, render), and how much is in Nim."
  nbCard("Roadmap", "../roadmap/", "kept up to date", nkInfo):
    nbText "The phases and their steps, who is on each, and where each one stands."
  nbCard("Decisions", "../decisions/", "kept up to date", nkInfo):
    nbText "The choices of the port, each a short dated record, and the wanted divergences from Pele."
  nbCard("Porting guide", "../porting/", "kept up to date", nkInfo):
    nbText "How Pele's TypeScript is written in Nim here: rules, idiom map, traps."
  nbCard("For coding agents", "../agents/", "kept up to date", nkInfo):
    nbText "The working rules of the repository: how a step, a post and a pull request are made."
nbSave
