## nimaki from threads and async handlers (src/nimaki/turns.nim, decision 0026), and diagrams
## nested deep (src/nimaki/deep.nim) in a thread, whose stack is smaller than the main one's.
## That this file compiles is half of the test: `render`, `parse` and `modelJson` are `gcsafe`.
import std/[unittest, asyncdispatch, atomics, json, options, strutils]
import nimaki
import nimaki/modeljson

const texts = [
  "gantt\ndateFormat YYYY-MM-DD\naxisFormat %d/%m\nA :a1, 2024-01-01, 3d\nB :after a1, 5d\n",
  "gantt\ndateFormat DD-MM-YYYY HH:mm\naxisFormat %H\nA :a1, 01-01-2024 10:00, 3d\nB :after a1, 5d\n",
  "flowchart LR\nA[\"**x** `c`\"] --> B{n}\nstyle A fill:#f0$\n",
  "pie\n\"a\" : 1\n",
  "sequenceDiagram\nA->>B: hi\nloop x\nB-->>A: y\nend\n",
  "classDiagram\nclass A {\n+x() int\n}\nA <|-- B\n",
  "stateDiagram-v2\n[*] --> A\n",
  "erDiagram\nA ||--o{ B : has\n",
  "railroad-ebnf-beta\nx = [ \"a\" , { b } ] ;\n"]

let fixed = RenderOptions(now: some(1767225600000.0))
var expected: array[texts.len, string]
for i, text in texts: expected[i] = render(text.replace("$", "0"), fixed).svg
let expectedShared = cast[ptr UncheckedArray[string]](addr expected)

var right, wrong: Atomic[int]

proc check1(i: int) =
  ## One drawing from the text, and one from its model, dropped outside nimaki.
  let own = RenderOptions(now: some(1767225600000.0))
  let text = texts[i].replace("$", "0")
  let model = parse(text, own)
  if render(text, own).svg == expectedShared[i] and render(model, own).svg == expectedShared[i] and
      ($modelJson(model)).len > 2 and supports(text): right.atomicInc
  else: wrong.atomicInc

proc several(seed: int) {.thread.} =
  for k in 0 ..< 40: check1((seed + k * 7) mod texts.len)

proc few(seed: int) {.thread.} =
  # also a text of its own, so that the caches grow in this thread
  discard render("flowchart LR\nA --> B\nstyle A fill:#" & toHex(seed, 6) & "\n")
  for k in 0 ..< 2: check1((seed + k) mod texts.len)

proc nested(size: int) {.thread.} =
  var ok = 0
  proc attempt(text: string) =
    try:
      discard render(text)
      inc ok
    except PeleError: inc ok      # a limit, such as the size of the output
  attempt("railroad-ebnf-beta\nx = " & repeat('[', size) & "\"a\"" & repeat(']', size) & " ;\n")
  attempt("sequenceDiagram\n" & repeat("loop x\n", size div 4) & "A->>B: hi\n" & repeat("end\n", size div 4))
  attempt("classDiagram\nnamespace " & repeat("a.", size div 10) & "b {\nclass C\n}\n")
  attempt("%%{init: {\"a\": " & repeat("{\"a\":", size div 4) & "1" & repeat("}", size div 4) & "}}%%\npie\n\"a\" : 1\n")
  attempt("%%{init: {\"a\": " & repeat('[', size) & repeat(']', size) & "x}}%%\npie\n\"a\" : 1\n")   # not JSON
  if ok == 5: right.atomicInc else: wrong.atomicInc

template counted(body: untyped): (int, int) =
  right.store 0
  wrong.store 0
  body
  (right.load, wrong.load)

suite "threads":
  test "four threads draw the same bytes as one":
    check counted(block:
      var threads: array[4, Thread[int]]
      for i in 0 .. 3: createThread(threads[i], several, i)
      joinThreads(threads)) == (160, 0)

  test "threads that end, one pair after another, leave nothing broken behind":
    check counted(block:
      for round in 0 ..< 300:
        var threads: array[2, Thread[int]]
        for i in 0 .. 1: createThread(threads[i], few, round * 2 + i)
        joinThreads(threads)) == (1200, 0)
    for i, text in texts: check render(text.replace("$", "0"), fixed).svg == expected[i]

  test "an async handler":
    proc handler(text: string): Future[string] {.async, gcsafe.} =
      await sleepAsync(1)
      return render(text).svg
    check waitFor(handler(texts[3])) == expected[3]

  test "a resolver of icons that draws":
    var inner = ""
    let r = render("flowchart LR\n  a[fa:fa-x hello]\n", RenderOptions(icons: proc (name: string): string =
      inner = render(texts[3]).svg
      "<path d=\"M0 0L4 4\"/>"))
    check inner == expected[3]
    check "M0 0L4 4" in r.svg

  test "nested 20,000 deep, in a thread":
    check counted(block:
      var thread: Thread[int]
      createThread(thread, nested, 20_000)
      joinThread(thread)) == (1, 0)
