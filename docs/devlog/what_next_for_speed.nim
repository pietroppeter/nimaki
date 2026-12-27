## devlog: 27 Dec 2026 A | What next for speed | A fresh profile of nimaki's C and JavaScript builds, and five early tests of what could make them faster: two compiler settings, a shortcut before the regular expression engine, a two-line change to Nim's JavaScript backend, and WebAssembly again.
## kind: research
import std/[json, math, os, sequtils, strformat, strutils, algorithm, tables]
import nimib
import tabelline, tabelline/nimib
import ../blocks, ../pele

nbInit
nb.usePost()

# Every number below comes from the files of data/what_next_for_speed/, which measure.sh lists.
const here = currentSourcePath().parentDir / "data" / "what_next_for_speed"

proc ms(x: float): string =
  (if x < 10: formatFloat(x, ffDecimal, 1) else: $int(round(x))) & " ms"
proc times(x: float): string = formatFloat(x, ffDecimal, 1) & "×"
proc pct(x: float): string = $int(round(100 * x)) & "%"
proc thousands(n: int): string = insertSep($n, ',')

# The benchmark of main: a type's time is its fastest round; the corpus, the sum of the types.
let bench = parseJson(readFile(here / "bench-main.json"))
proc warm(e: string): float =
  for _, t in bench["engines"][e]["types"]: result += t["rounds"].getElems.mapIt(it.getFloat).min
proc cold(e: string): float = bench["engines"][e]["cold"].getFloat
proc load(e: string): float = bench["engines"][e]["load"].getFloat
let cases = bench["cases"].getInt

# Reading against drawing: the last line of each phases file.
proc phases(file: string): (float, float) =
  let last = readFile(here / file).strip.splitLines[^1]
  let a = last.split("parse ")[1].split(",")[0].parseFloat
  let b = last.split("render ")[1].split(",")[0].parseFloat
  (a, b)
let (cParse, cRender) = phases("phases-c.txt")
let (jParse, jRender) = phases("phases-js.txt")
let (pParse, pRender) = phases("phases-pele.txt")

# Interleaved timings: lines of `name warm cold`.
proc timings(file: string): OrderedTable[string, seq[float]] =
  for line in readFile(here / file).strip.splitLines:
    let f = line.splitWhitespace
    result.mgetOrPut(f[0], @[]).add f[1].parseFloat
proc median(xs: seq[float]): float =
  let s = xs.sorted
  if s.len mod 2 == 1: s[s.len div 2] else: (s[s.len div 2 - 1] + s[s.len div 2]) / 2

let flags = timings("flags.txt")
let copies = timings("js-copies.txt")
let textdec = timings("js-textdecoder.txt")

# Machine instructions counted by callgrind (one cold pass and one round of the corpus).
proc instructions(file: string): Table[string, float] =
  for line in readFile(here / file).strip.splitLines[1 .. ^1]:
    let f = line.splitWhitespace
    result[f[0]] = f[1].replace(",", "").parseFloat
let instr = instructions("flags-instructions.txt")
let spaced = instructions("c-spaced-instructions.txt")

# The regex engine, by pattern.
let rxLines = readFile(here / "regex-cost.txt").strip.splitLines
let rxShare = rxLines[0].split("engine: ")[1].split("%")[0].parseFloat / 100
let rxPatterns = rxLines[0].split("; ")[1].split(" ")[0].parseInt
let rxTop25 = rxLines[25].splitWhitespace[4].strip(chars = {'.', '%'}).parseFloat / 100

# The JavaScript profiles.
let profMain = parseJson(readFile(here / "js-profile-main.json"))
let profPatched = parseJson(readFile(here / "js-profile-patched.json"))
proc copyShare(p: JsonNode): float = p["helpers"]["copies"]["ms"].getFloat / p["totalMs"].getFloat
proc helperShare(p: JsonNode, h: string): float = p["helpers"][h]["ms"].getFloat / p["totalMs"].getFloat
proc fnShare(p: JsonNode, name: string): float =
  for f in p["functions"]:
    if f["name"].getStr == name: return f["ms"].getFloat / p["totalMs"].getFloat

