## port-of: src/preprocess.ts
## port-status: conformant
import std/[strutils, json, tables, sets]
import deep, errors, js, jsregex
import util/yaml

type
  Config* = YamlValue
    ## `{ [key: string]: YamlValue }`: always a record (kind yMap).

  Preprocessed* = object
    text*: string
    title*: string        ## "" for undefined
    config*: Config
    withComments*: string ## the text before its comment lines are removed
    lineOffset*: int      ## the number of front matter lines before it

  Steps* = ref seq[seq[Edit]]
    ## The edits of each step, recorded only when a source position is needed (nil otherwise).

const
  RE_COMMENT = jsre"/^\s*%%(?!{)[^\n]+\n?/gm"
  RE_HTML_TAG = jsre"/<(\w+)([^>]*)>/g"
  RE_ATTR = jsre"""/="([^"]*)"/g"""
const UNSAFE_KEYS = ["__proto__", "constructor", "prototype"].toHashSet

func isLineTerminatorAt(s: string, i: int): bool =
  ## [\n\r  ] at byte i
  if i >= s.len: return false
  if s[i] in {'\n', '\r'}: return true
  s.continuesWith(" ", i) or s.continuesWith(" ", i)

proc removeSpans(text: string, spans: seq[(int, int)], steps: Steps): string =
  if steps != nil:
    var edits: seq[Edit]
    for (a, b) in spans: edits.add (a, b, 0, 0)
    steps[].add edits
  var last = 0
  for (a, b) in spans:
    result.add text[last ..< a]
    last = b
  result.add text[last .. ^1]

proc removeAll(text: string, re: JsRegExp, steps: Steps): string =
  if steps != nil: steps[].add replacements(text, re, 0)
  text.replace(re, "")

proc cleanupComments*(text: string, steps: Steps = nil): string =
  # Each text handed over, not copied, in nim js (`handOver`); then `trimStart()`.
  var removed: string
  if text.hasText("%%"): handOver(removed, removeAll(text, RE_COMMENT, steps))
  else: handOver(removed, text)
  var i = 0
  while i < removed.len:
    let n = spaceLenAt(removed, i)
    if n == 0: break
    i += n
  if steps != nil: steps[].add @[(0, i, 0, 0)]
  if i == 0: handOver(result, removed)
  else: handOver(result, removed[i .. ^1])

func normalizeLineBreaks*(text: string): string =
  if '\r' in text: text.replace(jsre"/\r\n?/g", "\n") else: text

func isLineBreak(text: string, i: int): bool = i < text.len and text[i] in {'\n', '\r'}

type FrontMatter = object
  indent, body: string
  length: int

proc matchFrontMatter(text: string): (bool, FrontMatter) =
  ## Finds a `---` fenced YAML block at the start of the text the way Mermaid's front matter
  ## regex does.
  var cursor = 0
  while cursor < text.len and isJsSpaceAt(text, cursor) and not isLineBreak(text, cursor):
    cursor += codePointAt(text, cursor).size
  let indent = text[0 ..< cursor]
  if not text.continuesWith("---", cursor): return

  var openingEnds: seq[int]
  var i = cursor + 3
  while i < text.len and isJsSpaceAt(text, i):
    if isLineBreak(text, i): openingEnds.add i
    i += codePointAt(text, i).size
  if openingEnds.len == 0: return

  let fence = indent & "---"
  proc closingEnd(i: int): int =
    if not isLineBreak(text, i) or not text.continuesWith(fence, i + 1): return -1
    var last = -1
    var j = i + 1 + fence.len
    while j < text.len and isJsSpaceAt(text, j):
      if isLineBreak(text, j): last = j
      j += codePointAt(text, j).size
    last

  let needle = "\n" & fence
  var lastFence = -1
  var k = text.rfind(needle)
  while k > openingEnds[0]:
    if closingEnd(k) != -1:
      lastFence = k
      break
    k = if k - 1 >= 0: text.rfind(needle, last = k - 1 + needle.len - 1) else: -1
  if lastFence == -1: return

  var openingEnd = openingEnds[0]
  for candidate in openingEnds:
    if candidate < lastFence: openingEnd = candidate

  let bodyStart = openingEnd + 1
  let firstAt = if bodyStart > 0: bodyStart - 1 else: 0
  var j = text.find(needle, firstAt)
  while j != -1 and j <= lastFence:
    if j >= bodyStart:
      let stop = closingEnd(j)
      if stop != -1:
        return (true, FrontMatter(indent: indent, body: text[bodyStart ..< j], length: stop + 1))
    j = text.find(needle, j + 1)

