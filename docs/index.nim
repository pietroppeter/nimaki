## The home page, docs/index.html: what nimaki does and how to use it, from Nim, Python and a web
## page. Where it comes from is on the page The port (docs/port.nim).
import std/strformat
import nimib
import blocks, site, pele
import nimaki

let cov = loadCoverage()
let posts = devlogPosts()

nbInit
nb.doc.filename = docsDir / "index.html"
nb.usePage(title = "nimaki", cadence = "kept up to date",
           description = "nimaki turns Mermaid text into SVG diagrams, in Nim, Python and JavaScript, with no browser.")

nbTitle "Mermaid diagrams for Nim and Python", "nimaki: diagrams from text", """
nimaki turns [Mermaid](https://mermaid.js.org), a small language that describes a diagram in a few
lines of text, into an SVG drawing: a picture that every browser shows and that stays sharp at any
size. It works from Nim, Python and JavaScript.
"""

nbText: """
## Nim

```sh
nimble install nimaki
```

After `import nimaki`, `render` turns the text into a drawing. This code runs when the page is built:
"""

nbCode:
  let text = """
flowchart LR
  A[Mermaid text] --> B{nimaki}
  B --> C[SVG drawing]
  B --> D[diagram as data]
"""
  let drawing = render(text)
  echo drawing.width, " x ", drawing.height
doAssert drawing.svg == mermaidSvg(text)   # checked against Pele, as every diagram of the site
nbSvg drawing.svg, "What `drawing.svg` holds."

nbText: """
## Python

```sh
uv add nimaki   # or: pip install nimaki
```

```python
import nimaki

drawing = nimaki.render('''
pie
  "Dogs" : 386
  "Cats" : 85
''')
print(drawing.svg)
```
"""

nbSvg mermaidSvg("\npie\n  \"Dogs\" : 386\n  \"Cats\" : 85\n"), "What it draws. In a notebook, `drawing` shows as this picture."

nbText: """
The package needs no Nim and no Node. Its
[README](https://github.com/pietroppeter/nimaki/tree/main/python) has the options.

## A web page

Load `nimaki.js`, from a [release](https://github.com/pietroppeter/nimaki/releases), and draw into
an element of the page:

```js
const box = document.querySelector("#diagram")
nimaki.mount(box, text)
```

The [playground](playground/) draws this way, in your browser: try your own text there.
"""

nbText: &"""
## What it does

- **Draws all {cov.diagrams.len} diagram types** of Mermaid {pin.mermaid}: flowcharts, sequence and class
  diagrams, gantt charts, mind maps and the rest.
- **Needs no browser**: it fits a command line tool, a web server, a site generator, a notebook.
- **Takes its colours from the page**, so one drawing works in light and dark: try the ☾ / ☀ button
  at the top. [Theming](theming/) explains how.
- **Gives the diagram as data too** (nodes, edges, labels), with `parse`.

## The story

nimaki is a port of [Pele](https://github.com/obsidianmd/pele), the Mermaid renderer by Steph Ango
and Obsidian, from TypeScript to [Nim](https://nim-lang.org). It draws the same SVG as Pele, byte
for byte. The name comes from Nāmaka, a goddess of the sea in Hawaiian stories and Pele's older
sister. [The port](port/) tells how it was made, and why.

## Where to go
"""

nbCards "the pages of the site":
  nbCard("Using nimaki", "using/", "kept up to date", nkInfo):
    nbText "Every option of `render`, errors, the diagram as data, a PNG, threads and async, from Nim and from Python."
  nbCard("Playground", "playground/", "kept up to date", nkInfo):
    nbText "Diagrams drawn by nimaki in your browser, and a box to try your own Mermaid text."
  nbCard("Theming", "theming/", "kept up to date", nkInfo):
    nbText "How a drawing takes its colours and fonts from the page: the `--pele-*` variables, light and dark, palettes."
  nbCard("Benchmark", "benchmark/", "kept up to date", nkInfo):
    nbText "How fast nimaki draws in C, in JavaScript and in WebAssembly, next to Pele, and how it is measured."
  nbCard("The port", "port/", "kept up to date", nkInfo):
    nbText "Where nimaki comes from: Pele, how it was ported to Nim, where the port stands, and the name."
  nbCard("Devlog", "devlog/", "dated posts", nkInfo):
    nbText "Every step, explained: research, plans and the port itself."

if posts.len > 0:
  nbText: "## Latest posts"
  nbCards "the latest posts":
    for i, p in posts:
      if i >= 3: break
      nbCard(p.title, "devlog/" & p.slug & "/", &"{p.stamp} · {p.kind}", (if p.kind == "port": nkPele elif p.kind == "research": nkNim else: nkInfo)):
        nbText p.lede
nbSave