let jsGain = 1 - median(copies["patched"]) / median(copies["raw"])
let jsGainMin = 1 - copies["patched"].min / copies["raw"].min
let ltoGain = 1 - median(flags["clanglto"]) / median(flags["release"])
let ltoInstr = 1 - instr["clanglto"] / instr["release"]
let spacedInstr = 1 - spaced["spaced"] / spaced["main"]
let mallocInstr = instr["malloc"] / instr["release"] - 1

# Counts from the builds (counts.json), and the allocator's share of the C profile.
let counts = parseJson(readFile(here / "counts.json"))
let refCases = thousands(counts["refereeCases"].getInt)
let sitesMain = counts["nimCopySites"]["main"].getInt
let sitesPatched = counts["nimCopySites"]["patched"].getInt
proc mb(bytes: int): string = formatFloat(bytes.float / 1e6, ffDecimal, 2) & " MB"
var allocShare = 0.0
for line in readFile(here / "c-self.txt").splitLines:
  if "system::rawAlloc(" in line or "system::rawDealloc(" in line:
    allocShare += line.split("(")[1].split("%")[0].strip.parseFloat / 100

nbText: &"""
## The findings, first

Pietro asked what nimaki could do next to be faster. This post measures main again (27
December 2026), then tries five ideas as *early tests*: each one is built, checked against Pele
on every case of the corpus, and timed, but none of them is merged. The list at the end ranks
them.

- **Where nimaki stands.** On the {thousands(cases)} cases of the corpus, the C build takes
  {ms(warm("c"))} ({times(warm("c") / warm("pele"))} Pele's time), nimaki.js {ms(warm("js"))}
  ({times(warm("js") / warm("pele"))}), the WebAssembly build {ms(warm("wasm"))}
  ({times(warm("wasm") / warm("pele"))}), and Pele {ms(warm("pele"))}.
- **The C build draws fast and reads slowly.** It reads the diagrams (parses them) in
  {ms(cParse)}, a little slower than Pele's {ms(pParse)}, and draws them in
  {ms(cRender - cParse)}, against Pele's {ms(pRender - pParse)}. The regular expression engine
  alone takes {pct(rxShare)} of the C build's time, spread over {rxPatterns} patterns.
- **Two settings of the C compiler** (clang instead of gcc, and link-time optimisation) cut the
  C build's machine instructions by {pct(ltoInstr)} and its time by about {pct(ltoGain)}, with
  the same SVG on every case.
- **The Python package's library is built with C's memory allocator**, which needs
  {pct(mallocInstr)} more instructions than Nim's own on the same work.
- **A shortcut before the regex engine**, a check by hand that the text starts with the
  pattern's first word, cuts {pct(spacedInstr)} of the C build's instructions, same SVGs.
- **In JavaScript, a two-line change to Nim's compiler** (it stops copying a value that a
  function has just returned) makes nimaki.js {pct(jsGainMin)} to {pct(jsGain)} faster, same
  SVGs. Copies fall from {pct(copyShare(profMain))} to {pct(copyShare(profPatched))} of its time.
- **WebAssembly** is still the big step for pages: {times(warm("js") / warm("wasm"))} faster
  than nimaki.js, at {times(counts["gzipBytes"]["wasm"].getInt / counts["gzipBytes"]["js"].getInt)} its download size.
"""

nbText: """
## Words used here

| Word | What it means here |
|---|---|
| profile | a measure of where a program spends its time, function by function |
| callgrind | a tool (part of valgrind) that counts the machine instructions each function runs: slow, but it gives the same count every time |
| warm, cold | warm: the fastest of several passes over the corpus, in a program that is already running; cold: the first pass, in a program just started |
| parse | read the Mermaid text into a model, the diagram as data |
| draw | turn the model into SVG; here, the time of `render` minus the time of `parse` |
| LTO | link-time optimisation: the C compiler optimises the whole program at the end, across files, instead of one file at a time |
| PGO | profile-guided optimisation: build once to record which code runs most, then build again using that record |
| allocator | the code that hands out memory for each new string or list |
| copy | a second, independent version of a value, so that changing one does not change the other |
| closure | a function made inside another one that keeps the variables it uses, in a small object called its *environment* |
| sticky | a regular expression that must match exactly where it is asked to (flag `y`), as a lexer needs |
"""

