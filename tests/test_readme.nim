## The drawing at the top of README.md is what its Nim example draws, in light and in dark.
## After a change of the example or of the pin: `nim r -d:updateReadme tests/test_readme.nim`.
import std/[unittest, os, strutils]
import nimaki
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
