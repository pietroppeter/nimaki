## port-of: src/core.ts
## port-status: conformant
##
## `mount` and `enableZoom` belong to the browser: `nimaki/mount` and `nimaki/zoom`. Each public
## call runs `inTurn` (`nimaki/turns`), so that any thread may make it, and an async handler.
import std/[tables, options]
import detect, errors, preprocess, standalone, turns, types, js
import text/[entities, icons]
import text/math as pmath
import svg/palette
import util/yaml

var diagrams = initTable[string, Diagram]()

proc register*(list: varargs[Diagram]) =
  ## Makes diagram types available to render() and parse().
  for diagram in list: diagrams[diagram.diagramType] = diagram

proc registered*(kind: string): bool =
  inTurn: result = kind in diagrams

const DEFAULT_LIMIT = 50000
  ## Mermaid's default maxTextSize.
const DEFAULT_OUTPUT_LIMIT = 4_000_000
  ## Mermaid has no limit on its output. A source within the limit can still describe a drawing
  ## of many megabytes, which would stall the page it is put into.
const DEFAULT_MAX_EDGES = 5000
  ## Mermaid stops at 500. Pele draws 5,000 edges in tens of milliseconds, and `A & B --> C & D`
  ## multiplies: without a limit, a few kilobytes of source ask for millions of edges.

proc guarded[T](run: proc (): T): T =
  ## Deep nesting can exhaust the stack in a few recursive spots. Report it as a limit, not a
  ## crash.
  try:
    handOver(result, run())
  except JsRangeError:
    raise newPeleError("Diagram is nested too deeply.", "limit")

proc tagErrors[T](found: Detected, run: proc (): T): T =
  try:
    handOver(result, run())
  except JsRangeError:
    raise newPeleError("Diagram is nested too deeply.", "limit",
                       ErrorInfo(diagramType: found.diagramType, mermaidType: found.mermaidType))
  except PeleError as error:
    if error.diagramType == "": error.diagramType = found.diagramType
    if error.mermaidType == "": error.mermaidType = found.mermaidType
    error.msg = writtenCodes(error.msg)
    error.snippet = writtenCodes(error.snippet)
    raise

type Parsed = object
  found: Detected
  diagram: Diagram
  model: RootRef
  config: Config

proc inSource(text: string, keepComments: bool): proc (at: int): (string, int) =
  ## Record preprocessing edits only when a source position is needed.
  var steps: Steps = nil
  var source = ""
  result = proc (at: int): (string, int) =
    if steps == nil:
      steps = new seq[seq[Edit]]
      let pre = preprocess(text, steps)
      discard encodeEntities(if keepComments: pre.withComments else: cleanupComments(pre.withComments, steps), steps)
      # Match the line break appended for parsing.
      source = normalizeLineBreaks(text) & "\n"
    (source, inputOffset(steps[], at))

proc parseSource(text: string, limit: int, maxEdges: int, extra: Config): Parsed =
  if utf16LongerThan(text, limit):
    raise newPeleError("Diagram source is longer than the limit of " & $limit & " characters.", "limit")
  let pre = preprocess(text)
  let (ok, found) = detectDiagram(pre.text)
  if not ok:
    raise newPeleError("No diagram type detected for the given text.", "unsupported-diagram")
  if found.diagramType notin diagrams:
    raise newPeleError("Diagram type \"" & found.diagramType & "\" is not supported yet.", "unsupported-diagram",
                       ErrorInfo(diagramType: found.diagramType, mermaidType: found.mermaidType))
  let diagram = diagrams[found.diagramType]
  var config = pre.config
  if extra != nil and isRecord(extra):
    config = ymap()
    for k, v in extra.fields: config.fields[k] = v
    for k, v in pre.config.fields: config.fields[k] = v
  let keepComments = diagram.keepComments
  # The closures below capture only what they need, and the source text is handed over, not
  # copied (`handOver`): nim js copies a string into each closure that captures it.
  var parsed: string
  handOver(parsed, encodeEntities(if keepComments: pre.withComments else: pre.text) & "\n")
  let find = inSource(text, keepComments)
  let title = pre.title
  let lineOffset = pre.lineOffset
  let cfg = config
  let model = tagErrors(found, proc (): RootRef =
    locatingIn(parsed, find, proc (): RootRef =
      diagram.parse(parsed, cfg, title, lineOffset, ParseLimits(maxEdges: maxEdges))))
  result.found = found
  result.diagram = diagram
  result.model = model
  result.config = config

