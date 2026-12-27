## phases: how nimaki's time splits between reading a diagram (parse) and drawing it, per type,
## on the corpus, in the C build or the JavaScript build. A type's parse time is the fastest of N
## rounds of `parse` on every case of the type; its full time the fastest of N rounds of `render`
## (which parses again, then draws). The rest is drawing. Run from the root of nimaki:
##
##   nim c -d:release -r docs/devlog/data/what_next_for_speed/phases.nim [ROUNDS]
##   nim js -d:danger -d:nodejs -o:build/bench/phases.js docs/devlog/data/what_next_for_speed/phases.nim
##   TZ=UTC node build/bench/phases.js [ROUNDS]
##
## It prints one line per type (cases, parse ms, render ms, parse share) and the totals last.
import std/[json, tables, monotimes, strutils, os, algorithm, options, math]
import nimaki

const casesJson = staticRead("../../../../corpus/cases.json")

proc now(): float = (getMonoTime().ticks.float) / 1e6

proc main() =
  let rounds = if paramCount() >= 1: parseInt(paramStr(1)) else: 10
  var byType: OrderedTable[string, seq[string]]
  for c in parseJson(casesJson)["cases"]:
    byType.mgetOrPut(c["type"].getStr, @[]).add c["source"].getStr
  byType.sort(proc (a, b: (string, seq[string])): int = cmp(a[0].toLowerAscii, b[0].toLowerAscii))
  let opts = RenderOptions(now: some(1_700_000_000_000.0))
  var totalParse, totalRender = 0.0
  for kind, sources in byType:
    var bestParse, bestRender = Inf
    for r in 0 ..< rounds:
      var t = now()
      for s in sources:
        try: discard parse(s, opts) except CatchableError: discard
      bestParse = min(bestParse, now() - t)
      t = now()
      for s in sources:
        try: discard render(s, opts) except CatchableError: discard
      bestRender = min(bestRender, now() - t)
    totalParse += bestParse
    totalRender += bestRender
    echo kind.alignLeft(15), ($sources.len).align(5), " cases  parse ", bestParse.formatFloat(ffDecimal, 1).align(7),
      "  render ", bestRender.formatFloat(ffDecimal, 1).align(7),
      "  parse share ", ($round(100 * bestParse / bestRender).int).align(3), "%"
  echo "phases: ", byType.len, " types, fastest of ", rounds, " rounds (ms): parse ",
    totalParse.formatFloat(ffDecimal, 1), ", render ", totalRender.formatFloat(ffDecimal, 1),
    ", parse share ", $round(100 * totalParse / totalRender).int, "%"

main()
