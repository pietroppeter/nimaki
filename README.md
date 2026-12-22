# nimaki

nimaki turns [Mermaid](https://mermaid.js.org) text into SVG diagrams, in
[Nim](https://nim-lang.org), Python and JavaScript, with no browser. It is a port of
[Pele](https://github.com/obsidianmd/pele), the Mermaid renderer by Steph Ango and Obsidian, and
draws the same SVG, byte for byte, on all 2118 test diagrams taken from Pele.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme/diagram-dark.svg">
  <img alt="A flowchart: Mermaid text goes into nimaki, which gives an SVG drawing and the diagram as data" src="docs/assets/readme/diagram.svg">
</picture>

## Nim

```sh
nimble install nimaki
```

```nim
import nimaki

let text = """
flowchart LR
  A[Mermaid text] --> B{nimaki}
  B --> C[SVG drawing]
  B --> D[diagram as data]
"""
writeFile "diagram.svg", render(text).svg
```

This writes the drawing above. `render` works the same in programs built with `nim js`.
[Using nimaki](https://pietroppeter.github.io/nimaki/using/) has the options, and how to get a PNG.

## Python

```sh
uv add nimaki   # or: pip install nimaki
```

```python
import nimaki

drawing = nimaki.render("""
pie
  "Dogs" : 386
  "Cats" : 85
""")
print(drawing.svg)
```

In a notebook, `drawing` shows as a picture. The package needs no Nim and no Node. More in [`python/README.md`](python/README.md).

## What it does

- Draws all 33 diagram types of Mermaid 12.1.0: flowcharts, sequence and class diagrams, gantt
  charts, mind maps and the rest. [Try them in the playground](https://pietroppeter.github.io/nimaki/playground/).
- Takes its colours from the page through CSS variables, so one SVG works in light and dark:
  [Theming](https://pietroppeter.github.io/nimaki/theming/).
- Gives the diagram as data too (nodes, edges, labels), with `parse`.
- Runs in web pages: each [release](https://github.com/pietroppeter/nimaki/releases) has a
  `nimaki.js` to load. Other languages can use the [C interface](src/nimaki/capi.h).

## More

The [site](https://pietroppeter.github.io/nimaki/) explains how nimaki was made and how it is
checked against Pele. Releases are in [`CHANGELOG.md`](CHANGELOG.md). To work on it, start from
[`AGENTS.md`](AGENTS.md).

The name is Nim plus Nāmaka, a goddess of the sea in Hawaiian stories and Pele's older sister.

MIT, like Pele: see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE). nimaki is an independent project,
not affiliated with Obsidian, Pele or Mermaid.
