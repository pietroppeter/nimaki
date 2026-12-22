## What the post *nimaki and Nimaid* reads: which diagrams of nimaki's corpus each renderer draws,
## and how long each takes. Built twice by `measure.sh`: once with nimaki (`-d:side=nimaki`), once
## with Nimaid on the path (`-d:side=nimaid`). Each build writes one JSON file:
##
##   measure --status corpus/cases.json out.json          which cases it draws, and the first
##                                                         line of the error for the others
##   measure --time corpus/cases.json a.json b.json out.json   time the cases both a and b draw
##
## Only the 18 diagram types Nimaid knows are read. A drawing is SVG text, kept in memory.
import std/[json, monotimes, os, strutils, times]

const side {.strdefine.} = "nimaki"
when side == "nimaki":
  import nimaki
else:
  import nimaid
  from nimaid/purevg import pvg_engine_init
  const font = currentSourcePath().parentDir / ".." / ".." / ".." / ".." / "build" / "nimaid" /
               "fonts" / "DejaVuSans.ttf"

const nimaidTypes = ["flowchart", "sequence", "state", "er", "class", "gantt", "gitGraph",
  "mindmap", "pie", "xychart", "timeline", "quadrantChart", "journey", "packet", "kanban",
  "radar", "treemap", "sankey"]

proc cases(path: string): seq[(string, string, string)] =
  ## (id, type, text) of the corpus cases of Nimaid's types.
  for c in parseJson(readFile(path))["cases"]:
    if c["type"].getStr in nimaidTypes:
      result.add (c["id"].getStr, c["type"].getStr, c["source"].getStr)

proc draw(text: string): int =
  when side == "nimaki": render(text).svg.len
  else: renderMermaidToSvg(text, font).len

proc status(corpus, outPath: string) =
  ## One line per case, so a later run shows as a short diff.
  var lines: seq[string]
  for (id, kind, text) in cases(corpus):
    var r = %*{"type": kind}
    try:
      discard draw(text)
      r["ok"] = %true
    except CatchableError, Defect:
      r["ok"] = %false
      r["error"] = %getCurrentExceptionMsg().splitLines[0]
    lines.add "  " & escapeJson(id) & ": " & $r
  writeFile(outPath, "{\n" & lines.join(",\n") & "\n}\n")

proc best(texts: seq[string], rounds: int, f: proc (t: string): int): float =
  ## The fastest of `rounds` passes over every text, in milliseconds.
  result = Inf
  for _ in 1 .. rounds:
    let t0 = getMonoTime()
    var bytes = 0
    for t in texts: bytes += f(t)
    doAssert bytes > 0
    result = min(result, (getMonoTime() - t0).inMicroseconds.float / 1000)

proc timing(corpus, a, b, outPath: string) =
  let sa = parseJson(readFile(a))
  let sb = parseJson(readFile(b))
  var texts: seq[string]
  for (id, _, text) in cases(corpus):
    if sa[id]["ok"].getBool and sb[id]["ok"].getBool: texts.add text
  const rounds = 5
  var res = %*{"cases": texts.len, "rounds": rounds, "cpu": "", "ms": {}}
  for line in lines("/proc/cpuinfo"):
    if line.startsWith("model name"):
      res["cpu"] = %line.split(':', 1)[1].strip
      break
  when side == "nimaki":
    res["ms"]["render"] = %best(texts, rounds, draw)
  else:
    # Nimaid's public call loads the font for every diagram and writes each letter as a path.
    res["ms"]["public"] = %best(texts, rounds, draw)
    # The same work with the font loaded once, letters as paths, then as text.
    discard pvg_engine_init(0)
    doAssert initTextMetrics(font)
    res["ms"]["fontOnce"] = %best(texts, rounds, proc (t: string): int =
      let c = buildMermaidSceneLoaded(t, 1.0, "")
      toSvg(c.root, c.width, c.height, backgroundOf(t, ""), textMode = stPaths).len)
    res["ms"]["fontOnceText"] = %best(texts, rounds, proc (t: string): int =
      let c = buildMermaidSceneLoaded(t, 1.0, "")
      toSvg(c.root, c.width, c.height, backgroundOf(t, ""), textMode = stText).len)
  writeFile(outPath, res.pretty & "\n")

let args = commandLineParams()
case args[0]
of "--status": status(args[1], args[2])
of "--time": timing(args[1], args[2], args[3], args[4])
else: quit "usage: measure --status|--time ..."
