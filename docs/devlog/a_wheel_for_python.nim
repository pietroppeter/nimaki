## devlog: 16 Dec 2026 A | A wheel for Python | nimaki is now a Python package: pip installs one file, with no Nim and no Node, and it draws as Pele does on Linux, macOS and Windows. Checking that on every platform found a pixel that Apple silicon had wrong.
## kind: tooling
import std/[json, math, sequtils, strformat, strutils]
import nimib
import tabelline, tabelline/nimib
import ../blocks, ../pele

nbInit
nb.usePost()

# The wheels of one run of .github/workflows/wheels.yml, and the corpus on Apple silicon before
# the fix (tests/cabi/smoke.py on a Mac).
let
  data = parseFile(docsDir / "devlog" / "data" / "a_wheel_for_python" / "wheels.json")
  wheels = data["wheels"].getElems
  cases = data["cases"].getInt
  before = data["appleSiliconBefore"]
proc mb(n: int): string = formatFloat(n / 1_000_000, ffDecimal, 1) & " MB"
proc thousands(n: int): string = insertSep($n, ',')
let sizes = wheels.mapIt(it["bytes"].getInt)

nbText: &"""
## The findings, first

- **nimaki is a Python package**, in `python/`: `nimaki.render(text).svg` gives the drawing,
  `nimaki.parse(text).model` the diagram as data. It is a thin layer over the C ABI
  ([A C ABI](../a-c-abi/)).
- **{wheels.len} wheels**, for Linux, macOS and Windows, from {mb(min(sizes))} to {mb(max(sizes))}. A
  *wheel* is a package already built: `pip` copies it in place, and needs no Nim, no compiler and
  no Node.
- **Each wheel draws as Pele on its own platform**: all {cases.thousands} cases of the corpus
  (Pele's and diagrammari's), byte for byte, through the installed package.
- **On Apple silicon nimaki did not**: {before["different"].getInt} of {before["cases"].getInt.thousands}
  drawings (the same cases, the pies twice) were different, two of them by a whole pixel. CI ran only on Linux x86-64, where it does not
  happen. It touched every native build on arm64, not only Python's, and is fixed for all of them.
- **This step comes from a fork**, so it could not claim its roadmap step in a pull request merged
  first. The step, the code, the decision record (0024, *proposed*) and this post arrive together.
"""

nbText: """
## From Python

```python
import nimaki

drawing = nimaki.render('pie title Pets\n  "Dogs" : 386\n  "Cats" : 85', font_size=14)
drawing.svg, drawing.width, drawing.height

nimaki.parse("flowchart LR\n  A --> B").model["edges"]

try:
    nimaki.render('pie\n  "Dogs" 386')
except nimaki.PeleError as e:
    print(e.code, e.line, e.column)   # syntax 2 10
```

The options are Pele's, with Python's spelling: `maxWidth` is `max_width`. They are written out
as arguments of `render`, so an editor completes them and a misspelled one is an error, where
Pele ignores it. An error in the diagram is an exception with Pele's code and place. In a Jupyter
notebook, a drawing shows itself.
"""

nbMermaid """
flowchart LR
  P[Python program] -->|render| K[nimaki package]
  K -->|JSON, through ctypes| L[compiled library]
  L -->|JSON with the SVG| K
  subgraph wheel [one wheel]
    K
    L
  end
""", "What a wheel holds: a page of Python, and nimaki compiled for one platform."

nbText: """
## One file per platform, not per Python

Compiled code runs on one system and one processor, so each platform needs its own wheel. The name
of a wheel says which, in three tags: `py3-none-win_amd64` is *any Python 3*, *no particular
Python interface*, *Windows on x86-64*.

Many packages need a wheel per Python version too, because they use Python's own C interface. This
one does not: `ctypes`, in Python's standard library, loads a C library and calls it, so the
library never knows which Python is there.

Linux has two families, told apart by the C library every program leans on: *glibc* (Debian,
Ubuntu, Fedora) and *musl* (Alpine, common in containers). Hence `manylinux` and `musllinux`.
"""

block:
  type Row = object
    platform, needs, size: string
  let rows = wheels.mapIt(Row(platform: it["platform"].getStr, needs: it["needs"].getStr,
                              size: it["bytes"].getInt.mb))
  let t = tabella(rows, rownameCol = "platform"):
    tabHeader "The wheels", "one run of the workflow; each was installed and drew the corpus"
    optCssTheme()
  nbTable t

nbText: &"""
The workflow (`.github/workflows/wheels.yml`) uses
[cibuildwheel](https://cibuildwheel.pypa.io), which builds each wheel, installs it in a clean
Python and runs the tests there: with the oldest Python the package supports (3.10) and the
newest (3.15). The Linux containers have no Node, so Pele draws its answers before they start, and
the test inside compares with those.

## A pixel on Apple silicon

Here is one of the {before["different"].getInt} cases, from diagrammari's corpus. Pele makes it 800
pixels wide; nimaki on a Mac with an Apple chip made it 801.
"""

nbMermaid """
gantt
  title g
  dateFormat YYYY-MM-DD
  a : 2026-01-01, 3d
""", "Pele's width is 800."

nbText: """
A computer keeps a number like 0.1 in 64 bits, so most results are rounded to the nearest number
that fits. In `a * b + c` JavaScript rounds twice, after the product and after the sum. Processors
also have an instruction that does both and rounds once, the *fused multiply-add*. It is faster and
closer to the true result, and it is not the same number:
"""

nbCode:
  proc fma(a, b, c: cdouble): cdouble {.importc, header: "<math.h>".}
  let (a, b, c) = (0.1, 10.0, -1.0)
  let product = a * b              # rounded here: exactly 1.0
  echo "rounded twice: ", product + c, ", up to a whole pixel: ", ceil(product + c)
  echo "rounded once:  ", fma(a, b, c), ", up to a whole pixel: ", ceil(fma(a, b, c))

