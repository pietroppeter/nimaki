# nimaki for Python

[Mermaid](https://mermaid.js.org) text to SVG, with no browser and no Node. It is
[nimaki](https://github.com/pietroppeter/nimaki), the Nim port of
[Pele](https://github.com/obsidianmd/pele), as a compiled library in a Python package with no
dependencies.

```sh
uv add nimaki   # or: pip install nimaki
```

```python
import nimaki

drawing = nimaki.render('pie title Pets\n  "Dogs" : 386\n  "Cats" : 85', font_size=14)
drawing.svg, drawing.width, drawing.height   # a notebook shows `drawing` as a picture

nimaki.parse("flowchart LR\n  A --> B").model["edges"]   # the diagram as data

try:
    nimaki.render('pie\n  "Dogs" 386')
except nimaki.PeleError as e:
    print(e.code, e.line, e.column, e)
```

## A PNG

A drawing takes its colours from the page it is on. `standalone=True` writes them in the SVG, so
that a program which is not a browser can paint it. Here
[CairoSVG](https://cairosvg.org) does, with two colours of our own:

```python
import cairosvg, nimaki

svg = nimaki.render(
    'pie title Pets\n  "Dogs" : 386\n  "Cats" : 85',
    config={"themeVariables": {"pie1": "#0F7F8E", "pie2": "#E0542B"}},
    standalone=True,
).svg
cairosvg.svg2png(bytestring=svg.encode(), write_to="pets.png", scale=2, background_color="#F6F3EC")
```

<img alt="A pie chart titled Pets: dogs 82% in sea blue, cats 18% in orange" src="https://raw.githubusercontent.com/pietroppeter/nimaki/main/docs/assets/readme/pets.png" width="341">

## Options

The options are Pele's render options in snake case (`max_width`, `id_prefix`, `config`...), and
`standalone=True`; [Using nimaki](https://pietroppeter.github.io/nimaki/using/)
explains them all. Icons and math, which Pele takes as callbacks, are not offered.
Threads may call it; their calls take turns.
A process must not fork while one of its threads draws.

## Build

Wheels for Linux (glibc and musl) and macOS, on x86-64 and arm64, and for Windows on x86-64 are
built by [a workflow](https://github.com/pietroppeter/nimaki/actions/workflows/wheels.yml), which
attaches them to each release and publishes them on PyPI. From a checkout of the repository, with
[uv](https://docs.astral.sh/uv/):

```sh
sh tools/setup.sh               # once: Nim and the dependencies
uv build --wheel python         # python/dist/nimaki-*.whl, for this platform and any Python >= 3.10
uv run --project python pytest python/tests
```
