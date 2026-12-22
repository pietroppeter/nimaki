## devlog: 22 Dec 2026 C | An adversarial review | Pietro asked for a review of nimaki that tries to break it. The drawings held; the things around them did not all hold. What the review found, what was wrong in the review itself, and everything that changed.
## kind: tooling
import std/[json, options, strformat, strutils]
import nimib
import ../blocks, ../pele
import nimaki

nbInit
nb.usePost()

let
  here = docsDir / "devlog" / "data" / "an_adversarial_review"
  data = parseFile(here / "review.json")
  speed = parseFile(here / "speed.json")
proc n(keys: varargs[string]): string = insertSep($data{keys}.getInt, ',')
proc ms(when1, engine: string): string = formatFloat(speed[when1][engine].getFloat, ffDecimal, 1)

nbText: &"""
## The findings, first

An *adversarial* review is one where the reviewer plays against the program: the aim is to find
where it breaks, not to say whether it is nice. Pietro asked for one of nimaki 0.3.0, from
scratch, and then for all the easy or necessary fixes.

- **The drawings held.** {n("random_options", "cases")} drawings with random options and
  {n("changed_texts", "cases")} texts changed at random: Pele and nimaki drew the same, byte for byte.
- **What is around the drawings did not all hold.** Other programs than browsers showed the SVG
  black or empty; `render` could not be called from a thread; a text nested very deep could crash a
  program; some errors pointed at the wrong column.
- **All of these are fixed**, and the fixing found one more: a label with `C:\New` in it was
  drawn differently from Pele.
- **The review was wrong once**: it blamed the parsers for the crash. The parsers are fine. The
  crash came when Nim *freed* what they had read.
- **Nothing became slower**: the whole corpus takes {ms("after", "c")} ms in C, and took
  {ms("before", "c")} ms before.
"""

nbText: """
## Black boxes outside the browser

A drawing of Pele does not hold its colours. It asks the page for them: *your line colour, or dark
grey if you have none* ([Theming](../../theming/)). In a browser that is what makes one SVG work in
light and in dark. But an SVG is also a file that other programs read, to show it or to turn
it into a PNG, and most of them do not know how to ask. This is one flowchart in three of them:
"""

nbImage(url = "devlog/data/an_adversarial_review/viewers.png",
        caption = "One flowchart in rsvg-convert 2.58, Inkscape 1.2 and CairoSVG 2.9: as nimaki draws it for a page, and with standalone",
        alt = "Six pictures. On the left, before: black shapes in rsvg-convert, one empty box in Inkscape, nothing in CairoSVG. On the right, with standalone: the whole flowchart in all three")

nbText: """
Pele is made for web pages, so it needs nothing here. nimaki is also a Nim and a Python library, and
there "how do I get a PNG?" is the first question. So nimaki has its first option that Pele does
not have, `standalone`, off unless you ask for it:
"""

nbCode:
  let text = "flowchart LR\n  A[Mermaid text] --> B{nimaki}\n"
  let page = render(text).svg
  let alone = render(text, RenderOptions(standalone: some(true))).svg
  echo "for a page:  ", page.count("var(--"), " questions to the page"
  echo "standalone:  ", alone.count("var(--")

nbText: &"""
It works on the finished drawing: each question is replaced by the answer Pele gives when the page
has none. Text is never touched. The check: {n("standalone", "drawings")} drawings of the corpus,
each drawn both ways in Chromium, gave the same picture, pixel by pixel, {n("standalone", "same_pixels")} times.
The recipe for a PNG is on the new page [Using nimaki](../../using/), and the rule for such options
is [decision 0025](../../decisions/#0025-options-that-pele-does-not-have-off-unless-asked-for).

## Threads: a lock is not enough

A *thread* is a second line of work inside one program; a web server uses several. nimaki, like
Pele, keeps some things in *globals*, which every part of the program sees: the regular expressions
it has compiled, the colours of the drawing being made. JavaScript has one thread, so for Pele that
is no problem. In Nim the compiler saw the danger and refused: *`render` is not GC-safe*. A program that
told it to be quiet crashed.

The simple cure is a *lock*: a key that one thread holds while it draws, and the others wait. I
put one around every public call, and it still crashed. Two things that Nim keeps for each thread
were the reason:

1. **A list of things to check later.** Nim frees most memory at once, and keeps a list of objects that
   may point at each other in a circle, to look at later. One thread's list could hold nimaki's globals,
   and be read while another thread was drawing. Now a thread empties its list before it gives the
   key back.
2. **A heap of its own.** The *heap* is where a program's memory comes from, and in Nim each thread
   has one. nimaki keeps what it compiles, to be fast the next time. When the thread that compiled
   it ended, its heap was gone, and the next drawing used memory of nobody. Now a thread that has
   drawn empties nimaki's caches when it ends. Filling them again takes less than a millisecond.

Now this just works, and the page you are reading runs it:
"""