nbText: &"""
## How it was measured

On one cloud machine with four cores, shared with other work, so the same program can take 20%
more or less from one run to the next. Three precautions:

- Builds that are compared run **interleaved** (A, B, A, B...), four or five times each, and the
  text gives the median of those runs (the middle one) and, where it matters, the fastest.
- A small change is not timed but **counted in machine instructions** with callgrind, which
  gives the same number every time. Instructions are not time (a program that waits on memory
  takes longer for the same count), but for a change in the same code they move together.
- Every change was checked with the referee, `difftest`, against Pele on the
  {refCases} cases (the corpus and diagrammari's): an early test that changes one byte of one SVG does
  not count.

`docs/devlog/data/what_next_for_speed/measure.sh` lists every command, and the folder holds
every output this page reads.
"""

nbText: &"""
## Where nimaki stands

The benchmark of the page [Benchmark](../../benchmark/), on main, with all four engines:
"""

block:
  type Row = object
    engine, warmMs, vsPele, coldMs: string
  var rows: seq[Row]
  for (e, name) in [("c", "nimaki, C"), ("js", "nimaki.js"), ("wasm", "nimaki, wasm"), ("pele", "Pele")]:
    rows.add Row(engine: name, warmMs: ms(warm(e)), vsPele: times(warm(e) / warm("pele")),
                 coldMs: ms(cold(e) + load(e)))
  let t = tabella(rows, rownameCol = "engine"):
    tabHeader "The corpus, main, 27 December 2026", &"""{cases} cases, fastest of {bench["rounds"].getInt} rounds per type"""
    colsLabel {"warmMs": "warm", "vsPele": "× Pele", "coldMs": "cold, with loading"}
    optCssTheme()
  nbTable t

nbText: &"""
The numbers are close to those of November ([Faster, three ways](../faster-three-ways/)): the
work since then went into other things (theming, the Python package, a review). The C build
beats Pele; nimaki.js is still about {int(round(warm("js") / warm("pele")))} times slower; the
WebAssembly build sits between the two.

## Reading against drawing

`phases.nim` times `parse` and `render` apart, per diagram type; `pele_phases.mjs` does the
same for Pele. Drawing is `render` minus `parse`.
"""

block:
  type Row = object
    engine, parse, draw, share: string
  let rows = @[
    Row(engine: "nimaki, C", parse: ms(cParse), draw: ms(cRender - cParse), share: pct(cParse / cRender)),
    Row(engine: "nimaki.js", parse: ms(jParse), draw: ms(jRender - jParse), share: pct(jParse / jRender)),
    Row(engine: "Pele", parse: ms(pParse), draw: ms(pRender - pParse), share: pct(pParse / pRender))]
  let t = tabella(rows, rownameCol = "engine"):
    tabHeader "Reading and drawing", "the corpus, fastest of 10 rounds per type"
    colsLabel {"share": "reading's share"}
    optCssTheme()
  nbTable t

let chart = &"""xychart-beta
  title "Reading and drawing the corpus (ms)"
  x-axis ["C reads", "Pele reads", "C draws", "Pele draws"]
  y-axis "milliseconds"
  bar [{int(round(cParse))}, 0, {int(round(cRender - cParse))}, 0]
  bar [0, {int(round(pParse))}, 0, {int(round(pRender - pParse))}]
"""
nbMermaid chart, "nimaki's C build and Pele, reading and drawing the same corpus; Pele in its own colour."