proc merge(target, source: Config): Config =
  ## Pele's recursive `merge`, with a list of its own: a config can be nested as deep as its text
  ## is long.
  var todo = @[(target, source)]
  while todo.len > 0:
    let (into, values) = todo.pop()
    for key, value in values.fields:
      if key in UNSAFE_KEYS: continue
      let current = into.fields.getOrDefault(key, nil)
      if isRecord(value):
        if isRecord(current): todo.add (current, value)
        else:
          let copy = ymap()
          into.fields[key] = copy
          todo.add (copy, value)
      else: into.fields[key] = value
  target

proc fromJson*(j: JsonNode): YamlValue =
  ## A JSON value as the YAML value frontmatter would give (used for `config` in options), read
  ## without recursion, as `merge`.
  var todo: seq[(JsonNode, YamlValue)]
  proc shallow(j: JsonNode): YamlValue =
    ## The value itself; the items of a list or a map come later, from `todo`.
    case j.kind
    of JNull: ynull()
    of JBool: ybool(j.bval)
    of JInt: ynum(float(j.num))
    of JFloat: ynum(j.fnum)
    of JString: ystr(j.str)
    of JArray, JObject:
      let list = if j.kind == JArray: yseq(@[]) else: ymap()
      todo.add (j, list)
      list
  result = shallow(j)
  while todo.len > 0:
    let (source, into) = todo.pop()
    if source.kind == JArray:
      for it in source.elems: into.items.add shallow(it)
    else:
      for k, v in source.fields: into.fields[k] = shallow(v)

type DirectiveMatch = object
  first, last: int
  kind: string           ## match[1] ?? match[2]
  hasArgs: bool          ## match[4] !== undefined
  args: string

proc matchDirective(s: string, p: int): (bool, DirectiveMatch) =
  ## /%{2}{\s*(?:(\w+)\s*:|(\w+))\s*(?:(\w+)|((?:(?!}%{2}).|\r?\n)*))?\s*(?:}%{2})?/i at p.
  ## A scanner, not the regex (decision 0016): the engine keeps the capture of the repeated
  ## group for every character it reads, and stops (a RangeDefect past 32,767 of them) on a
  ## long unclosed directive, which Pele's stress tests write.
  if not s.continuesWith("%%{", p): return
  var i = p + 3
  # A template, not a closure: a closure that captures `s` copies it at every call (nim js
  # copies the whole source, which made 12,000 unclosed directives take seconds).
  template spaces(at: var int) =
    while true:
      let n = spaceLenAt(s, at)
      if n == 0: break
      at += n
  spaces(i)
  if i >= s.len or not isWordChar(s[i]): return
  let w0 = i
  while i < s.len and isWordChar(s[i]): inc i
  var m = DirectiveMatch(first: p, kind: s[w0 ..< i])
  var j = i
  spaces(j)
  if j < s.len and s[j] == ':': i = j + 1
  spaces(i)
  if i < s.len and isWordChar(s[i]):
    while i < s.len and isWordChar(s[i]): inc i
  else:
    let a0 = i
    while i < s.len:
      if s.continuesWith("}%%", i): break
      if s[i] == '\n': inc i
      elif s[i] == '\r':
        if i + 1 < s.len and s[i + 1] == '\n': i += 2
        else: break
      elif s.isLineTerminatorAt(i): break
      else: i += codePointAt(s, i).size
    m.hasArgs = true
    m.args = s[a0 ..< i]
  spaces(i)
  if s.continuesWith("}%%", i): i += 3
  m.last = i
  (true, m)

proc directiveMatches(s: string): seq[DirectiveMatch] =
  var p = s.findText("%%{")
  while p != -1:
    let (ok, m) = matchDirective(s, p)
    if ok:
      result.add m
      p = s.findText("%%{", max(m.last, p + 1))
    else:
      p = s.findText("%%{", p + 1)

proc directives(text: string, config: Config, steps: Steps): string =
  # Handed over, not copied, in nim js (`handOver`; see preprocess).
  if "%%{" notin text:
    handOver(result, text)
    return
  let normalized = jsTrim(text).replace(jsre"/'/g", "\"")
  for match in directiveMatches(normalized):
    let kind = match.kind
    if kind == "wrap":
      config.fields["wrap"] = ybool(true)
    elif (kind == "init" or kind == "initialize") and match.hasArgs and match.args != "":
      try:
        let json = jsonParse(jsTrim(match.args))
        let args = fromJson(json)
        release(json)
        if isRecord(args): discard merge(config, args)
      except CatchableError:
        discard # Mermaid ignores an init directive whose body is not valid JSON.
  var spans: seq[(int, int)]
  for m in directiveMatches(text): spans.add (m.first, m.last)
  handOver(result, removeSpans(text, spans, steps))

