## nimaki as a shared library with a C ABI, for other languages: Python through ctypes, or
## anything that can call C. Not a port of a file of Pele. Build it with
##
##   nim r tools/cabi.nim --build
##
## (without `--build` it runs the Python smoke test too; it has the flags a host needs). The header is `capi.h`, beside
## this file. Five functions, JSON in and JSON out, as diagrammari's own C ABI is:
##
##   nimaki_render(request) -> answer     both UTF-8 JSON text; free the answer with nimaki_free
##   nimaki_parse(request) -> answer      the diagram's model, as Pele's `parse` gives it
##   nimaki_free(answer)
##   nimaki_pele_version() -> "1.13.0"    the Pele this build draws as (version.nim)
##   nimaki_version() -> "0.4.0"          the release of nimaki (version.nim, decision 0020)
##
## request: {"source": "<Mermaid text>", "options": {...}}, with Pele's render options by their
##          names: fontSize, fontFamily, fontFamilyMono, monospace, padding, maxWidth, idPrefix,
##          responsive, autoDirection, directionBreakpoint, limit, outputLimit, maxEdges, links,
##          images, linkRel, linkSchemes, imageSchemes, now, config; and one of nimaki's own,
##          standalone (decision 0025).
## answer:  {"ok": true, "type", "mermaidType", "svg", "width", "height", "links": [...]}
##          or {"ok": false, "type", "code", "message", "line", "column", "snippet"}
## parse:   the same request (only limit, maxEdges and config of the options are read, as in
##          Pele); the answer {"ok": true, "type", "mermaidType", "model": {...}}, the model in
##          the shape of Pele's (src/nimaki/modeljson.nim: a Map is an object, a Set an array),
##          or the same error answer as render's.
##
## Same names as the answers of Pele run in Node by diagrammari (`src/mari/pele.nim`), so a host
## can swap one for the other. The text is measured with Pele's default, `metricsMeasurer`, as in
## Node. Icons and math, which Pele takes as callbacks, are not offered here yet.
##
## Every call takes one lock: nimaki keeps some state in globals while it draws (the palette, the
## icon and math resolvers), so two threads must not draw at once. ctypes lets go of the GIL
## during a call, so Python threads may call it; they wait their turn.

import std/[json, options, locks]
import ../nimaki
import modeljson
from preprocess import fromJson


proc strings(j: JsonNode): seq[string] =
  for it in j: result.add it.getStr

proc toOptions*(j: JsonNode): RenderOptions =
  ## Pele's render options, from their JSON. Unknown keys are ignored, as Pele ignores them.
  if j.isNil or j.kind != JObject: return
  if j.hasKey("fontFamily"): result.fontFamily = j["fontFamily"].getStr
  if j.hasKey("fontFamilyMono"): result.fontFamilyMono = j["fontFamilyMono"].getStr
  if j.hasKey("monospace"): result.monospace = strings(j["monospace"])
  if j.hasKey("fontSize"): result.fontSize = some(j["fontSize"].getFloat)
  if j.hasKey("idPrefix"): result.idPrefix = some(j["idPrefix"].getStr)
  if j.hasKey("responsive"): result.responsive = some(j["responsive"].getBool)
  if j.hasKey("standalone"): result.standalone = some(j["standalone"].getBool)
  if j.hasKey("maxWidth"): result.maxWidth = some(j["maxWidth"].getFloat)
  if j.hasKey("autoDirection"): result.autoDirection = some(j["autoDirection"].getBool)
  if j.hasKey("directionBreakpoint"): result.directionBreakpoint = some(j["directionBreakpoint"].getFloat)
  if j.hasKey("padding"): result.padding = some(j["padding"].getFloat)
  if j.hasKey("limit"): result.limit = some(j["limit"].getInt)
  if j.hasKey("outputLimit"): result.outputLimit = some(j["outputLimit"].getInt)
  if j.hasKey("maxEdges"): result.maxEdges = some(j["maxEdges"].getInt)
  if j.hasKey("linkSchemes"): result.linkSchemes = some(strings(j["linkSchemes"]))
  if j.hasKey("imageSchemes"): result.imageSchemes = some(strings(j["imageSchemes"]))
  if j.hasKey("links"): result.links = some(j["links"].getBool)
  if j.hasKey("images"): result.images = some(j["images"].getBool)
  if j.hasKey("linkRel"): result.linkRel = some(j["linkRel"].getStr)
  if j.hasKey("now"): result.now = some(j["now"].getFloat)
  if j.hasKey("config") and j["config"].kind == JObject: result.config = fromJson(j["config"])

