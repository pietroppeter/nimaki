## devlog: 22 Dec 2026 A | Nim, in diagrams | nimaki is written in Nim, so on the day it is announced on the Nim forum it draws the language that made it: where Nim comes from, how its two compilers turn text into a program, how it frees memory, and where nimaki sits among Nim's packages.
## kind: article
import std/[os, strformat, strutils, json, tables, options, algorithm, sequtils]
import nimib
import ../blocks, ../site, ../pele

nbInit
nb.usePost()

# Every diagram of the page is drawn by nimaki for a phone-wide column and checked against Pele's
# drawing with the same options (`nbMermaid` fails the build when the bytes differ).
const phone = 390.0
let here = docsDir / "devlog" / "data" / "nim_in_diagrams"
var drawn = 0
template show(text, caption: string) =
  nbMermaid text, caption, %*{"maxWidth": phone}
  inc drawn

# The data the page reads: Nim's package list, counted on the day the article was written
# (packages.nim), and the imports of nimaki's modules as the Nim compiler sees them (imports.nim).
let packages = parseFile(here / "packages.json")
let imports = parseFile(here / "imports.json")

# nimaki's modules, in five groups: its diagram types, its shared core, the two packages it
# imports, and Nim's standard library (with `system`, which every module imports without asking).
proc group(module: string): string =
  if module == "nimaki": "entry"
  elif module.startsWith("nimaki/diagrams/common/"): "core"
  elif module.startsWith("nimaki/diagrams/"): "types"
  elif module.startsWith("nimaki/"): "core"
  elif module.startsWith("../deps/regex/"): "regex"
  elif module.startsWith("../deps/unicodedb/"): "unicodedb"
  else: "std"
var modules = initCountTable[string]()
var between = initCountTable[(string, string)]()
var seen: seq[string]
var borrowers: seq[string]   # "swimlane from flowchart": a type that imports another type
proc typeOf(module: string): string = module.split('/')[2]
for e in imports["edges"]:
  let (a, b) = (e[0].getStr, e[1].getStr)
  if group(a) == "types" and group(b) == "types" and typeOf(a) != typeOf(b):
    let s = typeOf(a) & " from " & typeOf(b)
    if s notin borrowers: borrowers.add s
  for m in [a, b]:
    if m notin seen:
      seen.add m
      modules.inc group(m)
  if group(a) != group(b): between.inc (group(a), group(b))
let moduleCount = seen.len
let importCount = imports["edges"].len

# Lines of Nim in nimaki's src/, by part, read from the files when the page is built.
proc nimLines(dir: string): int =
  for f in walkDirRec(dir):
    if f.endsWith(".nim"): result += readFile(f).countLines
let src = repoDir / "src" / "nimaki"
var typeLines: seq[(string, int)]
for kind, path in walkDir(src / "diagrams"):
  if kind == pcDir and path.lastPathPart != "common": typeLines.add (path.lastPathPart, nimLines(path))
typeLines.sort(proc (x, y: (string, int)): int = cmp(y[1], x[1]))
var coreLines: seq[(string, int)]
for part in ["layout", "svg", "text", "util"]: coreLines.add (part, nimLines(src / part))
coreLines.add ("diagrams/common", nimLines(src / "diagrams" / "common"))
var rootLines = 0
for kind, path in walkDir(src):
  if kind == pcFile and path.endsWith(".nim"): rootLines += readFile(path).countLines
coreLines.add ("the rest", rootLines)
let allLines = typeLines.mapIt(it[1]).foldl(a + b) + coreLines.mapIt(it[1]).foldl(a + b)

