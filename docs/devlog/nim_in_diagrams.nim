## devlog: 22 Dec 2026 A | Nim, in diagrams | nimaki is written in Nim, so on the day it is announced on the Nim forum it draws the language that made it: where Nim comes from, how its two compilers turn text into a program, how it frees memory, and where nimaki sits among Nim's packages.
## kind: article
import std/[os, strformat, strutils, json, tables, options, algorithm, sequtils, math]
import nimib
import ../blocks, ../site, ../pele
import nimaki, nimaki/modeljson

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
back on the language that made it, with Nim's own data: its history from the first commit, its
two compilers, how it frees memory, its releases, its grammar, its packages, and the modules of
nimaki itself. Every diagram below is drawn by nimaki, and Pele drew the same bytes when this
page was built.

## A short history

Nim began in 2008 as Nimrod, the work of Andreas Rumpf, and took its short name with version
0.10.2 at the end of 2014. A *timeline* diagram puts each year in a column and the events of that
year under it.
"""

# Nim at FOSDEM, Brussels' free software weekend (early February every year): the talks about Nim
# or about projects built with it, and the stand of 2018, as tabelline's story "FOSDEM, twenty-six
# times" lists them (copied in fosdem.csv). One line per year goes first in that year's column.
var fosdem = initOrderedTable[string, seq[(string, string, string, string)]]()   # year: (kind, title, by, url)
for line in lines(here / "fosdem.csv"):
  if line.startsWith('#') or line.startsWith("year,"): continue
  var row: seq[string]
  var cell = ""
  var quoted = false
  for c in line:
    if c == '"': quoted = not quoted
    elif c == ',' and not quoted: row.add cell; cell = ""
    else: cell.add c
  row.add cell
  fosdem.mgetOrPut(row[0], @[]).add (row[1], row[3], row[4], row[6])
proc fosdemLine(year: string): string =
  let items = fosdem[year]
  let talks = items.countIt(it[0] != "stand")
  if talks == 0: "FOSDEM, a Nim stand in Brussels"
  elif year == "2022": &"FOSDEM, a Nim devroom online, {talks} talks"
  elif talks == 1: "FOSDEM, one talk"
  else: &"FOSDEM, {talks} talks"
let fosdemTalks = toSeq(fosdem.values).mapIt(it.countIt(it[0] != "stand")).foldl(a + b)

let history = {
  "2008": @["First commit, Initial import (22 June)", "First release (23 June)"],
  "2009": @["Nimrod announced on python-list (8 May)", "0.8.6, the compiler now written in Nimrod"],
  "2010": @["Dominik Picheta's first commit (22 March)"],
  "2014": @["Nimrod is renamed Nim (0.10.2)"],
  "2015": @["The first Nim event, in Kyiv (14 and 15 November)"],
  "2018": @[],
  "2019": @["Nim 1.0, a promise of stability"],
  "2020": @["ARC, a memory manager by counting (1.2)", "NimConf 2020, online (20 June)",
            "ORC, the same with a cycle collector (1.4)"],
  "2021": @["NimConf 2021 (26 June)"],
  "2022": @["NimConf 2022 (22 October)"],
  "2023": @["Nim 2.0, ORC by default"],
  "2024": @["Nimony, the next compiler, begins", "Nim 2.2", "NimConf 2024 (26 October)"],
  "2025": @["Nimony 0.2"],
  "2026": @["NimConf 2026 (20 June)", "Nim 2.4, incremental builds", "Nimony 0.6.4",
            "nimaki is announced"]}
var timeline = "timeline\n    title Nim, from its first commit to Nim 3\n"
for (year, events) in history:
  var all = events
  if fosdem.hasKey(year): all.insert fosdemLine(year), 0
  for i, ev in all:
    timeline.add (if i == 0: "    " & year else: "        ") & " : " & ev & "\n"
show timeline, "Nim's story from its first commit, drawn by nimaki."

nbText: &"""
A timeline holds text, not links, so here is where each event can be read:

| When | What | Read it |
|---|---|---|
| 22 Jun 2008 | the first commit, by Andreas Rumpf | [405b860](https://github.com/nim-lang/Nim/commit/405b86068e6a3d39970b9129ceec0a9108464b28) |
| 23 Jun 2008 | the first release | [916c25f](https://github.com/nim-lang/Nim/commit/916c25f9a70b68eb7a5e2c45d7cc2e10c6e3a525) |
| 8 May 2009 | Nimrod announced on Python's mailing list | [python-list](https://mail.python.org/pipermail/python-list/2009-May/536904.html) |
| 21 Dec 2009 | 0.8.6, the oldest post on Nim's blog | [the post](https://nim-lang.org/blog/2009/12/21/version-086-released.html) |
| 22 Mar 2010 | the first commit of Dominik Picheta (dom96) | [c6b4d0e](https://github.com/nim-lang/Nim/commit/c6b4d0e5ccd45ed3ac2414161b567e0135b277f4) |
| 29 Dec 2014 | 0.10.2, Nimrod becomes Nim | [the post](https://nim-lang.org/blog/2014/12/29/version-0102-released.html) |
| 14 Nov 2015 | the first Nim event, Kyiv | [the post](https://nim-lang.org/blog/2015/10/16/first-nim-conference.html) |
| 23 Sep 2019 | Nim 1.0 | [the post](https://nim-lang.org/blog/2019/09/23/version-100-released.html) |
| 3 Apr 2020 | Nim 1.2, with ARC | [the post](https://nim-lang.org/blog/2020/04/03/version-120-released.html) |
| 20 Jun 2020 | NimConf 2020 | [the post](https://nim-lang.org/blog/2020/05/14/nim-conference.html) |
| 16 Oct 2020 | Nim 1.4, with ORC | [the post](https://nim-lang.org/blog/2020/10/16/version-140-released.html) |
| 26 Jun 2021 | NimConf 2021 | [the post](https://nim-lang.org/blog/2021/06/11/nim-conference.html) |
| 22 Oct 2022 | NimConf 2022 | [the post](https://nim-lang.org/blog/2022/10/21/nim-conference.html) |
| 1 Aug 2023 | Nim 2.0 | [the post](https://nim-lang.org/blog/2023/08/01/nim-v20-released.html) |
| 6 Jul 2024 | Nimony's first commit | [the repository](https://github.com/nim-lang/nimony) |
| 2 Oct 2024 | Nim 2.2 | [the post](https://nim-lang.org/blog/2024/10/02/nim-220-2010.html) |
| 26 Oct 2024 | NimConf 2024 | [the post](https://nim-lang.org/blog/2024/10/23/nimconf-2024.html) |
| 3 Nov 2025 | Nimony 0.2.0 | [the tag](https://github.com/nim-lang/nimony/releases/tag/v0.2.0) |
| 20 Jun 2026 | NimConf 2026 | [the post](https://nim-lang.org/blog/2026/04/07/nimconf-2026.html) |
| 28 Oct 2026 | Nim 2.4 | [the post](https://nim-lang.org/blog/2026/10/28/nim-240.html) |
| 29 Nov 2026 | Nimony 0.6.4 | [the tag](https://github.com/nim-lang/nimony/releases/tag/v0.6.4) |

FOSDEM is the free software weekend held in Brussels every February. Nim has been there since a
stand in 2018: {fosdemTalks} talks about Nim, or about projects built with it, in the years drawn
above, and a devroom of its own (a room with a day of talks on one subject) in 2022, online. The
list comes from tabelline's story [FOSDEM, twenty-six times](https://pietroppeter.github.io/tabelline/stories/fosdem/),
which reads FOSDEM's own schedules; every talk is folded here:
"""

nbFold "Nim at FOSDEM, every talk":
  var md = "| Year | Talk | By |\n|---|---|---|\n"
  for year, items in fosdem:
    for (kind, title, by, url) in items:
      let name = if kind == "stand": "The Nim stand" else: title.replace("|", "\\|")
      md.add &"| {year} | [{name}]({url}) | {by} |\n"
  nbText md

nbText: """
Nim's blog has a post for each NimConf above, and none for 2023 or 2025. The first commits are
read from Nim's git history; the python-list message could not be opened from the machine this
page was written on (its date is from a web search), so check it before quoting it.

A *major version* (1.0, 2.0) is a promise about the language: code written for it keeps
compiling. The versions in between (1.2, 2.2, 2.4) add features, and the patch releases (2.4.2,
2.4.4) only fix bugs.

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
## Objects, and the new sum types

Nim has two ways to make a value that can be one of several kinds. The first is *inheritance*:
an object type can extend another (`of RootObj`), and a `method` picks the right code for the
kind the value really is when the program runs. This runs on the page:
"""

nbCode:
  type
    Animal = ref object of RootObj
      name: string
    Dog = ref object of Animal
    Cat = ref object of Animal
      lives: int

  method speak(a: Animal): string {.base.} = a.name & " makes a sound"
  method speak(d: Dog): string = d.name & " says woof"
  method speak(c: Cat): string = c.name & " says meow, with " & $c.lives & " lives"

  for a in [Animal(Dog(name: "Rex")), Cat(name: "Tom", lives: 9)]:
    echo a.speak

nbText: """
The second is a *sum type*: one type whose values come in a fixed set of shapes, each with its
own fields. Nim always had them as *case objects*, with an enum to name the shapes; Nim 2.4 gives
them a shorter form, where the shapes name themselves ([the 2.4 post](https://nim-lang.org/blog/2026/10/28/nim-240.html#sum-types)):

```nim
type
  Node = ref object
    case
    of IntLit: intVal: int
    of AddOp, SubOp:
      leftOp, rightOp: Node

proc eval(n: Node): int =
  case n
  of IntLit(v): v
  of AddOp(a, b): eval(a) + eval(b)
  of SubOp(a, b): eval(a) - eval(b)
```

That code needs Nim 2.4, newer than the 2.2 that builds this site, so it is shown and not run. A
*class diagram* draws both: boxes are types, with their fields and procs, and a hollow arrow points
from a type to the one it extends. A sum type's shapes are not subtypes, so they are drawn as its
*branches*, joined to it by a line with a diamond (a part of the type):
"""

show """classDiagram
    class RootObj
    class Animal {
        +name: string
        +speak() string
    }
    class Dog {
        +speak() string
    }
    class Cat {
        +lives: int
        +speak() string
    }
    RootObj <|-- Animal
    Animal <|-- Dog
    Animal <|-- Cat
    class Node {
        <<sum type>>
        +eval() int
    }
    class IntLit {
        <<branch>>
        +intVal: int
    }
    class AddOp {
        <<branch>>
        +leftOp: Node
        +rightOp: Node
    }
    class SubOp {
        <<branch>>
        +leftOp: Node
        +rightOp: Node
    }
    Node *-- IntLit
    Node *-- AddOp
    Node *-- SubOp
""", "Inheritance and a sum type, drawn by nimaki."

nbText: """
With inheritance, anyone can add a new kind later, in another module; with a sum type the list of
shapes is closed, so the compiler can check that a `case` handles every one of them.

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

A *gantt chart* lays the same releases along a calendar: each bar is the time a release was the
newest of its line, from its own release post to the next one (or to the day of this article).
The two lines overlap from October, and Nimony's tags run beside them:
"""

show """gantt
    title The releases of 2026
    dateFormat YYYY-MM-DD
    axisFormat %b
    section version-2-2
    2.2.8 :2026-02-23, 2026-04-24
    2.2.10 :2026-04-24, 2026-09-08
    2.2.12 :2026-09-08, 2026-10-28
    2.2.14 :2026-10-28, 2026-12-14
    2.2.16 :2026-12-14, 2026-12-22
    section version-2-4
    2.4.0 :2026-10-28, 2026-11-13
    2.4.2 :2026-11-13, 2026-12-14
    2.4.4 :2026-12-14, 2026-12-22
    section Nimony
    0.6.2 :2026-09-08, 2026-11-29
    0.6.4 :2026-11-29, 2026-12-22
""", "The releases of Nim and Nimony in 2026, drawn by nimaki."

nbText: """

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

In Nim, a *module* is one `.nim` file, and an *import* is a line where one file asks to use
another (`import std/strutils`). To build nimaki, the compiler reads {moduleCount} files: nimaki's
own {modules["entry"] + modules["types"] + modules["core"]}, and {modules["std"] + modules["regex"] + modules["unicodedb"]}
from Nim's standard library and the two packages nimaki uses. Between them there are
{importCount.thousands} imports. The compiler can list them all: `nim genDepend src/nimaki.nim`
writes one line per import (here as Nim {imports["compiler"].getStr.split(' ')[3]} saw them; the
script that asked is folded under the diagram). Grouped in six, with the number of imports from
one group to another on the arrows:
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

# The same imports, one level finer: which part of the shared core each import lands in, and what
# each part imports in turn from outside nimaki (a sankey diagram cannot loop, so imports inside
# one part, or from one part of the core to another, are left out).
proc part(module: string): string =
  case group(module)
  of "types": "Diagram types"
  of "regex": "regex"
  of "unicodedb": "unicodedb"
  of "std": "Nim's standard library"
  of "entry": "Entry point"
  else:
    let p = module.split('/')
    if p.len == 2: "Core modules" elif p[1] == "diagrams": "diagrams/common" else: p[1]
var flows = initCountTable[(string, string)]()
for e in imports["edges"]:
  let (a, b) = (part(e[0].getStr), part(e[1].getStr))
  if a == b or a == "Entry point" or b == "Diagram types": continue
  if group(e[0].getStr) == "core" and group(e[1].getStr) == "core": continue
  flows.inc (a, b)
var flowList = toSeq(flows.pairs)
flowList.sort(proc (x, y: ((string, string), int)): int = cmp(y[1], x[1]))
var sankey = "sankey\n"
for (pair, n) in flowList: sankey.add &"{pair[0]},{pair[1]},{n}\n"

nbText: """
A *sankey diagram* draws amounts as streams whose width is the amount. Here the streams are
imports: from the diagram types into each part of the shared core, and from there out to the
libraries nimaki stands on:
"""

show sankey, "Where nimaki's imports go, part by part, drawn by nimaki."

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

## nimaki's builds

Because Nim has more than one backend, one source gives nimaki several builds: a C library (which
the Python package wraps), `nimaki.js` from the JavaScript backend, and a WebAssembly module
built from the C. [The benchmark](../../benchmark/) times each of them, and Pele, drawing the whole
corpus. A *quadrant chart* places things on two axes and splits the plane in four; here the left
to right position is speed (the fastest build at the right), and up or down is only where the
build runs:
"""

let bench = parseFile(docsDir / "data" / "bench.json")
proc corpusMs(engine: string): float =
  for _, t in bench["engines"][engine]["types"]:
    var r = t["rounds"].elems.mapIt(it.getFloat)
    r.sort()
    result += (r[(r.len - 1) div 2] + r[r.len div 2]) / 2
let fastest = min(["c", "js", "wasm", "pele"].mapIt(corpusMs(it)))
proc speed(engine: string): string = formatFloat(0.05 + 0.9 * fastest / corpusMs(engine), ffDecimal, 2)
show &"""quadrantChart
    title Where each build runs, and how fast
    x-axis Slower --> Faster
    y-axis On a computer --> In a browser
    quadrant-1 Fast in a browser
    quadrant-2 Slower in a browser
    quadrant-3 Slower on a computer
    quadrant-4 Fast on a computer
    C library: [{speed("c")}, 0.3]
    Python wheel: [{speed("c")}, 0.15]
    WebAssembly: [{speed("wasm")}, 0.7]
    nimaki.js: [{speed("js")}, 0.85]
    Pele: [{speed("pele")}, 0.6]
""", &"""nimaki's builds and Pele, by the time each takes to draw the corpus ({bench["date"].getStr}), drawn by nimaki."""

nbText: &"""
The C build draws the {bench["cases"].getInt.thousands} diagrams of the corpus in
{corpusMs("c").round.int} ms, WebAssembly in {corpusMs("wasm").round.int} ms, Pele in
{corpusMs("pele").round.int} ms and `nimaki.js` in {corpusMs("js").round.int} ms (medians of
{bench["rounds"].getInt} rounds, on {bench["date"].getStr}). The Python wheel is the C library, so it
draws as fast. WebAssembly and `nimaki.js` run in a browser, and in Node, as Pele does.

## Using nimaki from Nim

Every diagram above went through one call. This is what a Nim program does with nimaki, after
`requires "nimaki"` in its `.nimble` file; the code runs on the page.
"""

nbCode:
  let text = """flowchart LR
    src[hello.nim] --> nim(nimaki) --> svg[an SVG picture]"""
  let drawing = render(text)               # the SVG text, and its size
  echo drawing.diagramType, ", ", drawing.width, " by ", drawing.height, " pixels"
  echo drawing.svg.len, " characters of SVG"

nbText: """
`render` returns the picture as text, so it can go in a file, a web page, a nimib notebook or a
server's answer; no browser and no Node are involved. Options fit the drawing to its place, such
as the width of a phone or the fonts of the page:
"""

nbCode:
  let narrow = render(text, RenderOptions(maxWidth: some 300.0))
  echo "fit to 300 pixels: ", narrow.width, " by ", narrow.height
  echo "which type? ", detectType(text), "; can nimaki draw it? ", supports(text)

nbText: """
A diagram can also be read without being drawn. `parse` gives the model (the nodes, the edges,
the labels), and `modelJson` writes it in the same JSON Pele gives, for a tool that wants the
data rather than the picture. Text that is not a valid diagram raises `PeleError`, with a code
and the place of the mistake:
"""

nbCode:
  let model = parse(text).modelJson
  echo "nodes: ", model["nodes"].len, ", edges: ", model["edges"].len
  try:
    discard render("flowchart LR\n  A -->")
  except PeleError as e:
    echo e.code, " error, line ", e.line, ", column ", e.column, ":\n", e.msg

nbText: """
Last, theming. A drawing does not fix its colours: each one is a CSS variable with a fallback,
`var(--pele-line, #1f1f1f)`, so the page around it decides. The same SVG text, not drawn again,
here in a light theme and in a dark one ([Theming](../../theming/) lists every variable):
"""

doAssert drawing.svg == peleSvg(text), "the drawing of the Nim section must be Pele's"
nbSvg drawing.svg, "The SVG of render(text), in a light theme.", dlExample
nbSvg drawing.svg, "The same bytes, in a dark theme.", dlExampleDark

nbText: """
## Colours inside a diagram

The page decides the colours of a whole drawing; the Mermaid text can also pick out a few parts.
`classDef` names a style, `class` gives it to nodes, `style` colours one node, and `linkStyle`
one arrow (counted from 0, in the order the text writes them). Here the path from a Nim file to
a running program, with Nim's own steps in gold, what comes out in teal, and the step Nim hands
to another tool drawn dashed:
"""

let coloured = """flowchart LR
    src[hello.nim] --> nim[nim c] --> c[C code] --> cc[C compiler] --> exe([a program])
    nim --> js([JavaScript])
    classDef nimStep fill:gold,stroke:darkgoldenrod,color:black
    classDef output fill:teal,stroke:darkslategray,color:white
    class src,nim nimStep
    class exe,js output
    style cc stroke-dasharray: 5 5
    linkStyle 0,1 stroke:darkgoldenrod,stroke-width:3px
"""
show coloured, "Styles written in the Mermaid text, drawn by nimaki."

nbText: """
The colours written in the text stay as they are in a light page and a dark one; everything else
still follows the page's `--pele-*` variables.

## Diagrams you can edit

nimaki also compiles to JavaScript, so the same drawing code can run in the reader's browser.
The box below holds the text of the diagram above: change it (a label, a colour, a new arrow)
and nimaki, running on this page, draws it again as you type. The [Playground](../../playground/)
has one diagram of every type drawn this way, and room to try your own.
"""

nbPlayground coloured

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
- Nim's first commits: [405b860](https://github.com/nim-lang/Nim/commit/405b86068e6a3d39970b9129ceec0a9108464b28),
  [916c25f](https://github.com/nim-lang/Nim/commit/916c25f9a70b68eb7a5e2c45d7cc2e10c6e3a525) and
  [c6b4d0e](https://github.com/nim-lang/Nim/commit/c6b4d0e5ccd45ed3ac2414161b567e0135b277f4), read
  from Nim's git history. The python-list announcement's date comes from a web search: the
  archive could not be opened from the machine this page was written on.
- Nim at FOSDEM: `fosdem.csv`, copied from tabelline's story
  [FOSDEM, twenty-six times](https://pietroppeter.github.io/tabelline/stories/fosdem/)
  (`docs/stories/data/fosdem/story/nim.csv` at tabelline's commit 47ba07b), which reads FOSDEM's
  schedules on archive.fosdem.org.
- The speed of nimaki's builds: `docs/data/bench.json`, the last run of [the benchmark](../../benchmark/).
- nimaki's imports: `nim genDepend`, run by `imports.nim`; its lines are counted from `src/` when
  the page is built.
"""

nbSave
