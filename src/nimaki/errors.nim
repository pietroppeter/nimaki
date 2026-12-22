## port-of: src/errors.ts
## port-status: conformant
##
## Offsets here are byte offsets in UTF-8 text; `locate` turns the column into UTF-16 code units,
## as JavaScript counts it (decision 0011).
import std/strutils
import js, jsregex

type
  PeleError* = object of CatchableError
    ## An error Pele throws. `code` is one of `unsupported-diagram`, `syntax`, `semantic`,
    ## `limit`, as in Pele: a type a build does not draw (`-d:nimakiTypes`) is `unsupported-diagram`.
    code*: string
    diagramType*: string   ## Pele's `type` ("" for null)
    mermaidType*: string
    line*, column*: int
    snippet*: string

  JsRangeError* = object of CatchableError
    ## What JavaScript throws as a RangeError (a stack overflow, an invalid code point):
    ## render() reports it as a `limit` error, as Pele does.

  ErrorInfo* = object
    diagramType*, mermaidType*: string
    line*, column*: int
    snippet*: string

proc newPeleError*(message: string, code = "syntax", info = ErrorInfo()): ref PeleError =
  (ref PeleError)(msg: message, code: code, diagramType: info.diagramType,
                  mermaidType: info.mermaidType, line: info.line, column: info.column,
                  snippet: info.snippet)

proc newPeleError*(message, code, diagramType: string): ref PeleError =
  newPeleError(message, code, ErrorInfo(diagramType: diagramType))

type
  Edit* = tuple[first, last, length, marks: int]
    ## Input range [first, last) replaced by `length` output bytes (`[from, to, length]`). `marks`
    ## is 0, or the characters written before the name of an entity code (see `codeUnits`).

func replacements*(text: string, re: JsRegExp, length: int): seq[Edit] =
  for m in re.matches(text): result.add (m.index, m.stop, length, 0)

func codeUnits(edit: Edit, at: int): int =
  ## The UTF-16 units before byte `at` of an edit's output. Pele counts these in a placeholder, and
  ## its characters (`ﬂ°`, or `ﬂ°°`, before the name and `¶ß` after it) take more bytes than
  ## units; what the other edits write is ASCII.
  if edit.marks == 0: return at
  let head = 1 + 2 * edit.marks    # `ﬂ` is three bytes, each `°` two
  let tail = edit.length - 4       # `¶` and `ß` are two each
  if at == 0: 0
  elif at < head: (at - 1) div 2
  elif at < tail: at - head + edit.marks
  else: tail - head + edit.marks + (at - tail) div 2

func stepInput(edits: seq[Edit], at: int): int =
  var shift = 0
  for edit in edits:
    let (first, last, length, _) = edit
    let start = first - shift
    if at < start: break
    if at < start + length: return first + min(codeUnits(edit, at - start), last - first - 1)
    shift += last - first - length
  at + shift

func inputOffset*(steps: seq[seq[Edit]], at: int): int =
  result = at
  for s in countdown(steps.high, 0): result = stepInput(steps[s], result)

type
  Origin* = object
    parsed*: string
    find*: proc (offset: int): (string, int)

var origin: ref Origin

proc locatingIn*[T](parsed: string, find: proc (offset: int): (string, int), run: proc (): T): T =
  ## Report positions in the original source while `run` parses `parsed`, which the caller does
  ## not change meanwhile. In nim js it is shared, not copied (`handOver`): it is the whole source.
  let outer = origin
  var o = new Origin
  handOver(o.parsed, parsed)
  o.find = find
  origin = o
  try:
    handOver(result, run())
  finally:
    origin = outer

proc written*(src: string, offset: int): (string, int) =
  ## Maps only when `src` is exactly the text being parsed.
  if origin != nil and src == origin.parsed: origin.find(offset) else: (src, offset)

proc locate*(src: string, offset: int): tuple[line, column: int, snippet: string] =
  var src = src
  var offset = offset
  # Keep EOF errors on the last content line.
  let stop = jsTrimEnd(src).len
  if stop > 0 and offset >= stop:
    # one code unit back is one code point back in UTF-8 for what precedes a trimmed end
    var k = stop - 1
    while k > 0 and (ord(src[k]) and 0xC0) == 0x80: dec k
    (src, offset) = written(src, k)
    offset += codePointAt(src, offset).size
  else:
    (src, offset) = written(src, offset)
  var line = 1
  var lineStart = 0
  var i = src.find('\n')
  while i != -1 and i < offset:
    inc line
    lineStart = i + 1
    i = src.find('\n', i + 1)
  var lineEnd = src.find('\n', offset)
  if lineEnd == -1: lineEnd = src.len
  let column = utf16Len(src, lineStart, offset) + 1
  let text = src[lineStart ..< max(lineStart, lineEnd)]
  (line, column, text & "\n" & repeat('-', column - 1) & "^")

proc syntaxError*(diagram, src: string, offset: int, detail: string,
                  lexical = false): ref PeleError =
  let loc = locate(src, offset)
  let head = if lexical: "Lexical error on line " & $loc.line & ". Unrecognized text."
             else: "Parse error on line " & $loc.line & ":"
  let message = if lexical: head & "\n" & loc.snippet else: head & "\n" & loc.snippet & "\n" & detail
  newPeleError(message, "syntax", ErrorInfo(diagramType: diagram, line: loc.line,
                                             column: loc.column, snippet: loc.snippet))
