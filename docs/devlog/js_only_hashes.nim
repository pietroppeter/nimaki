## devlog: 28 Dec 2026 A | Fast hashes for JavaScript only | nimaki's faster hash functions, chosen for its JavaScript build, now apply to that build only. The C build is as fast with Nim's own, every drawing stays the same, and a project that uses nimaki was never touched by them.
## kind: tooling
import std/[json, os, strformat, strutils, hashes, tables]
import nimib
import tabelline, tabelline/nimib
import ../blocks, ../site

nbInit
nb.usePost()

# The numbers: two runs of build/bench/bench per build, written down in bench.json.
let data = parseFile(currentSourcePath().parentDir / "data" / "js_only_hashes" / "bench.json")
let runs = data["runs"]
proc warm(name: string): float = runs[name]["warm"].getFloat
proc best(prefix: string): float = min(warm(prefix & "-1"), warm(prefix & "-2"))
let
  cMurmur = best("c-murmur")
  cDefault = best("c-default")
  jsFast = best("js-fast")
  jsDefault = best("js-default")
  cases = data["cases"].getInt
  difftest = parseFile(docsDir / "data" / "difftest.json")
  jsRun = parseFile(docsDir / "data" / "js.json")["difftest"]
  allCases = difftest["cases"].getInt + difftest["diagrammari"]["cases"].getInt
  sameC = difftest["identical"].getInt + difftest["diagrammari"]["identical"].getInt
  sameJs = jsRun["identical"].getInt + jsRun["diagrammari"]["identical"].getInt
var spread = 0.0  # the largest change of one type in C, as a fraction
for k, v in runs["c-murmur-1"]["types"].pairs:
  spread = max(spread, abs(runs["c-default-1"]["types"][k].getFloat / v.getFloat - 1))
proc ms(x: float): string = formatFloat(x, ffDecimal, 1) & " ms"
proc pct(a, b: float): string = formatFloat(abs(a / b - 1) * 100, ffDecimal, 0) & "%"

nbText: &"""
## The findings, first

- **nimaki's C build now uses Nim's own hash functions**, and its JavaScript build keeps the fast
  ones it picked in November ([decision 0027](../../decisions/#0027-fast-hashes-for-the-javascript-build-only),
  which replaces decision 0017). Pietro asked for it while reviewing the post
  [Nimaid 0.6.2, timed again](../nimaid-timed-again/).
- **The C build is as fast as before**: {ms(cDefault)} to draw the {cases.thousands} cases of the
  corpus with Nim's hashes, {ms(cMurmur)} with the old ones, a difference smaller than the noise
  between two runs.
- **The JavaScript build needs them**: {ms(jsFast)} with them, {ms(jsDefault)} without,
  {pct(jsDefault, jsFast)} slower on the corpus, and far slower on very long names (the post
  [Hashing in JavaScript](../hashing-in-javascript/) measured 25 times on a string of 3,000
  characters).
- **Every drawing is the same**: the referee finds {sameC.thousands} of {allCases.thousands} cases
  identical to Pele's in C, and {sameJs.thousands} in JavaScript.
- **A project that uses nimaki never got these settings**, before or now. Nim reads the settings
  files of the folder of the program it compiles and of the folders above it, not those of the
  libraries it imports. Only a program kept inside nimaki's own folder got them, as the timing
  program of the Nimaid posts did.
"""

nbText: """
## What a hash is

A `Table` in Nim (a dictionary, or a map, in other languages) finds the value of a key without
looking at every key. It turns the key into a number, its *hash*, and the number says in which
of its slots, called *buckets*, to look. The function that turns a key into a number is the hash
function. A good one is fast and spreads the keys evenly over the buckets.
"""

nbCode:
  echo hash("pie")        # a string becomes a number
  echo hash("pie")        # the same string, the same number, every time
  echo hash("flowchart")  # another string, a very different number
  echo hash(42)           # integers have a hash too

nbText: """
A table of 8 buckets puts a key in the bucket given by the last 3 bits of its hash, so a lookup
computes one hash and looks in one bucket:
"""

nbCode:
  for key in ["pie", "flowchart", "sequence", "gantt"]:
    echo key, " goes in bucket ", hash(key) and 7

nbText: """
Nim has two hash functions for strings and two for integers, and a program picks them when it
is compiled, with two switches. By default, strings hash with *farmhash* and integers with a mix
by Wang Yi. Both multiply 64-bit numbers, which a 64-bit processor does in one step. JavaScript
has no 64-bit integers, so Nim's JavaScript build multiplies in small pieces and puts them back
together, which is slow. `-d:nimStringHash2` picks *murmur* for strings, which multiplies 32-bit
numbers, and `-d:nimIntHash1` makes an integer its own hash. This page is compiled in C, so the
numbers above are farmhash's and Wang Yi's.

## Where the switches were, and where they are now

A switch can be given on the command line, or written in a settings file that Nim reads before
compiling: `nim.cfg` (one option a line) or `config.nims` (a small Nim program). Nim reads such
files from its own installation, from the user's settings folder, and from the folder of the
file it compiles and every folder above it.

In November the two switches went in nimaki's `nim.cfg`, for both builds. They were meant for
JavaScript only, but `nim.cfg` cannot ask which backend it is compiling for: Nim 2.2 reads it
before it knows. Both builds then hashed alike, and that seemed fine.

`config.nims` cannot ask either: `defined(js)` is false while it runs. But it is a program, and
it can read the command line. `getCommand()` is `js` for `nim js`, and `paramStr` gives the
options, among them `-b:js` for `nim r -b:js`. So the switches are now set there, when the command
builds JavaScript:
"""