nbText: &"""
This is the clearest result of the day. The C build draws in about half Pele's time, but it
reads no faster than Pele does in V8, Node's JavaScript engine. Reading is where the regular
expressions are: Pele's lexers are written as regular expressions, and nimaki runs the same
patterns (decision 0016) on [nitely's regex library](https://github.com/nitely/nim-regex) in C
(the JavaScript build uses JavaScript's own, decision 0019). V8's engine compiles each pattern
to machine code; nim-regex runs an automaton, a table of states it walks one character at a
time. (nimaki.js's numbers here come from the `nim js` build of `phases.nim`, called from Nim,
so they leave out the hand-over to JavaScript that the benchmark includes.)

## The C build: where the time goes

callgrind's profile of the benchmark (`c-self.txt`, `c-inclusive.txt`) and a timer around
every call of the regex engine (`regex-cost.txt`) give three groups:

- **The regex engine: {pct(rxShare)} of the time**, over {rxPatterns} patterns. The 25 most
  costly make {pct(rxTop25)} of it, and none takes more than a few percent: no single pattern is
  the problem.
- **Memory: {pct(allocShare)}** in Nim's allocator, handing out and taking back memory for small strings
  and lists (`rawAlloc` and `rawDealloc` in the profile).
- **Everything else**, the layouts and the writing of the SVG, spread thin.
"""

nbFold "The 12 costliest patterns of the C build, as Pele writes them":
  type Row = object
    pattern, msPerPass, calls: string
  var rows: seq[Row]
  for line in rxLines[1 .. 12]:
    let f = line.splitWhitespace
    rows.add Row(pattern: line[line.find('/') .. ^1], msPerPass: f[0] & " ms", calls: f[2])
  let t = tabella(rows, rownameCol = "pattern"):
    tabHeader "The regex engine, by pattern", "one pass over the corpus"
    colsLabel {"msPerPass": "time", "calls": "calls"}
    optCssTheme()
  nbTable t

nbText: &"""
The list is mostly the token types shared by every diagram that Mermaid reads with Langium (a
toolkit for writing parsers; Pele's lexers for these diagrams follow it): `accTitle`,
`accDescr`, `title`, tried at the start of many lines, and the first words of diagram types.
Each call is short, under a microsecond; there are just many of them.

## Test 1: two settings of the C compiler

The C build is compiled by whoever uses nimaki, with their settings, so these are advice for a
user, and a choice for the files nimaki builds itself (the Python package's library). Six
builds of the benchmark, five interleaved runs each (`flags.txt`), and one callgrind run each
(`flags-instructions.txt`):
"""

block:
  type Row = object
    build, flagsUsed, medianMs, fastestMs, instructions: string
  proc row(name, used: string): Row =
    let ins = if instr.hasKey(name): pct(instr[name] / instr["release"] - 1) else: "—"
    Row(build: name, flagsUsed: used, medianMs: ms(median(flags[name])), fastestMs: ms(flags[name].min),
        instructions: (if name == "release": "base" else: ins))
  let rows = @[
    row("release", "-d:release"),
    row("lto", "--passC:-flto --passL:-flto"),
    row("clang", "--cc:clang"),
    row("clanglto", "--cc:clang, with LTO"),
    row("arc", "--mm:arc"),
    row("pgo", "gcc, -fprofile-use")]
  let t = tabella(rows, rownameCol = "build"):
    tabHeader "The C build, by compiler settings", "the corpus, warm; all with -d:release"
    colsLabel {"flagsUsed": "settings", "medianMs": "median", "fastestMs": "fastest", "instructions": "instructions"}
    optCssTheme()
  nbTable t

nbText: &"""
- **clang with LTO** has the lowest median: {ms(median(flags["clanglto"]))} against
  {ms(median(flags["release"]))}, and {pct(ltoInstr)} fewer instructions. The referee finds the
  same SVG on all {refCases} cases. In November LTO alone, with gcc, showed nothing that stood out
  from the noise ([How fast nimaki draws](../how-fast-nimaki-draws/)); with clang, today, it does.
- **`--mm:arc`** (memory freed without the cycle collector) saves 1% of the instructions. Its
  times were lower by more than that, which the noise of this machine may explain; and arc
  leaks any cycle of references, which nobody has checked the port for. Not a first choice.
- **PGO** with gcc gave nothing clear in these runs.
- **C's allocator**, `-d:useMalloc`, needs {pct(mallocInstr)} more instructions, and was the
  slowest build in both of its runs (about {ms(readFile(here / "flags-malloc.txt").splitLines[0].split("c ")[1].split(" ")[0].parseFloat)}
  in the first, noisier set of runs, `flags-malloc.txt`). This matters because the C ABI, and so
  the Python package, is built with it: Python calls the library from threads that Nim did not
  start, and those have no heap of Nim's allocator (post [A C ABI](../a-c-abi/)). A faster
  allocator that any thread can use, such as [mimalloc](https://github.com/microsoft/mimalloc),
  would be the next thing to try there; it was not tried today.
"""

