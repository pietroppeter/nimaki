## The page Using nimaki, docs/using/index.html: every option of `render`, errors, the diagram as
## data, a PNG, threads, and a smaller program, for Nim and for Python. Kept up to date: the code
## runs when the page is built, and the build fails when an option of `RenderOptions` is not in the
## table.
import std/[json, options, os, sequtils, strutils, tables]
import nimib
import blocks
from theme import light
import nimaki
when defined(updatePng): import std/osproc

nbInit
nb.doc.filename = docsDir / "using" / "index.html"
nb.usePage(section = "Using", cadence = "kept up to date", title = "Using nimaki", homeHref = "../",
           description = "Using nimaki from Nim and Python: the options of render, errors, the diagram as data, how to get a PNG, threads and async, and smaller programs.")

nbTitle "Using nimaki · kept up to date", "Using nimaki", """
Everything `render` and `parse` can do, from Nim and from Python: the options, the errors, the
diagram as data, a PNG, threads, and a smaller program. The Nim code on this page runs each time
the page is built.
"""

nbToc

nbText: """
## A drawing

`render` takes Mermaid text and gives the SVG, its size in pixels, the kind of diagram, and the
links in it. The second argument holds the options; leave it out for Pele's defaults.
"""

nbCode:
  import nimaki
  import std/options

  let text = "flowchart LR\n  A[Mermaid text] --> B{nimaki}\n  B --> C[SVG drawing]\n"
  let drawing = render(text, RenderOptions(fontSize: some(14.0), idPrefix: some("fig1")))
  echo drawing.diagramType, ", ", drawing.width, " x ", drawing.height

nbText: """
Most options are an `Option`, so they are written `some(...)`. In Python they are named
arguments:

```python
import nimaki

drawing = nimaki.render(text, font_size=14, id_prefix="fig1")
print(drawing.type, drawing.width, drawing.height)
```

`idPrefix` matters when one page holds several drawings: give each its own.
"""

nbText: """
## The options

They are Pele's, with the same names (Python writes them in snake case: `max_width`). The ones
marked *nimaki only* are not in Pele; they are off unless you ask for them.
"""

type OptionRow = object
  name, group, what: string
const rows = [
  OptionRow(name: "fontSize", group: "text", what: "Size of the text, in pixels (16)."),
  OptionRow(name: "fontFamily", group: "text", what: "The font the text is measured and drawn in, for example `Georgia, serif`."),
  OptionRow(name: "fontFamilyMono", group: "text", what: "The font of parts written in monospace."),
  OptionRow(name: "monospace", group: "text", what: "Which parts are in monospace: `members`, `attributes`, `files`, `messages`."),
  OptionRow(name: "measurer", group: "text", what: "Your own function that measures text. Not in Python."),
  OptionRow(name: "padding", group: "size", what: "Empty space around the drawing, in pixels."),
  OptionRow(name: "maxWidth", group: "size", what: "The width you have, in pixels. Diagrams that can take another shape use it (a phone: 390)."),
  OptionRow(name: "autoDirection", group: "size", what: "Whether a wide flowchart may turn to go down when `maxWidth` is small (yes)."),
  OptionRow(name: "directionBreakpoint", group: "size", what: "The width under which it may turn (640)."),
  OptionRow(name: "responsive", group: "size", what: "Whether the drawing shrinks to fit its place on a page (yes)."),
  OptionRow(name: "standalone", group: "size", what: "*nimaki only.* Colours written in the drawing, for programs that are not browsers: see below."),
  OptionRow(name: "idPrefix", group: "page", what: "Start of the ids in the drawing (`pele`)."),
  OptionRow(name: "links", group: "page", what: "Whether links written in the diagram are kept."),
  OptionRow(name: "linkRel", group: "page", what: "The `rel` of these links (`noopener`)."),
  OptionRow(name: "linkSchemes", group: "page", what: "Which kinds of address a link may have (`https`, `mailto`...)."),
  OptionRow(name: "images", group: "page", what: "Whether images written in the diagram are kept."),
  OptionRow(name: "imageSchemes", group: "page", what: "Which kinds of address an image may have."),
  OptionRow(name: "icons", group: "page", what: "A function that gives the SVG of an icon by its name. Not in Python."),
  OptionRow(name: "math", group: "page", what: "A function that draws a formula written between `$$`. Not in Python."),
  OptionRow(name: "limit", group: "limits", what: "The longest text to read, in characters (50,000)."),
  OptionRow(name: "outputLimit", group: "limits", what: "The longest SVG to give, in characters (4,000,000)."),
  OptionRow(name: "maxEdges", group: "limits", what: "The most arrows in a flowchart (5,000)."),
  OptionRow(name: "config", group: "other", what: "Mermaid's configuration, as an `init` directive would set it."),
  OptionRow(name: "now", group: "other", what: "The time a gantt chart takes as now, in milliseconds since 1970."),
]
# The table holds every field of RenderOptions, and nothing else.
block:
  var fields: seq[string]
  for name, _ in RenderOptions().fieldPairs: fields.add name
  for name in fields: doAssert rows.anyIt(it.name == name), "the table of options lacks " & name
  for row in rows: doAssert row.name in fields, "no such option: " & row.name

