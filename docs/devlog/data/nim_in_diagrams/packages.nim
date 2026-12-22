## Counts the packages of Nim's package list and their most common tags, for the page
## *Nim, in diagrams*, and writes packages.json next to this file.
##
##   nim r -d:ssl docs/devlog/data/nim_in_diagrams/packages.nim
##
## The list is nim-lang/packages' packages.json: one entry per package that `nimble install`
## can find by name. An entry with an `alias` only points at another name, so it is not counted.
import std/[os, httpclient, json, tables, algorithm, times]

const url = "https://raw.githubusercontent.com/nim-lang/packages/master/packages.json"
let here = currentSourcePath().parentDir
let list = parseJson(newHttpClient().getContent(url))
var packages = 0
var tags = initCountTable[string]()
for p in list:
  if p.hasKey("alias"): continue
  inc packages
  if p.hasKey("tags"):
    for t in p["tags"]: tags.inc t.getStr
tags.sort()
var top = newJArray()
for t, n in tags:
  if top.len == 12: break
  top.add %*{"tag": t, "packages": n}
writeFile here / "packages.json", pretty(%*{"source": url, "date": now().utc.format("yyyy-MM-dd"),
  "packages": packages, "aliases": list.len - packages, "tags": top}) & "\n"
echo packages, " packages, written to ", here / "packages.json"