nbNote """
clang may *contract* a multiplication and an addition into one instruction (FMA), which rounds
once instead of twice and can change a coordinate in the last digit. On this machine's default
target there is no such instruction, so nothing changed; on another processor it could. A build
that keeps clang should pass `-ffp-contract=off`, as the WebAssembly build already does.
""", nkWarning, "A trap for clang"

nbText: &"""
## Test 2: a word checked before the engine

The engine is costly to ask, even when the answer is no. `jsregex.nim` already answers some
*no*s by hand: a pattern like `^\s*flowchart` is skipped when the text, after its leading
spaces, does not go on with `flowchart` (the field `spaced`). The test extends the same check to
two more shapes of pattern: one anchored at the start of the text with a plain word first
(`^default\s?`), and one sticky pattern that starts with spaces or tabs and then a word
(`[\t ]*accTitle...`). Here is the check, on its own:
"""

nbCode:
  proc cannotMatch(word, text: string, at: int): bool =
    ## True when the text, after spaces and tabs from `at`, does not go on with `word`.
    var i = at
    while i < text.len and text[i] in {' ', '\t'}: inc i
    not text.continuesWith(word, i)

  echo cannotMatch("accTitle", "  accTitle: Orders", 0)   # false: the engine must look
  echo cannotMatch("accTitle", "  A --> B", 0)            # true: no need to ask it

nbText: &"""
The check is safe as long as the word does not itself start with a space, which the patch
tests. Seven lines in `made` (`jsregex-spaced.diff`): the referee finds the same SVG on every
case, `tests/test_jsregex.nim` passes ({counts["regexTests"]["regexes"].getInt} of Pele's regexes on {thousands(counts["regexTests"]["strings"].getInt)} strings, as in Node), and
callgrind counts {pct(spacedInstr)} fewer instructions for the C build. The JavaScript build
gains nothing from it: there V8 answers these *no*s quickly itself.
"""

nbFold "The patch (jsregex-spaced.diff)":
  nbText: "```diff\n" & readFile(here / "jsregex-spaced.diff").strip & "\n```"

nbText: &"""
## nimaki.js: where the time goes

Node's profiler on nimaki.js as `nim js` writes it (`tools/bench_profile.mjs`, eight passes of
the corpus, `js-profile-main.json`):

- **Copies: {pct(copyShare(profMain))}** of the time, in Nim's `nimCopy`, asked for by {counts["copyCallers"].getInt}
  different functions; the {counts["copyCallers80"].getInt} costliest of them make 80% of it.
- **Turning the SVG into a JavaScript string: {pct(helperShare(profMain, "toJSStr"))}.** A Nim
  string in nim js is a list of byte numbers; the page needs a JavaScript string, and Nim builds
  one character by character.
- **The garbage collector: {pct(fnShare(profMain, "(garbage collector)"))}**, much of it
  cleaning up after the copies.

Why does Nim copy? Because in Nim, assigning a list gives an independent list:
"""

nbCode:
  var a = @[1, 2]
  var b = a        # b is a copy
  b.add 3
  echo a, " ", b   # a did not change

nbText: &"""
The C build often avoids the copy by *moving* the value when the original is not used again.
`nim js` does not move: JavaScript shares a list between two variables, so to keep Nim's meaning
it calls `nimCopy`. The port has worked around the worst cases one by one (`handOver`,
`moveField` in `src/nimaki/js.nim`, posts [Faster in JavaScript](../faster-in-javascript/) and
[Copies on the way out](../copies-on-the-way-out/)). The ones left are spread over {counts["copyCallers"].getInt}
functions.

## Test 3: a rule of Nim's JavaScript backend

Looking at what is left, a pattern stands out: a value that a function *has just made* is
copied again on its way into a field.
"""

nbText: """
```js
// var levelOf = initTable(32), inside a function that makes a closure:
env.levelOf0 = nimCopy(env.levelOf0, initTable__layoutZcompound_u1691(32), NTI3036677393);
```
"""