proc answer*(request: JsonNode, parsing = false): JsonNode =
  ## The answer to one request, as JSON: never raises. `parsing`: the model instead of the SVG.
  let source = request{"source"}
  if source.isNil or source.kind != JString:
    return %*{"ok": false, "type": nil, "code": "request", "message": "the request has no \"source\" string",
              "line": 0, "column": 0, "snippet": ""}
  try:
    if parsing:
      let m = parse(source.getStr, toOptions(request{"options"}))
      let model = modelJson(m, budget = 2_000_000)   # as jsapi.nim
      return %*{"ok": true, "type": m.diagramType, "mermaidType": m.mermaidType, "model": model}
    let r = render(source.getStr, toOptions(request{"options"}))
    var links = newJArray()
    for l in r.links: links.add %*{"id": l.id, "href": l.href, "internal": l.internal}
    %*{"ok": true, "type": r.diagramType, "mermaidType": r.mermaidType, "svg": r.svg,
       "width": r.width, "height": r.height, "links": links}
  except PeleError as e:
    %*{"ok": false, "type": (if e.diagramType.len > 0: %e.diagramType else: newJNull()),
       "code": e.code, "message": e.msg, "line": e.line, "column": e.column, "snippet": e.snippet}
  except ModelTooLarge as e:   # each level of nested blocks is written with all it holds
    %*{"ok": false, "type": nil, "code": "limit", "message": e.msg, "line": 0, "column": 0, "snippet": ""}
  except Exception as e:  # a Defect too: one that left the library would end the host
    %*{"ok": false, "type": nil, "code": "internal", "message": e.msg, "line": 0, "column": 0, "snippet": ""}

var drawing: Lock
initLock drawing

proc shared(s: string): cstring =
  ## A copy of `s` the caller owns until it gives it back to nimaki_free.
  result = cast[cstring](allocShared0(s.len + 1))
  if s.len > 0: copyMem(result, unsafeAddr s[0], s.len)

proc answerText(request: cstring, parsing: bool): string =
  try:
    $answer(if request.isNil: newJNull() else: parseJson($request), parsing)
  except Exception as e:
    $(%*{"ok": false, "type": nil, "code": "request", "message": "the request is not JSON: " & e.msg,
         "line": 0, "column": 0, "snippet": ""})

proc respond(request: cstring, parsing: bool): cstring =
  var text: string
  withLock drawing:
    text = answerText(request, parsing)
    GC_fullCollect()   # see below
  shared(text)

# Nim keeps, for each thread, a list of the objects that may be part of a cycle, to free them
# later. nimaki's globals outlive a call, so the next thread could free an object still on the list
# of the last one, and crash. Each thread empties its list before it lets go of the lock, and the
# thread that loads the library does it here.
GC_fullCollect()

proc nimaki_render(request: cstring): cstring {.exportc, dynlib, cdecl.} = respond(request, false)

proc nimaki_parse(request: cstring): cstring {.exportc, dynlib, cdecl.} = respond(request, true)

proc nimaki_free(answer: cstring) {.exportc, dynlib, cdecl.} =
  if not answer.isNil: deallocShared(answer)

proc nimaki_pele_version(): cstring {.exportc, dynlib, cdecl.} = peleVersion

proc nimaki_version(): cstring {.exportc, dynlib, cdecl.} = nimakiVersion
