## The option `standalone` (src/nimaki/standalone.nim, decision 0025), on every drawing of the
## corpus: no variable is left, the texts are the same, and nothing else moved.
import std/[unittest, json, os, options, strutils, xmlparser]
import nimaki
import ../tools/common

const fixedNow = 1767225600000.0

func texts(svg: string): string =
  ## What is between the tags.
  var inside = false
  for c in svg:
    if c == '<': inside = true
    elif c == '>' and inside: inside = false
    elif not inside: result.add c

func alone(source: string): string =
  {.cast(noSideEffect).}: render(source, RenderOptions(standalone: some(true), now: some(fixedNow))).svg

suite "standalone":
  test "every drawing of the corpus, with its colours written in it":
    var drawn = 0
    for c in parseFile(repoDir / "corpus" / "cases.json")["cases"]:
      let source = c["source"].getStr
      var plain: RenderResult
      try: plain = render(source, RenderOptions(now: some(fixedNow)))
      except PeleError: continue
      inc drawn
      let svg = alone(source)
      checkpoint c["id"].getStr
      check "var(--" notin svg
      check "color-mix(" notin svg
      check svg.count('<') == plain.svg.count('<')
      check texts(svg) == texts(plain.svg)
      discard parseXml(svg)
    check drawn > 1700

  const flow = "flowchart LR\n  a[\"var(--pele-fg,#000)\"] --> b\n"

  test "it is off unless asked for":
    check render(flow).svg == render(flow, RenderOptions(standalone: some(false))).svg
    check "var(--pele-line,#1f1f1f)" in render(flow).svg

  test "text and names are not touched":
    check "var(--pele-fg,#000)</text>" in alone(flow)

  test "a drawing has a size of its own, and keeps `responsive` when it is asked for":
    check "max-width:100%" notin alone(flow)
    check "max-width:100%" in render(flow, RenderOptions(standalone: some(true), responsive: some(true))).svg

  test "variables of the source: the fallback, or left as they are":
    # Mermaid's `style` takes no parentheses; a palette does.
    let svg = alone("%%{init: {'themeVariables': {'pie1': 'var(--pele-mine, #abc)', 'pie2': 'var(--pele-mine)'}}}%%\n" &
      "pie\n  \"a\" : 1\n  \"b\" : 2\n")
    check "fill=\"#abc\"" in svg
    check "fill=\"var(--pele-mine)\"" in svg

  test "fonts with quotes in their names":
    let svg = render(flow, RenderOptions(standalone: some(true), fontFamily: "\"My; Font\", serif")).svg
    check "var(--pele-font" notin svg
    let named = render(flow, RenderOptions(standalone: some(true), fontFamily: "\"My Font\", serif")).svg
    check "font-family:&quot;My Font&quot;, serif" in named

  test "the colour behind a title that an edge crosses, as the browser would mix it":
    let source = "flowchart TB\n  c1-->a2\n  subgraph one\n  a1-->a2\n  end\n  subgraph two\n  b1-->b2\n  end\n" &
      "  subgraph three\n  c1-->c2\n  end\n  one --> two\n  three --> two\n  two --> c2\n"
    check "color-mix(in srgb,var(--_a) 50%,var(--_bg))" in render(source).svg
    check "stroke=\"#f3f3f3\" stroke-width=\"5\"" in alone(source)