nbText: &"""
nimaki is a Mermaid renderer: it reads a diagram written as text and draws it as an SVG picture,
the same picture, byte for byte, that [Pele](https://github.com/obsidianmd/pele) draws. It is
written in [Nim](https://nim-lang.org/), and today it is introduced to the people who write Nim,
on [the Nim forum](https://forum.nim-lang.org/). So this third domain article (after [a web
page](../opening-a-web-page/) and [a kitchen](../a-kitchen-on-friday-night/)) turns the drawing
back on the language that made it: Nim's story, its compilers, its memory, its packages, and
nimaki's own place among them. Every diagram below is drawn by nimaki, and Pele drew the same
bytes when this page was built.

## The findings, first

- **Two compilers, one language.** Nim 2 is the compiler people use today; its latest release,
  2.4, came out on 28 October 2026 with incremental compilation (rebuilding only what changed).
  [Nimony](https://github.com/nim-lang/nimony) is the new implementation that will be Nim 3: its
  phases are separate programs that pass the code to each other as text files in a format called
  NIF.
- **Memory is counted, not traced.** Since Nim 2.0, the default way to free memory is ORC:
  every object counts its owners and is freed when the count reaches zero, and a small cycle
  collector catches the objects that keep each other alive.
- **{packages["packages"].getInt.thousands} packages** are in Nim's package list today, the list
  `nimble install` reads. nimaki leans on two of them, nitely's `regex` and `unicodedb`.
- **nimaki is {moduleCount} modules to the Nim compiler**, joined by {importCount.thousands}
  imports: `nim genDepend` lists them, and a diagram below groups them. Its own source is
  {allLines.thousands} lines of Nim.

## A short history

Nim was first called Nimrod; it took its short name with version 0.10.2 at the end of 2014. A
*timeline* diagram puts each year in a column and the events of that year under it.
"""

show """timeline
    title Nim, from its new name to Nim 3
    2014 : Nimrod is renamed Nim (0.10.2)
    2019 : Nim 1.0, a promise of stability
    2020 : ARC, a memory manager by counting (1.2)
         : ORC, the same with a cycle collector (1.4)
    2023 : Nim 2.0, ORC by default
    2024 : Nim 2.2
         : Nimony, the next compiler, begins
    2025 : Nimony 0.2
    2026 : NimConf, online, on 20 June
         : Nim 2.4, incremental builds
         : Nimony 0.6.4
         : nimaki is announced
""", "Nim's story since its rename, drawn by nimaki."

nbText: """
A *major version* (1.0, 2.0) is a promise about the language: code written for it keeps
compiling. The versions in between (1.2, 2.2, 2.4) add features, and the patch releases (2.4.2,
2.4.4) only fix bugs. The dates are those of the release posts on Nim's blog and of the tags in
Nimony's repository, linked under *Sources*.

## Nim in one picture

A *mindmap* puts one idea in the middle and the ideas it brings to mind around it. Here, the
parts of Nim a newcomer meets first:
"""

show &"""mindmap
  root((Nim))
    Compilers
      Nim 2, today
      Nimony, Nim 3
    Backends
      C
      C++
      Objective-C
      JavaScript
    Memory
      ORC, the default
      ARC, no cycle collector
      YRC, cycles across threads
      refc, the old way
    Tools
      nimble, packages
      atlas, dependencies
      nimsuggest, editors
      choosenim, versions
    Community
      The forum
      NimConf
      {packages["packages"].getInt.thousands} packages
""", "The parts of Nim, drawn by nimaki."

nbText: """
| Word | What it means |
|---|---|
| compiler | a program that turns a program's text into something a computer runs |
| backend | the language the compiler writes for the next tool: Nim writes C (or C++, or Objective-C) for a C compiler, or JavaScript for a browser |
| memory manager | the part of a running program that gives memory to new objects and takes it back when they are no longer used |
| package | a library someone published, that `nimble` downloads by name |

## What `nim c -r` does

Nim does not make machine code itself (yet: Nimony is learning to). It writes C, and a C compiler
(gcc, clang) turns that into a program. A *sequence diagram* shows who talks to whom, in order,
from top to bottom:
"""

show """sequenceDiagram
    actor You
    participant nim
    participant cc as C compiler
    participant hello as hello program
    You->>nim: nim c -r hello.nim
    nim->>nim: read, check and translate the code
    nim->>cc: C files in the nimcache folder
    cc->>cc: compile and link
    cc-->>nim: hello, an executable
    nim->>hello: run it (the -r)
    hello-->>You: Hello, World!
""", "What happens when you type nim c -r hello.nim, drawn by nimaki."

nbText: """
To *link* is to join the compiled pieces (your code, the standard library, the C runtime) into one
file the system can start. *nimcache* is the folder where Nim keeps the C it wrote, so that the
next build can skip the files that did not change.

## Inside the compiler

Nim's own [notes on the compiler](https://nim-lang.org/docs/intern.html) call its design
classic: a *lexer* cuts the text into tokens (words, numbers, symbols), a *parser* builds a
*syntax tree* from them (the nesting of the program: this call is inside that loop, inside that
proc), and *semantic checking* works out what every name refers to and what type every value
has. The tree is the interface between the steps. Macros run during the semantic check, on the
tree itself, in a small virtual machine (VM) inside the compiler.
"""