proc preprocess*(source: string, steps: Steps = nil): Preprocessed =
  ## `steps` maps normalized source to `withComments`.
  # `text` is only ever replaced, never changed in place, so in nim js it can share the source and
  # each new text is handed over (`handOver`), not copied: the source can be megabytes long.
  var text: string
  handOver(text, (if '\r' in source: normalizeLineBreaks(source) else: source))
  # A tag needs a closing bracket, so nothing after the last one can match.
  let lastClose = if '<' in text: text.rfind('>') else: -1
  if lastClose > 0:
    handOver(text, text[0 .. lastClose].replace(RE_HTML_TAG, func (m: JsMatch): string =
      "<" & m[1] & m[2].replace(RE_ATTR, "='$1'") & ">") & text[lastClose + 1 .. ^1])

  let config = ymap()
  var title = ""
  var lineOffset = 0

  var front: FrontMatter
  var found = false
  if text.hasText("---"): (found, front) = matchFrontMatter(text)
  if found:
    let body =
      if front.indent.len > 0:
        var lines: seq[string]
        for line in front.body.split('\n'):
          lines.add(if line.startsWith(front.indent): line[front.indent.len .. ^1] else: line)
        lines.join("\n")
      else: front.body
    var parsed: YamlValue
    try:
      parsed = parseYaml(body)
    except CatchableError as error:
      raise newPeleError("Front matter is not valid YAML. " & error.msg, "syntax")
    if isRecord(parsed):
      if truthy(parsed["title"]): title = jsStr(parsed["title"])
      if isRecord(parsed["config"]): discard merge(config, parsed["config"])
      if truthy(parsed["displayMode"]):
        var gantt = config["gantt"]
        if not isRecord(gantt):
          gantt = ymap()
          config.fields["gantt"] = gantt
        gantt.fields["displayMode"] = ystr(jsStr(parsed["displayMode"]))
    var i = text.find('\n')
    while i != -1 and i < front.length:
      inc lineOffset
      i = text.find('\n', i + 1)
    handOver(text, text[front.length .. ^1])
    if steps != nil: steps[].add @[(0, front.length, 0, 0)]

  handOver(text, directives(text, config, steps))
  handOver(result.text, cleanupComments(text))
  result.title = title
  result.config = config
  handOver(result.withComments, text)
  result.lineOffset = lineOffset

const
  RE_ENTITY = jsre"/#\w+;/g"
  RE_INT = jsre"/^\+?\d+$/"
let
  RE_LINE_BREAK = newRegExp("[\\n\\r" & "\u2028\u2029" & "]", "g")

proc recording(steps: Steps): int =
  ## Starts the edits of a new step; returns its index (-1 when not recording).
  if steps == nil: return -1
  steps[].add @[]
  steps[].high

proc dropColorSemicolons(text: string, keyword: string, steps: Steps): string =
  ## Does what Mermaid's `text.replace(/keyword.*:\S*#.*;/g, drop the last character)` does:
  ## on a line where the keyword is followed by a colon, a color-like `#`, and later a
  ## semicolon, the last semicolon goes. Mermaid's regex backtracks without bound; this is
  ## one pass.
  let edits = recording(steps)
  var start = text.find(keyword)
  if start == -1: return text
  var output = ""
  var last = 0
  while start != -1:
    let stop = RE_LINE_BREAK.matchEnd(text, start)
    let lineEnd = if stop >= 0: stop - 1 else: text.len
    var afterColon = false
    var hash = -1
    var j = start + keyword.len
    while j < lineEnd:
      let (c, size) = codePointAt(text, j)
      if c == 58:
        afterColon = true
      elif c == 35:
        if afterColon:
          hash = j
          break
      elif isJsSpace(c):
        afterColon = false
      j += size
    if hash != -1:
      # Only a semicolon after the `#` counts: the search stops there, not at the start of the
      # text (1,600 classDef lines without one read the whole text back each).
      let semi = if lineEnd - 1 > hash: text.rfind(';', start = hash + 1, last = lineEnd - 1) else: -1
      if semi > hash:
        if edits >= 0: steps[edits].add (semi, semi + 1, 0, 0)
        output.add text[last ..< semi]
        last = semi + 1
    start = if lineEnd >= text.len: -1 else: text.find(keyword, lineEnd + 1)
  if last == 0: text else: output & text[last .. ^1]

proc encodeEntities*(text: string, steps: Steps = nil): string =
  ## Mermaid hides `#name;` entity codes behind placeholder characters so `#` and `;` survive
  ## parsing.
  if '#' notin text: return text
  let text = dropColorSemicolons(dropColorSemicolons(text, "style", steps), "classDef", steps)
  let edits = recording(steps)
  text.replace(RE_ENTITY, proc (m: JsMatch): string =
    let inner = m[0][1 ..< m[0].len - 1]
    let number = RE_INT.test(inner)
    result = (if number: "ﬂ°°" else: "ﬂ°") & inner & "¶ß"
    if edits >= 0: steps[edits].add (m.index, m.stop, result.len, (if number: 3 else: 2)))