nbCode:
  var threads: array[4, Thread[int]]
  var sizes: array[4, int]

  proc work(i: int) {.thread.} =
    {.cast(gcsafe).}:   # for `sizes`, which is this page's; `render` needs no cast
      for round in 1 .. 50:
        sizes[i] = render("pie\n  \"a\" : " & $(i + 1) & "\n  \"b\" : 2\n").svg.len

  for i in 0 .. 3: createThread(threads[i], work, i)
  joinThreads(threads)
  echo "four threads, 200 drawings: ", sizes

nbText: """
The threads take turns, so four of them do not draw faster than one. A drawing takes well under a
millisecond on average, so few programs will notice. ThreadSanitizer, a tool that watches a running
program for two threads touching the same memory at once, found nothing in the new tests. The
choice, and what it costs, is
[decision 0026](../../decisions/#0026-one-drawing-at-a-time-from-any-thread).

## Nested too deep, and a mistake in the review

Mermaid texts can hold things inside things: a loop in a loop, a bracket in a bracket. With 20,000
brackets, nimaki crashed in a thread. The review said: *the parsers call themselves once for each
level, and use up the stack*. The *stack* is a small memory where a program notes which
function called which; a thread has little of it, and a program that fills it is stopped at once.

I went to fix the parsers and found nothing to fix: like Pele's, they keep their own list of open
brackets. A debugger showed the real place. When a diagram is done, Nim frees it, and to free a box it first
frees the box inside it, which first frees the box inside *that*... a function that calls itself 20,000
times, that nobody wrote: the compiler did.
"""

nbPipeline [("read, with a list", stDone), ("draw, with a list", stDone), ("free, by recursion", stBlocked)]

nbText: &"""
So the types that can nest as deep as their text now say how to free themselves, with a list too
(`src/nimaki/deep.nim`). {n("nesting", "inputs")} hostile texts were tried. Before,
{n("nesting", "crashed_at_512_kb")} of them crashed a program with 512 KB of stack; now none does, down to {n("nesting", "smallest_stack_kb_after")} KB.

## `C:\New`, a line break

While checking the fixes, a random text drew differently from Pele. In Mermaid, `\n` in a label is a
line break. Pele's pattern for it ignores the difference between small and capital letters, so `\N` is a
line break too, and in a Windows path such as `C:\New` the label breaks in the middle. nimaki
broke only at the small letter:
"""

nbMermaid "flowchart LR\n  A[Open C:\\New folder] --> B[Done]\n", "The label breaks at \\N: Pele's drawing, and now nimaki's"

nbText: &"""
Perhaps nobody wants that line break, but drawing the same as Pele is the promise
([decision 0003](../../decisions/#0003-pele-at-the-pin-is-the-specification-and-its-npm-package-is-the-oracle)).
None of the 2,118 texts of the corpus has a `\N`, which is why nobody saw it. The random test in CI (`tools/mutate.nim`) now
writes `\N` too, and entity codes.

## Errors that pointed beside the mistake

Mermaid lets you write a quote mark as `#quot;`. Before reading a text, Pele swaps each such code for a
placeholder made of unusual characters, and when there is an error it counts back to your text.
nimaki counted back too, but in bytes, where Pele counts characters; the placeholder's characters
take two or three bytes each. An error inside such a code was reported up to a few columns off:
{n("changed_texts", "positions_different")} of the {n("changed_texts", "cases")} changed texts. Now:
"""