show """flowchart TD
    src[hello.nim] --> lexer[lexer: text to tokens]
    lexer --> parser[parser: tokens to a syntax tree]
    parser --> sem[semantic check: names, types, generics]
    sem <--> vm[VM: runs macros and compile-time code]
    sem --> transf[transf: rewrites the tree for the backends]
    transf --> cgen[cgen: writes C]
    transf --> jsgen[jsgen: writes JavaScript]
    cgen --> cc[C compiler and linker]
    cc --> exe([a program])
    jsgen --> js([a .js file])
""", "Nim 2's compiler, step by step, drawn by nimaki."

nbText: """
nimaki is built both ways: `nim c` gives a native library (and the Python package's wheels), and
`nim js` gives the `nimaki.js` a web page loads. The two builds draw every diagram of the
corpus as Pele does.

## Nimony, the next compiler

[Nimony's design](https://github.com/nim-lang/nimony/blob/master/doc/design.md) keeps the
classic steps but makes each one its own program, and the programs pass the code along as files
in [NIF](https://github.com/nim-lang/nifspec/blob/master/doc/nif-spec.md), a text format its
authors call "JSON for compilers". A file per module and per step means a step can be skipped
when its input did not change (*incremental* compilation) and run on another core at the same
time (*parallel* builds).
"""

show """flowchart TD
    src[hello.nim] --> nifler[nifler: parses Nim into NIF]
    nifler -- NIF --> nimsem[nimsem: names, types, macros, contracts]
    nimsem -- Shoggoth IR --> shoggoth[shoggoth: iterators, closures, destructors, exceptions]
    shoggoth -- Leng, the Arkham IR --> lengc[lengc: writes C or LLVM]
    shoggoth -- Leng --> arkham[arkham and nifasm: machine code]
    lengc --> exe([a program])
    arkham --> exe
    nimony{{nimony, the driver}} -. schedules with nifmake .-> nifler
    nimony -.-> nimsem
    nimony -.-> shoggoth
""", "Nimony's phases and the files between them, drawn by nimaki."

nbText: """
| Word | What it means |
|---|---|
| IR | *intermediate representation*: the program as a compiler holds it between two steps, no longer the text you wrote and not yet the code the machine runs |
| NIF | the text format of Nimony's IRs, built of nested parentheses like Lisp |
| lowering | rewriting high-level features (closures, iterators, exceptions) with simpler ones, step by step, until only what C or a CPU has is left |
| destructor | the code that frees an object; Nim's compiler adds the calls where an object's life ends |

The names are a nod to monsters of horror fiction (Shoggoth, Arkham), as the quote at the top of
the design notes suggests. In Nimony, compile-time code and *plugins* (programs that rewrite your
code while it compiles) are not interpreted: they are compiled to real programs that read NIF and
write NIF.
"""

show """sequenceDiagram
    participant n as nimony
    participant p as plugin program
    Note over n: finds a plugin call in the code
    n->>n: compile the plugin's source to a program
    n->>p: run it with x.in.nif
    p->>p: read the tree, rewrite it
    p-->>n: x.out.nif
    Note over n: reads the new tree back and goes on checking
""", "How a Nimony plugin works, drawn by nimaki."

nbText: """
## How Nim frees memory

Under ORC, every object a `ref` points to keeps a *reference count*: the number of places that
hold it. A copy adds one, the end of a variable's life takes one away, and at zero the object is
freed on the spot, by its destructor. When the compiler can see that a value is used for the last
time, it *moves* it instead of copying it, and the count does not change at all. A *state
diagram* shows the states one object goes through; on the arrows, +1 and -1 are what happens to
its count:
"""

show """stateDiagram-v2
    [*] --> Owned: new, 1
    Owned --> Shared: copy, +1
    Shared --> Shared: move, same
    Shared --> Owned: owner gone, -1
    Owned --> Freed: last owner gone
    Shared --> Suspect: -1, a cycle?
    Suspect --> Shared: reachable
    Suspect --> Freed: only a cycle
    Freed --> [*]
""", "The life of a ref object under ORC, drawn by nimaki."

nbText: """
A *cycle* is two objects (or more) that point at each other: each keeps the other's count above
zero, so counting alone never frees them. ORC remembers the objects whose count went down without
reaching zero, and from time to time runs *trial deletion* on them: it pretends to remove them and
sees whether anything outside the group still points in. ARC is the same scheme without that
collector, for code that knows it makes no cycles; YRC, new in 2.4, is ORC for cycles that cross
threads. [Nim's memory management page](https://nim-lang.org/docs/mm.html) has the details.

## Where releases come from

Nim is developed on one branch, `devel`. Each minor version gets its own branch when it is
released, and fixes are copied to it for the patch releases. A *git graph* draws the branches as
lines and the commits as dots; here each dot stands for many commits, and the tags are the
releases:
"""

