## Writes every SVG Nimaid draws, three ways, to one file, to compare two builds byte for byte.
import std/[json, os]
import nimaid
from nimaid/purevg import pvg_engine_init
const font = currentSourcePath().parentDir / ".." / ".." / ".." / ".." / "build" / "nimaid" / "fonts" / "DejaVuSans.ttf"
let args = commandLineParams()
let a = parseJson(readFile(args[1])); let b = parseJson(readFile(args[2]))
var texts: seq[string]
for c in parseJson(readFile(args[0]))["cases"]:
  let id = c["id"].getStr
  if a.hasKey(id) and b.hasKey(id) and a[id]["ok"].getBool and b[id]["ok"].getBool: texts.add c["source"].getStr
var o = open(args[3], fmWrite)
for t in texts: o.write renderMermaidToSvg(t, font)
discard pvg_engine_init(0); doAssert initTextMetrics(font)
for m in [stPaths, stText]:
  for t in texts:
    let c = buildMermaidSceneLoaded(t, 1.0, "")
    o.write toSvg(c.root, c.width, c.height, backgroundOf(t, ""), textMode = m)
o.close
