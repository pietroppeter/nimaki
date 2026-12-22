## The drawing at the top of README.md is what its Nim example draws, in light and in dark.
## The PNG under its Python example is painted by CairoSVG from `pets.svg`, and `pets.svg` is what
## that example draws. After a change of an example or of the pin:
## `nim r -d:updateReadme tests/test_readme.nim` (the PNG needs uv and the cairo library).
import std/[unittest, os, strutils, json, options]
when defined(updateReadme): import std/osproc
import nimaki, nimaki/preprocess
import ../tools/common

const
  folder = repoDir / "docs" / "assets" / "readme"
  dark = "<style>:root{--pele-bg:#0d1117;--pele-fg:#e6edf3;--pele-muted:#9198a1;" &
    "--pele-line:#9198a1;--pele-surface:#151b23;--pele-border:#656c76}</style>"
    ## GitHub's dark colours, given to the drawing through its CSS variables

suite "README":
  let
    readme = readFile(repoDir / "README.md")
    text = readme.split("let text = \"\"\"\n", 1)[1].split("\"\"\"", 1)[0]
    light = render(text).svg
    start = light.find('>') + 1
    drawings = {"diagram.svg": light, "diagram-dark.svg": light[0 ..< start] & dark & light[start .. ^1]}
  for (name, svg) in drawings:
    when defined(updateReadme): writeFile(folder / name, svg)
    test name & " is the drawing of the example":
      check readFile(folder / name) == svg

  test "pets.svg is the drawing of the PNG example, the same in both READMEs":
    let example = readme.split("import cairosvg, nimaki\n", 1)[1].split("```", 1)[0]
    check example in readFile(repoDir / "python" / "README.md")
    let source = example.split("'", 2)[1].replace("\\n", "\n")
    let config = parseJson(example.split("config=", 1)[1].split(",\n", 1)[0])
    let svg = render(source, RenderOptions(standalone: some(true), config: fromJson(config))).svg
    when defined(updateReadme):
      writeFile(folder / "pets.svg", svg)
      let paint = "import cairosvg; cairosvg.svg2png(url='pets.svg', write_to='pets.png', scale=2, " &
        "background_color='#F6F3EC')"
      check execCmdEx("uv run --no-project --with cairosvg python -c " & quoteShell(paint),
                      workingDir = folder).exitCode == 0
    check readFile(folder / "pets.svg") == svg