show """---
config:
  gitGraph:
    mainBranchName: devel
    showCommitLabel: false
---
gitGraph
    commit
    branch version-2-2
    commit tag: "v2.2.0"
    checkout devel
    commit
    commit
    checkout version-2-2
    commit tag: "v2.2.10"
    checkout devel
    commit
    branch version-2-4
    commit tag: "v2.4.0"
    checkout version-2-2
    commit tag: "v2.2.14"
    checkout devel
    commit
    checkout version-2-4
    commit tag: "v2.4.2"
    checkout devel
    commit
    checkout version-2-4
    commit tag: "v2.4.4"
    checkout version-2-2
    commit tag: "v2.2.16"
    checkout devel
    commit
""", "Nim's release branches since 2.2, simplified, drawn by nimaki."

nbText: """
Two lines of releases live side by side: 2.2.16 and 2.4.4 came out on the same day, 14 December
2026, so a project that is not ready for 2.4 still gets its fixes.

## The grammar of an import

Nim's manual gives its grammar in a notation close to EBNF, and a *railroad diagram* draws a
grammar rule as a track: start on the left, follow any path the rails allow, and every path is a
valid text. Here are the two rules that bring a module in, simplified from Nim's
[grammar](https://nim-lang.org/docs/manual.html#syntax-grammar) (where a module or a name is
any expression):
"""

show """railroad-ebnf-beta
title "Two ways to import"
import = "import" , module , ( { "," , module } | "except" , name , { "," , name } ) ;
from = "from" , module , "import" , name , { "," , name } ;
""", "Nim's import and from statements, as railroads, drawn by nimaki."

nbText: """
So `import std/strutils, std/os`, `import std/strutils except toUpper` and
`from std/math import PI, ceil` are all on the rails; nimaki's own modules use the three of them.

## Nim's packages

Nim's package list is one JSON file in a GitHub repository,
[nim-lang/packages](https://github.com/nim-lang/packages): each entry gives a name, where its code
lives and a few tags. An *xy chart* counts the tags used most:
"""

var tagNames, tagCounts: seq[string]
for t in packages["tags"].elems[0 ..< 8]:
  tagNames.add "\"" & t["tag"].getStr & "\""
  tagCounts.add $t["packages"].getInt
show &"""xychart horizontal
    title "The most used tags of Nim's packages"
    x-axis [{tagNames.join(", ")}]
    y-axis "packages"
    bar [{tagCounts.join(", ")}]
""", &"""Tags of the {packages["packages"].getInt.thousands} packages in Nim's list on {packages["date"].getStr}, drawn by nimaki."""

nbText: &"""
A *wrapper* is a package that lets Nim call a library written in C (or another language), and
there are {packages["tags"][1]["packages"].getInt} of them: because Nim writes C, using a C
library is close to free. nimaki is not in the list yet; adding it is the step after this
article.

## nimaki among the modules

The Nim compiler can say what a program imports: `nim genDepend src/nimaki.nim` writes every
import it follows, {importCount.thousands} of them between {moduleCount} modules
(as Nim {imports["compiler"].getStr.split(' ')[3]} saw them). The script that asked is folded under the diagram. Grouped in
six, with the number of imports across each pair of groups on the arrows:
"""

const groupLabel = {"entry": "src/nimaki.nim, the entry point", "types": "diagram types", "core": "nimaki's shared core",
  "regex": "regex, by nitely", "unicodedb": "unicodedb, by nitely",
  "std": "Nim's standard library"}.toTable
var graph = "flowchart TD\n"
for g in ["entry", "types", "core", "regex", "unicodedb", "std"]:
  let count = if modules[g] == 1: "" else: &": {modules[g]} modules"
  graph.add &"    {g}[\"{groupLabel[g]}{count}\"]\n"
var pairs = toSeq(between.pairs)
pairs.sort(proc (x, y: ((string, string), int)): int = cmp(y[1], x[1]))
for (pair, n) in pairs:
  graph.add &"    {pair[0]} -- {n} --> {pair[1]}\n"
show graph, "nimaki's modules and what they import, grouped, drawn by nimaki."