nbCode:
  let configNims = readFile(currentSourcePath().parentDir.parentDir.parentDir / "config.nims")
  echo configNims[configNims.find("proc jsBuild") .. ^1]

nbText: """
Before changing it, a test file printed whether each switch was on, for `nim c`, `nim js`,
`nim r`, `nim r -b:js`, `nim r --backend:js` and `nim r -b:js -b:c`: the switches were on for the
three JavaScript builds only, and off when `-b:js` came after the file name, where it belongs to
the program and not to the compiler.
"""

block:
  type Row = object
    build, hashes, first, second: string
  proc row(build, hashes, prefix: string): Row =
    Row(build: build, hashes: hashes, first: ms(warm(prefix & "-1")), second: ms(warm(prefix & "-2")))
  let rows = @[
    row("C", "murmur, integer itself (before)", "c-murmur"),
    row("C", "Nim's default (now)", "c-default"),
    row("JavaScript", "murmur, integer itself (before and now)", "js-fast"),
    row("JavaScript", "Nim's default", "js-default")]
  let t = tabella(rows):
    tabHeader "Drawing the corpus", &"{cases.thousands} cases, fastest round of each type, summed"
    colsLabel {"build": "build", "hashes": "hashes", "first": "run 1", "second": "run 2"}
    optCssTheme()
  nbTable t

nbText: &"""
The C build ran 10 rounds of every type, the JavaScript build (`nimaki.js` as `nim js` writes it,
before minifying) 5 rounds, alternating the two variants, on one cloud machine
({data["cpu"].getStr}, {data["cores"].getInt} cores), with Nim {data["nim"].getStr}. In C no type
moved by more than {formatFloat(spread * 100, ffDecimal, 0)}% either way, which is what two runs of the same build also do.
"""

nbFold("Every type, in C", block:
  type Row = object
    kind, murmur, default: string
  var rows: seq[Row]
  let m = runs["c-murmur-1"]["types"]
  let d = runs["c-default-1"]["types"]
  for k, v in m.pairs:
    rows.add Row(kind: k, murmur: ms(v.getFloat), default: ms(d[k].getFloat))
  let t = tabella(rows, rownameCol = "kind"):
    colsLabel {"kind": "type", "murmur": "murmur (run 1)", "default": "default (run 1)"}
    optCssTheme()
  nbTable t
)

nbText: """
## Does nimaki reach other projects?

No. Pietro asked it about narry, which uses nimaki for its documentation. A program that imports
nimaki is compiled from its own folder, so Nim reads that project's settings files, not
nimaki's. And a copy of nimaki installed by nimble holds only `src/`, without `nim.cfg` or
`config.nims`.

It was checked two ways. For the release 0.1.0, `tools/installcheck.nim` installs nimaki with
nimble and builds a program outside the repository (post [nimaki 0.1.0](../nimaki-0-1-0/)). For
this post, a program in a folder of its own imported nimaki from this checkout and printed
whether the two switches were on: off, in C and in JavaScript, and it drew its pie.

The one way to get nimaki's settings is to put a program inside nimaki's folder, as the timing
program of the Nimaid posts was. Its C build no longer changes hashes; its JavaScript build
still does, when it is compiled there.

A project's own JavaScript build of nimaki is slower without the switches, by the amount of the
table above. The page [Using nimaki](../../using/#a-faster-javascript-build) now shows how to turn
them on. nimaki's own JavaScript files, the ones a release attaches, are built inside the
repository, so they have them.

## What this changes for the port

- `config.nims` sets `nimStringHash2` and `nimIntHash1` for JavaScript builds only; `nim.cfg`
  no longer sets them (decision 0027, superseding 0017).
- The C and JavaScript builds no longer keep a plain `Table` in the same order. Nothing drawn
  depends on it: Pele's `Map` and `Set` are `OrderedTable` and `OrderedSet` in the port.
- The porting guide and *Using nimaki* say it; the step `js-only-hashes` is done on the
  [roadmap](../../roadmap/).

## Sources

- Nim's hashes: `lib/pure/hashes.nim` of Nim 2.2.4, where `nimStringHash2` and `nimIntHash1`
  choose the hashes; where Nim looks for settings files: the
  [Nim compiler user guide](https://nim-lang.org/docs/nimc.html#compiler-usage-configuration-files).
- The timings: `docs/devlog/data/js_only_hashes/bench.json`, from `build/bench/bench` (the
  page [Benchmark](../../benchmark/) explains it), built once with each pair of hashes.
- The referee: `nim r -d:release tools/difftest.nim --strict` and
  `nim r tools/difftest.nim --js --strict` (`docs/data/difftest.json`, `docs/data/js.json`).
"""

nbSave