nbText: &"""
The fresh table has no other owner, so the copy changes nothing but the time. Why is it there?
Nim's JavaScript backend (`compiler/jsgen.nim`, `genAsgnAux`) skips the copy only when *both*
sides of an assignment are of a kind that needs none, and a field of an object (here the
closure's environment) never is. A new variable (`var x = f()`) gets no copy; a field does. In
nimaki every variable that a closure uses lives in such a field, which is why the layouts and
the graph builders pay most.

The test adds one condition to that rule, for lists and for objects: when the right side is a
call whose result is not a `var` or `lent` (a reference to something else), do not copy. Built
with that compiler (`jsgen-fresh-calls.diff`, Nim 2.2.4), nimaki.js has
{thousands(sitesMain - sitesPatched)} fewer `nimCopy` calls in its code ({thousands(sitesMain)} to {thousands(sitesPatched)}), the referee finds
the same SVG on all {refCases} cases, and four interleaved runs give:
"""

block:
  type Row = object
    build, medianMs, fastestMs, copyTime: string
  let rows = @[
    Row(build: "Nim 2.2.4", medianMs: ms(median(copies["raw"])), fastestMs: ms(copies["raw"].min), copyTime: pct(copyShare(profMain))),
    Row(build: "with the change", medianMs: ms(median(copies["patched"])), fastestMs: ms(copies["patched"].min), copyTime: pct(copyShare(profPatched)))]
  let t = tabella(rows, rownameCol = "build"):
    tabHeader "nimaki.js, by compiler", "the corpus, warm, four interleaved runs"
    colsLabel {"medianMs": "median", "fastestMs": "fastest", "copyTime": "time in copies"}
    optCssTheme()
  nbTable t

nbText: &"""
That is {pct(jsGainMin)} to {pct(jsGain)} faster, from a change of two lines that touches no
line of nimaki. A second change was tried with it: a parameter going into a closure's
environment, which nothing can change afterwards, not copied either (the `patched2` lines of
`js-copies.txt`). It gained nothing more, and the first try at a wider rule (any freshly built
object or list, not only a call's result) changed six SVGs: an object built in place can hold
values that are still shared. So the rule must stay narrow, and it would need Nim's own test
suite before anyone relies on it.
"""

nbFold "The change to Nim 2.2.4 (jsgen-fresh-calls.diff)":
  nbText: "```diff\n" & readFile(here / "jsgen-fresh-calls.diff").strip & "\n```"

nbText: &"""
## Test 4: the SVG handed to JavaScript

`toJSStr`, Nim's conversion of a string for JavaScript, builds a list of one-character strings
and joins them. The browser's `TextDecoder` does the same job in one call: in a small test on a
test SVG in Node it was about twice as fast. In nimaki.js (`jsapi-textdecoder.diff`, same SVGs) the
gain is lost in the noise: a median of {ms(median(textdec["textdec"]))} against
{ms(median(textdec["raw"]))}, in runs of the same file that moved by up to
{pct(textdec["raw"].max / textdec["raw"].min - 1)} among themselves. The conversion is
{pct(helperShare(profMain, "toJSStr"))} of the time, so halving it is worth 2 or 3%: a small
change, for later.

## Test 5: WebAssembly, again

The WebAssembly build (`tools/wasm/`) was left as an experiment in November, by Pietro's
choice. Today it draws the corpus in {ms(warm("wasm"))} warm, {times(warm("js") / warm("wasm"))}
faster than nimaki.js, and in {ms(cold("wasm") + load("wasm"))} cold with its loading, against
nimaki.js's {ms(cold("js") + load("js"))} and Pele's {ms(cold("pele") + load("pele"))}. Compressed with
gzip it is {mb(counts["gzipBytes"]["wasm"].getInt)}, against {mb(counts["gzipBytes"]["js"].getInt)} for nimaki.js with every type, minified (sizes measured today
with `gzip -9`). It is the same C, already compiled with clang, so the shortcut of Test 2 would
speed it up too.

## What next, ranked

By gain for the work, from the tests above. None is merged; each would be its own step, with
its own post.
"""