nbFold "The script that asks the Nim compiler":
  nbText "```nim\n" & readFile(here / "imports.nim").strip & "\n```\n"

nbText: &"""
The entry point imports every diagram type, and each type reads its own text and draws its own
picture, with the shared core (the labels, the layouts, the SVG writer, the scanners in
`diagrams/common`) under all of them. Only {borrowers.len} types import another type:
{borrowers.join(" and ")}. The regular
expressions come from nitely's `regex` in the C build; the JavaScript build uses the browser's
own (decision 0019). A *treemap* shows where the {allLines.thousands} lines of nimaki's source
are, one box per part, its area the number of lines:
"""

var tree = "treemap-beta\n\"Diagram types\"\n"
var others = 0
for i, (name, n) in typeLines:
  if i < 8: tree.add &"    \"{name}\": {n}\n" else: others += n
tree.add &"    \"{typeLines.len - 8} more types\": {others}\n\"Shared core\"\n"
for (name, n) in coreLines: tree.add &"    \"{name}\": {n}\n"
show tree, "Lines of Nim in nimaki's source, by part, drawn by nimaki."

nbText: &"""
The biggest types are {typeLines[0][0]}, {typeLines[1][0]} and {typeLines[2][0]}; together,
the {typeLines.len} types are about {(typeLines.mapIt(it[1]).foldl(a + b) * 100) div allLines}%
of the code, and the shared core the rest.

## Ideas this page did not draw

Pietro reads these articles in review mode and keeps what works, so here are more diagrams the
same story could use:

- a *class diagram* of a Nim type hierarchy (`object`, `ref object`, `of RootObj`) and Nimony's
  new sum types;
- a *gantt chart* of a release cycle, from branching to the patch releases;
- a *sankey diagram* of nimaki's imports, module by module, instead of the five groups;
- a *quadrant chart* of the backends (how fast the result runs, where it runs).
"""

nbNote "Which of these diagrams should stay, and which of the ideas above should be drawn?",
  nkQuestion, "For Pietro"

nbText: &"""
## What this changes for the port

- Nothing to fix: the {drawn} diagrams of this page are new inputs that nimaki draws as Pele does.
- Two small scripts (`docs/devlog/data/nim_in_diagrams/imports.nim` and `packages.nim`) keep the
  data of the page, and can be rerun to bring it up to date.

## Sources

- Nim's blog: [0.10.2, the rename](https://nim-lang.org/blog/2014/12/29/version-0102-released.html),
  [1.0](https://nim-lang.org/blog/2019/09/23/version-100-released.html),
  [1.2 with ARC](https://nim-lang.org/blog/2020/04/03/version-120-released.html),
  [1.4 with ORC](https://nim-lang.org/blog/2020/10/16/version-140-released.html),
  [2.0](https://nim-lang.org/blog/2023/08/01/nim-v20-released.html),
  [2.2](https://nim-lang.org/blog/2024/10/02/nim-220-2010.html),
  [NimConf 2026](https://nim-lang.org/blog/2026/04/07/nimconf-2026.html),
  [2.4](https://nim-lang.org/blog/2026/10/28/nim-240.html),
  [2.4.4](https://nim-lang.org/blog/2026/12/14/nim-244.html) and
  [2.2.16](https://nim-lang.org/blog/2026/12/14/nim-2216.html).
- Nim's documentation: [the compiler's internals](https://nim-lang.org/docs/intern.html),
  [memory management](https://nim-lang.org/docs/mm.html) and
  [the grammar](https://nim-lang.org/docs/manual.html#syntax-grammar) (read in the
  [Nim repository](https://github.com/nim-lang/Nim/tree/devel/doc), `doc/intern.md`, `doc/mm.md`,
  `doc/grammar.txt`, on 22 December 2026). The release branches and tags are those of the
  repository on that day.
- Nimony: [the repository](https://github.com/nim-lang/nimony), its
  [design notes](https://github.com/nim-lang/nimony/blob/master/doc/design.md) and
  [differences from Nim 2](https://github.com/nim-lang/nimony/blob/master/doc/differences.md);
  the first commit (6 July 2024) and the tags v0.2.0 (3 November 2025) and v0.6.4
  (29 November 2026) are read from its git history.
- The packages: [nim-lang/packages](https://github.com/nim-lang/packages), counted by
  `packages.nim` on {packages["date"].getStr}.
- nimaki's imports: `nim genDepend`, run by `imports.nim`; its lines are counted from `src/` when
  the page is built.
"""

nbSave