proc detectType*(text: string): string =
  ## The diagram type, or "" for none.
  inTurn: result = detect(preprocess(wellFormed(text)).text)

proc supports*(text: string): bool =
  try:
    let kind = detectType(text)
    kind != "" and registered(kind)
  except CatchableError:
    false

type ParsedModel* = ref object
  ## What `parse` returns: the diagram's model, which `render` draws. Pele's `parse()` returns
  ## the model itself, with `mermaidType` added to it; here the model is a field, `model`, of
  ## the type its diagram's `model.nim` declares (a `PieModel`, a `FlowchartModel`...).
  diagramType*: string        ## Pele's `type`
  mermaidType*: string
  model*: RootRef
  parsed: Parsed

proc parse*(text: string, options = RenderOptions()): ParsedModel =
  ## Reads Mermaid `text` into its diagram's model, without drawing it, or raises PeleError.
  ## Of the options, only those read while parsing count, as in Pele's `ParseOptions`:
  ## `limit`, `maxEdges` and `config`.
  inTurn:
    result = guarded(proc (): ParsedModel =
      let parsed = parseSource(wellFormed(text), options.limit.get(DEFAULT_LIMIT),
                               options.maxEdges.get(DEFAULT_MAX_EDGES), options.config)
      ParsedModel(diagramType: parsed.found.diagramType, mermaidType: parsed.found.mermaidType,
                  model: parsed.model, parsed: parsed))

proc renderParsed(parsed: Parsed, options: RenderOptions): RenderResult =
  handOver(result, guarded(proc (): RenderResult =
    let kind = parsed.found.diagramType
    let diagram = parsed.diagram
    let section = parsed.config[if diagram.section != "": diagram.section else: kind]
    let useMaxWidth = section["useMaxWidth"]
    let fixed = isRecord(section) and useMaxWidth != nil and useMaxWidth.kind == yBool and not useMaxWidth.b
    var opts = options
    if opts.responsive.isNone: opts.responsive = some(not fixed and not options.standalone.get(false))
    # The host's icon resolver and the ids in `links` see names as the author meant them, with
    # entity codes turned into their characters, as `data-icon` and `data-id` in the SVG do.
    let resolve = options.icons
    if resolve != nil:
      opts.icons = proc (name: string): string = resolve(decodeEntities(name))
    let model = parsed.model
    let config = parsed.config
    # handOver (`nimaki/js`): in nim js the drawing is handed up through the wrappers, not copied
    # at each one.
    var rendered = tagErrors(parsed.found, proc (): Rendered =
      handOver(result, withPalette(palette(kind, config), proc (): Rendered =
        handOver(result, withMath(if diagram.math: options.math else: nil, proc (): Rendered =
          handOver(result, withIcons(opts.icons, proc (): Rendered =
            handOver(result, diagram.render(model, config, opts)))))))))
    if options.standalone.get(false): handOver(rendered.svg, standalone(rendered.svg))
    let outputLimit = options.outputLimit.get(DEFAULT_OUTPUT_LIMIT)
    if utf16LongerThan(rendered.svg, outputLimit):
      raise newPeleError("Diagram output is longer than the limit of " & $outputLimit & " characters.",
                         "limit", ErrorInfo(diagramType: kind, mermaidType: parsed.found.mermaidType))
    for link in rendered.links.mitems: link.id = decodeEntities(link.id)
    result.diagramType = kind
    result.mermaidType = parsed.found.mermaidType
    result.width = rendered.width
    result.height = rendered.height
    moveField(result, rendered, svg)
    moveField(result, rendered, links)))

proc render*(source: string, options = RenderOptions()): RenderResult =
  ## Draws Mermaid `source` as SVG, or raises PeleError.
  inTurn:
    handOver(result, guarded(proc (): RenderResult =
      handOver(result, renderParsed(parseSource(wellFormed(source), options.limit.get(DEFAULT_LIMIT),
                                                options.maxEdges.get(DEFAULT_MAX_EDGES), options.config), options))))

proc render*(model: ParsedModel, options = RenderOptions()): RenderResult =
  ## Draws a model that `parse` returned. The options read while parsing (`limit`, `maxEdges`,
  ## `config`) were used then, and are not read again, as in Pele.
  if model == nil: raise newException(ValueError, "render() takes diagram text or a model that parse() returned.")
  inTurn: handOver(result, renderParsed(model.parsed, options))