proc optionTable(group: string): string =
  result = "| Option | What it does |\n|---|---|\n"
  for row in rows:
    if row.group == group: result.add "| `" & row.name & "` | " & row.what & " |\n"

nbText: "### Text\n\n" & optionTable("text")
nbText: "### Size and look\n\n" & optionTable("size")
nbText: "### Links, images, ids\n\n" & optionTable("page")
nbText: "### Limits\n\n" & optionTable("limits")
nbText: "### The rest\n\n" & optionTable("other")

nbText: """
The limits protect a program that draws text written by other people. A text past a limit gives an
error, not a drawing.

## Errors

A text that cannot be drawn raises `PeleError`, with the message Pele gives. `code` says which kind
it is: `syntax`, `semantic` (the text reads well, but means something impossible), `limit`, or
`unsupported-diagram`. `line` and `column` say where, counted from 1; they are 0 when there is no place to show.
"""

nbCode:
  try:
    discard render("pie\n  \"Dogs\" 386\n")
  except PeleError as error:
    echo error.code, ", line ", error.line, ", column ", error.column
    echo error.msg

nbText: """
In Python: `except nimaki.PeleError as error`, with the same fields.

## The diagram as data

`parse` reads a diagram without drawing it. `modelJson` (in `nimaki/modeljson`) writes what it read
as JSON, in the shape of Pele's own model:
"""

nbCode:
  import nimaki/modeljson
  import std/json

  let diagram = parse("flowchart LR\n  A[Start] --> B[End]\n")
  let data = modelJson(diagram)
  echo data["type"].getStr, ", ", data["edges"].len, " arrow"
  echo data["edges"][0]["start"], " to ", data["edges"][0]["end"]

nbText: """
Every kind of diagram has a Nim type too. Import the module that declares it, in
`nimaki/diagrams/`, and convert the `model` field:
"""

nbCode:
  import std/tables
  import nimaki/diagrams/pie/model

  let pie = PieModel(parse("pie title Pets\n  \"Dogs\" : 386\n  \"Cats\" : 85\n").model)
  echo pie.title
  for name, value in pie.sections: echo name, ": ", value

nbText: """
These types follow Pele's files and may change from one release to the next; the JSON changes
less. A model can be drawn, more than once and with other options: `render(model, options)`.

In Python, `nimaki.parse(text).model` is the same JSON, as a dictionary.

## A PNG, or any program that is not a browser

nimaki draws SVG. To make a PNG, draw it with `standalone` and give the SVG to a program that
paints it. The colours here are in the diagram itself, with Mermaid's own `style`:
"""

# The PNGs are kept in the repository, each with the SVG it was painted from, so that building the
# pages needs no other program. After a change of the diagram or of the pin, build this page with
# -d:updatePng (it needs rsvg-convert); tests/test_readme.nim does the same for the pie.
const
  source = """
flowchart LR
  A[Mermaid text] --> B{nimaki}
  B --> C[SVG drawing]
  C --> D[PNG]
""" & "  style B fill:" & light.secondary & ",stroke:" & light.secondary & ",color:#fff\n" &
      "  style D fill:" & light.primary & ",stroke:" & light.primary & ",color:#fff\n"
  paint = "rsvg-convert --zoom 2 --background-color '" & light.paper & "' diagram.svg -o diagram.png"