block:
  type Row = object
    rank, what, gain, work: string
  let rows = @[
    Row(rank: "1", what: "Check a word before the regex engine (Test 2; C, wasm)",
        gain: pct(spacedInstr) & " fewer instructions", work: "small: the patch exists"),
    Row(rank: "2", what: "Advise clang and LTO; use them for the Python library (C)",
        gain: pct(ltoInstr) & " fewer instructions", work: "small: a page and a build flag"),
    Row(rank: "3", what: "A faster allocator for the C ABI (mimalloc; Python, C ABI)",
        gain: "up to " & pct(mallocInstr) & " of instructions", work: "medium: not tried yet"),
    Row(rank: "4", what: "Propose the copy rule to Nim (Test 3; JavaScript)",
        gain: pct(jsGainMin) & " to " & pct(jsGain), work: "Pietro's call: an upstream proposal"),
    Row(rank: "5", what: "Ship WebAssembly as an optional file (Test 5; pages)",
        gain: times(warm("js") / warm("wasm")) & " faster than nimaki.js", work: "medium; Pietro said not for now"),
    Row(rank: "6", what: "More shortcuts on the costliest lexer patterns (C)",
        gain: "part of " & pct(rxShare), work: "medium, spread over many patterns"),
    Row(rank: "7", what: "TextDecoder for the SVG (Test 4; JavaScript)",
        gain: "2 to 3%, by the profile", work: "small")]
  let t = tabella(rows, rownameCol = "rank"):
    tabHeader "What to do next", "early tests, not merged"
    optCssTheme()
  nbTable t

nbNote &"""
Three of these are choices for Pietro, not for a thread:

1. **Nim's copy rule.** This repository writes nothing outside itself. The change of Test 3
   belongs to Nim; it could be written up as a proposal post, as the post *A proposal for
   nim-regex* was, for Pietro to pass on or not. Should a thread write it?
2. **WebAssembly.** With nimaki.js still about {int(round(warm("js") / warm("pele")))} times slower than Pele, is it time to offer
   `nimaki.wasm` beside it, as an option a page can choose?
3. **The order.** Items 1, 2 and 7 are small and could go in one pull request. Start there?
""", nkQuestion, "For Pietro"

nbText: """
## What this changes for the port

Nothing yet: this post only measures. It adds `phases.nim` and `pele_phases.mjs` (reading and
drawing apart, per type) and the data of each test in `docs/devlog/data/what_next_for_speed/`,
with the patches as `.diff` files, so that a later step can apply one and measure it again with
the same commands. The roadmap step `perf-next` is done; the steps the list above leads to are
to be added when Pietro picks them.

## Sources

- The benchmark and its tools: `tools/bench.nim`, `tools/bench_profile.mjs`,
  `tools/bench_cprofile.sh`, the page [Benchmark](../../benchmark/).
- Every command and output of this post: `docs/devlog/data/what_next_for_speed/measure.sh` and
  the files beside it, run on main at commit 04b72cd on 27 December 2026.
- Nim 2.2.4's JavaScript backend, `compiler/jsgen.nim` (procs `needsNoCopy`, `genAsgnAux`,
  `genVarInit`), read in the installed copy of Nim 2.2.4; Nim's repository is
  [nim-lang/Nim](https://github.com/nim-lang/Nim).
- [nim-regex](https://github.com/nitely/nim-regex), by nitely, the C build's regex engine.
- [valgrind's callgrind](https://valgrind.org/docs/manual/cl-manual.html), [clang](https://clang.llvm.org/),
  [Node's CPU profiler](https://nodejs.org/api/cli.html#--cpu-prof),
  [TextDecoder](https://developer.mozilla.org/en-US/docs/Web/API/TextDecoder),
  [mimalloc](https://github.com/microsoft/mimalloc).
- Earlier posts: [How fast nimaki draws](../how-fast-nimaki-draws/),
  [Faster, three ways](../faster-three-ways/), [Faster in JavaScript](../faster-in-javascript/),
  [Copies on the way out](../copies-on-the-way-out/), [A C ABI](../a-c-abi/).
"""

nbSave