nbText: """
The difference is in the seventeenth digit, but a gantt rounds its width **up**, and up from a
hair above 800 is 801. Every arm64 processor has the instruction, and C compilers use it there
unless told not to. The plain x86-64 that CI compiles for does not have it, so CI could not see it.
"""

nbNote """
`src/nimaki/jsmath.nim` now passes `-ffp-contract=off` to the C compiler, which keeps the two
roundings. It is written in the code, not in a tool's command, so a Nim program that requires
nimaki gets it too. The porting guide has a note, *Fused multiply-add*.
""", nkNim, "In the port"

nbText: """
## What else the other platforms found

- **`tools/setup.sh` on Apple silicon** fetched Nim for Intel, whose libraries an arm64 Python
  cannot load. It now fetches the arm64 one.
- **`reference/fetch.sh` with macOS's own bash**, an old 3.2, read nothing from the pin.
- **The library on macOS** carried the path of the folder it was built in. It has a name now.
- **The library on Windows** needed DLLs of MinGW, the C compiler Nim uses there. They are inside it now.
"""

nbText: """
## A guest in another program

A library runs inside its host, so what would end a Nim program ends the host too. A review of
this step, trying to break the package, found three ways it did:

- **Ctrl-C ended Python.** Nim installs its own handlers for signals (the messages a system sends
  a program, such as *interrupt*) when it starts. After `import nimaki`, Ctrl-C closed a notebook's
  Python, where it should raise `KeyboardInterrupt`. The library is now built with
  `-d:noSignalHandler`.
- **A bug in nimaki crashed Python.** Nim has two kinds of exception: those a program is expected
  to catch, and *defects*, such as an index out of range, which mean a bug. The C ABI caught only
  the first kind. It now answers a defect too, with the code `internal`.
- **Threads could crash it, now and then.** Nim keeps, for each thread, a list of objects that may
  point at each other in a circle, to free them later. nimaki's globals are shared, so one thread
  could free an object still on another's list. One pie drawn from eight threads, the old test,
  never showed it; the corpus drawn five times over from four threads did, in most runs. Each
  thread now empties its list before the next one may draw.

The review also found three small bugs of the port, in texts that no corpus holds. Each gives
Pele's answer now:

- a railroad title that is a single quote mark, which raised such a defect;
- the model of a C4 boundary inside another with the same name, which went round and round until
  the memory for calls ran out, a crash that no library can answer;
- the name of a sequence diagram's `link`, cut in bytes where Pele counts UTF-16 units, which gave
  text Python could not read.

And `parse` has a limit now: a model writes each level of nested blocks with all it holds, so
fifteen kilobytes of text could ask for gigabytes of memory.
"""

nbNote &"""
- The wheels of the table: {cases.thousands} cases each, identical to Pele in Node 22 on the same
  machine ([the run]({data["run"].getStr}), on the fork), and the package's tests: options, errors,
  links, models, threads, Ctrl-C.
- Half-typed text, as an editor sends it: each case of the corpus cut at six random places,
  {data["halfTyped"]["texts"].getInt.thousands} texts, {data["halfTyped"]["different"].getInt} different from Pele (once, on
  a Mac, with a script that is not kept).
- That the comparison can fail: with one byte of Pele's answers changed, it does.
- On every pull request that changes code, the *checks* job runs the package's tests on Linux; one
  that touches the port or the package also builds every wheel.
""", nkDone, "Checked"

nbNote """
- Windows on arm64 and 32-bit systems have no wheel: Nim has no nightly for the first.
- Attaching the wheels to a release has not run: it needs a release.
- Icons and math are not offered, as in the C ABI.
""", nkWarning, "Not done"

nbNote """
- **PyPI?** With the package there, `pip install nimaki` would work. On 16 December 2026 the name
  was free. It needs an account of yours, and PyPI can then trust the workflow with no password
  kept in the repository.
  *Pietro's answer, 22 December 2026: yes, he will publish it on PyPI. Each release now does it,
  by trusted publishing (`.github/workflows/wheels.yml`, [decision 0024](../../decisions/#0024-a-python-package-over-the-c-abi)).*
- **Decision 0024** is *proposed*: is this the package you want, and do releases carry its wheels?
  *Pietro's answer, 22 December 2026: yes; the pull request is merged and the decision is
  accepted, with one addition: the Python API is low level and may change before 1.0, since
  diagrammari will be the opinionated package for Python.*
- **Claims from a fork**: is a step that arrives with its work fine, or should the claim come first,
  as a pull request you merge?
""", nkQuestion, "For Pietro"

nbText: &"""
## What this changes for the port

- A change to `src/` is now compared with Pele on five machines, in a workflow of its own beside
  the checks.
- diagrammari's Python package can depend on this one instead of carrying a library and its
  `ctypes` code ([A proposal for diagrammari](../a-proposal-for-diagrammari/)).
- An option added to the C ABI needs its argument in `render`: a test compares the two lists.

## Sources

- The package: [`python/`](https://github.com/pietroppeter/nimaki/tree/main/python); the workflow:
  [`wheels.yml`](https://github.com/pietroppeter/nimaki/blob/main/.github/workflows/wheels.yml);
  the decision: [0024](../../decisions/#0024-a-python-package-over-the-c-abi).
- Python's packaging guide on [platform tags](https://packaging.python.org/en/latest/specifications/platform-compatibility-tags/),
  and [ctypes](https://docs.python.org/3/library/ctypes.html).
- Clang's manual on [`-ffp-contract`](https://clang.llvm.org/docs/UsersManual.html#cmdoption-ffp-contract).
"""

nbSave