block:
  let folder = docsDir / "assets" / "using"
  let svg = render(source, RenderOptions(standalone: some(true))).svg
  when defined(updatePng):
    writeFile(folder / "diagram.svg", svg)
    doAssert execCmdEx(paint, workingDir = folder).exitCode == 0
  doAssert readFile(folder / "diagram.svg") == svg, "the PNG is of another drawing: build with -d:updatePng"

nbText: """
```nim
import nimaki
import std/[options, osproc]

let source = QUOTES
SOURCEQUOTES
writeFile "diagram.svg", render(source, RenderOptions(standalone: some(true))).svg
discard execCmd("PAINT")
```
""".multiReplace({"QUOTES": "\"\"\"", "SOURCE": source, "PAINT": paint})

nbImage(url = "assets/using/diagram.png",
        caption = "diagram.png, painted by rsvg-convert",
        alt = "A flowchart as a PNG: Mermaid text, then nimaki in sea blue, then SVG drawing, then PNG in orange")

nbText: """
In Python, with CairoSVG. A pie has no `style`; its colours are in Mermaid's configuration, as
`pie1`, `pie2` and so on:

```python
import cairosvg""" & readFile(repoDir / "README.md").split("```python\nimport cairosvg", 1)[1].split("```", 1)[0] & "```\n"

nbImage(url = "assets/readme/pets.png",
        caption = "pets.png, painted by CairoSVG",
        alt = "A pie chart as a PNG, titled Pets: dogs 82% in sea blue, cats 18% in orange")

nbText: """
Why the option? A drawing normally asks the page for its colours, with CSS variables
([Theming](../theming/)). Browsers understand that; many other programs do not, and paint
everything black or nothing at all. With `standalone` the colours are written in the drawing. It
was tried with rsvg-convert 2.58, Inkscape 1.2 and CairoSVG 2.9. In a browser the picture stays the same.
"""

nbCode:
  let page = render("pie\n  \"a\" : 1\n").svg
  let alone = render("pie\n  \"a\" : 1\n", RenderOptions(standalone: some(true))).svg
  echo "normal:     ", page.count("var(--"), " variables"
  echo "standalone: ", alone.count("var(--"), " variables"

nbText: """
Two things to know. The drawing has no background: give the program one, as above. And the program
needs the font: without `fontFamily`, the text is in the system's sans-serif font, which may be a
little wider or narrower than the one nimaki measured.

## Threads and async

`render`, `parse` and `modelJson` may be called from any thread, and from an async handler:

```nim
import std/[asynchttpserver, asyncdispatch]
import nimaki

proc handle(request: Request) {.async, gcsafe.} =
  await request.respond(Http200, render(request.body).svg,
                        newHttpHeaders({"Content-Type": "image/svg+xml"}))
```

The calls take turns: one drawing at a time in each program. This works with Nim's usual memory
managers (ORC, ARC). With `--mm:refc` the compiler refuses it.
If threads that *another language* started call your Nim library, build it with `-d:useMalloc`
([decision 0026](../decisions/#0026-one-drawing-at-a-time-from-any-thread)).

In Python, threads may call it too, and wait for each other in the same way.

## A smaller program

A program holds all 33 kinds of diagram. If yours needs a few, name them when you build it, and the
rest is left out:

```sh
nim c -d:release -d:nimakiTypes=flowchart,sequence,pie program.nim
```

A diagram of another kind then gives an `unsupported-diagram` error.

## A faster JavaScript build

Built with `nim js`, a program hashes the keys of Nim's tables with functions made for 64-bit
processors, which JavaScript runs slowly. Two switches pick hashes that JavaScript runs well:

```sh
nim js -d:danger -d:nimStringHash2 -d:nimIntHash1 program.nim
```

They change nothing in the drawings, and they apply to the whole program, so give them only to
the JavaScript build: the C build is as fast without them. nimaki's own JavaScript files, those of
its releases, are built with them
([decision 0027](../decisions/#0027-fast-hashes-for-the-javascript-build-only)).
"""

nbNote """
The [playground](../playground/) is the place to try a diagram, [Theming](../theming/) explains
the colours on a web page, and [Decisions](../decisions/) lists the few places where nimaki
differs from Pele on purpose.
""", nkInfo, "More"

nbSave
