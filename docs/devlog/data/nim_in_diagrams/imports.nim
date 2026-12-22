## Asks the Nim compiler who imports whom in nimaki, and writes the answer to imports.json.
##
##   nim r docs/devlog/data/nim_in_diagrams/imports.nim
##
## `nim genDepend` compiles src/nimaki.nim far enough to know every module it imports, and writes
## the graph as a Graphviz `.dot` file (one `"a" -> "b";` line per import) next to the main
## module, and the list of files as `nimaki.deps` in the current directory. Then it asks
## Graphviz's `dot` for a picture, which this script does not need: it reads the `.dot` file and
## moves both files out of the way. The page *Nim, in diagrams* groups the modules and draws them.
import std/[os, osproc, strutils, json, algorithm]

let root = currentSourcePath().parentDir / ".." / ".." / ".." / ".."
let here = currentSourcePath().parentDir
let dotFile = root / "src" / "nimaki.dot"
setCurrentDir root
let (output, code) = execCmdEx("nim genDepend --hints:off src/nimaki.nim")
if not fileExists(dotFile):
  quit "ERROR nim genDepend wrote no graph (exit " & $code & "):\n" & output
var edges: seq[(string, string)]
for line in lines(dotFile):
  let l = line.strip
  if not l.startsWith('"'): continue
  let parts = l.strip(chars = {';'}).split(" -> ")
  edges.add (parts[0].strip(chars = {'"'}), parts[1].strip(chars = {'"'}))
removeFile dotFile
removeFile root / "nimaki.deps"
edges.sort()
var arr = newJArray()
for (a, b) in edges: arr.add %*[a, b]
let nimVersion = execProcess("nim", args = ["--version"], options = {poUsePath}).splitLines[0]
writeFile here / "imports.json", pretty(%*{"compiler": nimVersion, "edges": arr}) & "\n"
echo edges.len, " imports, written to ", here / "imports.json"
