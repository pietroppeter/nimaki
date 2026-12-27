## Draws the cases both draw once, one way (public, shapes or text), for valgrind to count the
## instructions: a count that, unlike a time, does not move from run to run.
import std/[json, os, strutils]
import nimaid
from nimaid/purevg import pvg_engine_init
const font = currentSourcePath().parentDir / ".." / ".." / ".." / ".." / "build" / "nimaid" / "fonts" / "DejaVuSans.ttf"
let args = commandLineParams()
let a = parseJson(readFile(args[1])); let b = parseJson(readFile(args[2]))
var texts: seq[string]
for c in parseJson(readFile(args[0]))["cases"]:
  let id = c["id"].getStr
  if a.hasKey(id) and b.hasKey(id) and a[id]["ok"].getBool and b[id]["ok"].getBool: texts.add c["source"].getStr
var n = 0
case args[3]
of "public":
  for t in texts: n += renderMermaidToSvg(t, font).len
else:
  discard pvg_engine_init(0); doAssert initTextMetrics(font)
  let mode = if args[3] == "text": stText else: stPaths
  for t in texts:
    let c = buildMermaidSceneLoaded(t, 1.0, "")
    n += toSvg(c.root, c.width, c.height, backgroundOf(t, ""), textMode = mode).len
echo texts.len, " ", n
