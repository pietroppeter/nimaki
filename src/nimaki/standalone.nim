## The option `standalone`: a drawing with its colours written in it. Not a port: Pele has no
## such option (decision 0025).
##
## Pele's drawings ask the page for every colour, `var(--pele-line,#1f1f1f)`, and are as wide as
## their place on the page, `max-width:100%`. Browsers understand both. Many other programs that
## read SVG do not: rsvg-convert paints a drawing black, Inkscape and CairoSVG leave it blank.
## With `standalone`, each question gets the answer Pele gives when the page has none, and the
## picture in a browser stays the same.
##
## It works on the finished SVG, so it is the same for the 33 types. Only the values of
## attributes change, never text, and never what names something (an id, a class, a link, a
## `data-` or `aria-` attribute).
import std/[strutils, tables, math]

type Aliases = Table[string, string]
  ## The variables the root of the drawing sets, such as `--_l`, and what each stands for.

const MAX_NESTED = 40
  ## A fallback can hold a `var()` with a fallback, and so on. Past this depth (only a `style`
  ## written to try it gets there) the value is left as it is.

func closing(s: string, open: int): int =
  ## The `)` of the `(` at `open`, or -1.
  var depth = 0
  for i in open ..< s.len:
    if s[i] == '(': inc depth
    elif s[i] == ')':
      dec depth
      if depth == 0: return i
  -1

func resolved(value: string, aliases: Aliases, level = 0): string =
  ## `value` with each `var(--name,fallback)` replaced by what it stands for: what the root sets,
  ## or else the fallback. One with neither is left as it is.
  if level > MAX_NESTED: return value
  var last = 0
  while true:
    let at = value.find("var(", last)
    if at == -1: break
    let stop = value.closing(at + 3)
    if stop == -1: break
    let inside = value[at + 4 ..< stop]
    let comma = inside.find(',')
    let name = strip(if comma == -1: inside else: inside[0 ..< comma])
    result.add value[last ..< at]
    if name in aliases: result.add aliases[name]
    elif comma != -1: result.add resolved(strip(inside[comma + 1 .. ^1], trailing = false), aliases, level + 1)
    else: result.add value[at .. stop]
    last = stop + 1
  result.add value[last .. ^1]

func channels(hex: string): array[3, float] =
  ## `#fff` or `#e6e6e6`; the colours of the root are always one of the two.
  for i in 0 .. 2:
    let digits = if hex.len == 4: repeat(hex[i + 1], 2) else: hex[2 * i + 1 .. 2 * i + 2]
    result[i] = float(fromHex[int](digits))

func isHex(s: string): bool = s.len in [4, 7] and s[0] == '#' and allCharsInSet(s[1 .. ^1], HexDigits)

func mixed(value: string): string =
  ## A title that an edge runs through is outlined in `color-mix(in srgb,#e6e6e6 50%,#fff)`, which
  ## other programs do not read either: here the colour it makes.
  const start = "color-mix(in srgb,"
  if not value.startsWith(start) or not value.endsWith(")"): return value
  let parts = value[start.len ..< value.high].split({' ', ','})
  if parts.len != 3 or not isHex(parts[0]) or not isHex(parts[2]) or not parts[1].endsWith("%"): return value
  let share = (try: parseFloat(parts[1][0 ..< parts[1].high]) except ValueError: return value) / 100
  let (a, b) = (channels(parts[0]), channels(parts[2]))
  result = "#"
  for i in 0 .. 2: result.add toHex(int(floor(a[i] * share + b[i] * (1 - share) + 0.5)), 2).toLowerAscii

func declarations(style: string): seq[string] =
  ## The declarations of a style attribute. A `;` that ends an entity (`&quot;`) ends none.
  var start = 0
  var entity = false
  for i, c in style:
    if c == '&': entity = true
    elif c == ';':
      if entity: entity = false
      else:
        result.add style[start ..< i]
        start = i + 1
  if start < style.len: result.add style[start .. ^1]

func rootStyle(style: string, aliases: var Aliases): string =
  ## The style of the root without the variables it sets, which go in `aliases`.
  var kept: seq[string]
  for declaration in declarations(style):
    let colon = declaration.find(':')
    if declaration.startsWith("--") and colon != -1:
      aliases[declaration[0 ..< colon]] = resolved(declaration[colon + 1 .. ^1], aliases)
    else: kept.add resolved(declaration, aliases)
  kept.join(";")

func names(attribute: string): bool =
  ## Whether an attribute names something rather than says how it looks.
  attribute in ["id", "class", "href", "xlink:href"] or attribute.startsWith("data-") or
    attribute.startsWith("aria-")

const CORNER = "rx:var(--_r);"

func standalone*(svg: string): string =
  ## The drawing `svg`, as nimaki makes it, with no variables left in it.
  var aliases: Aliases
  var root = true
  var last = 0
  var i = svg.find('<')
  while i != -1:
    if i + 1 >= svg.len or svg[i + 1] notin Letters:   # a closing tag, a comment
      i = svg.find('<', i + 1)
      continue
    # The attributes of a tag, up to its `>`. A `>` in quotes does not end it.
    var j = i + 1
    while j < svg.len and svg[j] != '>':
      if svg[j] != '"':
        inc j
        continue
      let close = svg.find('"', j + 1)
      if close == -1: break
      let value = svg[j + 1 ..< close]
      if "var(" in value or root:
        var start = j - 1                              # the `=`
        while start > i and svg[start - 1] notin Whitespace: dec start
        let name = svg[start ..< max(start, j - 1)]
        if name == "style" and root:
          result.add svg[last .. j]
          result.add rootStyle(value, aliases)
          last = close
        elif not names(name) and "var(" in value:
          result.add svg[last ..< start]
          if name == "style" and value.startsWith("rx:var(--_r)"):
            # Programs that read `rx` as an attribute do not all read it in a style.
            result.add "rx=\"" & aliases.getOrDefault("--_r", "4px").replace("px", "") & "\""
            let rest = if value.len > CORNER.len: value[CORNER.len .. ^1] else: ""
            if rest != "": result.add " style=\"" & resolved(rest, aliases) & "\""
          else: result.add name & "=\"" & mixed(resolved(value, aliases)) & "\""
          last = close + 1
      j = close + 1
    root = false
    i = svg.find('<', j)
  result.add svg[last .. ^1]