nbCode:
  try: discard render("pie\n  \"a\" : 1\n  #quot;b : 2\n")
  except PeleError as error: echo error.msg

nbText: &"""
After the fixes, {n("after", "changed_texts")} new changed texts, {n("after", "case_and_backslash")} with letters switched
between small and capital, and {n("odd_characters")} with one odd character gave the same answer in both,
errors and their places included. (The `\N` came from the first of these groups, and was fixed before
the others ran.)

## Everything that changed

| What | Before | Now |
|---|---|---|
| SVG in other programs | black or empty | right, with `standalone` |
| Threads and async handlers | did not compile, or crashed | work, one drawing at a time |
| Texts nested thousands deep | could crash in a thread | a drawing, or an error |
| `modelJson` of such a text | could crash | an error past 1,000 levels |
| `\N` in a label | stayed in the text | a line break, as in Pele |
| Error after `#quot;` | some columns off | Pele's column |
| Gantt times | in UTC, said only in a decision | also on the page of [differences from Pele](../../decisions/#gantt-dates-are-in-utc) |
| Options, errors, `parse`, PNG | not explained | [Using nimaki](../../using/) |

All 2,234 comparisons with Pele are identical, in the C build and in the JavaScript build. The speed, in
milliseconds for the whole corpus, old and new versions one after the other on the same machine:

| Build | Before | Now |
|---|---|---|
| C | {ms("before", "c")} | {ms("after", "c")} |
| JavaScript | {ms("before", "js")} | {ms("after", "js")} |
| WebAssembly | {ms("before", "wasm")} | {ms("after", "wasm")} |
| Pele, which did not change | {ms("before", "pele")} | {ms("after", "pele")} |

The last line shows the noise: about two in a hundred. The other lines moved less than that.

## What did not change
"""

nbNote &"""
nimaki copies small habits of JavaScript: how it rounds, how it reads a loose date, how it writes
the name of a web site with accents. Pietro asked whether that is worth keeping. It is about
{n("without_javascript", "share_of_code")} in every hundred lines of the code. Without three of the pieces (V8's own sine and
cosine, its loose dates, the web site names) {n("without_javascript", "identical")} of {n("without_javascript", "cases")}
comparisons stay the same. But the corpus was not written to test those pieces, and without them each new
difference would need a person to say whether it matters. **The review's advice: keep it for
now**, since "the same bytes" is what lets a machine check everything on this page.
""", nkQuestion, "Is the JavaScript in nimaki worth keeping?"

nbNote """
nimaki draws the diagram types of Mermaid 12.1, as Pele 1.13 does. Mermaid 13 came out on 16
December 2026. nimaki follows Pele, so new types arrive here when they arrive there. Whether
nimaki should ever go ahead of Pele is Pietro's to decide, and nothing in this step decides it.
""", nkQuestion, "What does nimaki follow?"

nbText: """
Not checked: threads on Windows and macOS, `standalone` in other programs than the three above, and
diagrams that a real person nested thousands of levels deep, because nobody does.

## What this changes for the port

- A new option that Pele does not have is possible, off by default, on the finished drawing
  (decision 0025).
- A global that is filled while drawing needs its `onThreadEnd` line (decision 0026), and a type that nests as
  deep as its text needs a `=destroy` from `deep.nim`. Both rules are in [For coding agents](../../agents/).
- A reviewer's explanation is a guess until a tool has shown the place.

## Sources

- The code: `src/nimaki/standalone.nim`, `src/nimaki/turns.nim`, `src/nimaki/deep.nim`; the tests
  `tests/test_standalone.nim` and `tests/test_threads.nim`. The numbers of this page are in
  `docs/devlog/data/an_adversarial_review/`.
- Nim's memory management:
  [the manual page on ORC and ARC](https://nim-lang.org/docs/mm.html), and
  [on destructors](https://nim-lang.org/docs/destructors.html).
- [Pele's label code at the pin](https://github.com/obsidianmd/pele/blob/3a2f075ee0c3d914f0fad3545fc0f193693975ac/src/text/label.ts),
  where the pattern for line breaks ends in `gi`: every one, in any case.
- The [Mermaid 13.0.0 release](https://github.com/mermaid-js/mermaid/releases).
"""

nbSave
