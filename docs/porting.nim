## The porting guide, docs/porting/index.html: how Pele's TypeScript is written in Nim here.
## Every port step reads it first and adds to it what it learned. Kept up to date.
import nimib
import blocks

nbInit
nb.doc.filename = docsDir / "porting" / "index.html"
nb.usePage(section = "Porting guide", cadence = "kept up to date", title = "Porting guide · nimaki",
           homeHref = "../", description = "How Pele's TypeScript is translated to Nim: ground rules, the idiom map, and the traps.")

nbTitle "Porting guide · kept up to date", "The porting guide", """
How a TypeScript file of Pele becomes a Nim file here. Read it whole before porting anything:
the port is done by many sessions, and it only stays one program if they all translate the same
thing the same way. When a step finds a rule missing or wrong, it changes this page in the same
pull request.
"""

nbToc

nbText: """
## Ground rules

1. **Translate, do not improve.** Same types, same functions, same fields in the same order, same
   control flow, same order of side effects
   ([decision 0002](../decisions/#0002-this-is-a-port-not-a-rewrite)). If the TypeScript does
   something odd, the Nim does the same odd thing, with a comment if it helps.
2. **One TypeScript file, one Nim file.** `src/diagrams/pie/parser.ts` is
   `src/nimaki/diagrams/pie/parser.nim`; `src/svg/builder.ts` is `src/nimaki/svg/builder.nim`.
   A file directly in Pele's `src/` (`core.ts`, `detect.ts`) is `src/nimaki/core.nim`.
3. **Say what you ported.** The file starts with its origin and its state. The port map and the
   licence notice both read these lines
   ([decision 0007](../decisions/#0007-ported-files-name-their-origin-and-the-port-is-mit-like-pele)):

   ```nim
   ## port-of: src/diagrams/pie/parser.ts
   ## port-status: draft
   ```

   A Nim file that ports only part of a TypeScript file says `## port-part-of:` instead.
4. **Names.** Types, functions, fields and variables keep their name (TypeScript is already
   camelCase). A name that is a Nim keyword (`type`, `end`, `from`, `method`, `object`...) takes
   the nearest plain word, listed in the table of names below so that everyone picks the same.
5. **Comments come along.** They are part of the program we are porting; Pele comments only the
   non-obvious, so each one matters.
6. **Only the standard library** in `src/`. A new dependency needs a decision record.
7. **Draft, then conformant.** `draft` when translated, `conformant` when difftest and the fuzzer
   agree on its part and Pele's tests that reach it pass on the port
   ([decision 0014](../decisions/#0014-tests-and-fuzzing-make-a-file-conformant-without-a-second-reading));
   `verified`, a second reading against the TypeScript, is no longer required.
8. **Check, then claim.** A part is `done` on the [coverage map](../coverage/) only when
   `nim r tools/difftest.nim <type>` reports every case identical.
9. **It also compiles to JavaScript.** `nim js` must build the same renderer, and
   `nim r tools/difftest.nim --js` must find it identical too
   ([decision 0013](../decisions/#0013-nimaki-also-builds-with-nim-js)). A few ways of writing
   Nim break there and nowhere else; the traps below say which.

## The traps we already know of

These come from a first reading of Pele (12 November 2026). Each port step that meets one turns
it into a rule in the idiom map.
"""

nbNote """
JavaScript strings are UTF-16: `text.length`, `charCodeAt(i)`, `slice` and the text measurer
count 16-bit code units. Nim strings are bytes (UTF-8). Pele calls `charCodeAt` or
`codePointAt` about 640 times. A width that counts characters differently is a different SVG.
Settled by [decision 0011](../decisions/#0011-strings-stay-utf-8-javascript-s-utf-16-is-counted-only-where-it-shows):
strings stay UTF-8 and indexes are bytes; `utf16Len`, `codeUnits` and `codePointAt` of
`src/nimaki/js.nim` count and read UTF-16 where it shows (a limit, the measurer, an error
column). A test on a character a regular expression makes (`\s`, `[^\n\r]`) reads a whole code
point when the character can be outside ASCII.
""", nkNim, "Strings are UTF-16"

nbNote """
Every number Pele writes into SVG goes through one formatter (`num()` in `src/svg/builder.ts`:
round to 2 decimals). Below it is JavaScript's own number-to-string conversion (shortest
round-trip, `1e21` and beyond in exponent form, `-0` printed as `0`). Nim's `$` for floats is
not the same. Port `num()` once, with JavaScript's conversion, and test it against Node on
many numbers before any renderer uses it. Done in the core step: `jsString`, `toFixed` and
`jsRound` (`src/nimaki/js.nim`) agree with Node on about 4,000 seeded numbers, checked on
every run of `tests/test_js.nim`; `num()` is in `src/nimaki/svg/builder.nim`.
""", nkNim, "Numbers are JavaScript numbers"

nbNote """
Pele's source has about 500 regular expression literals (344 distinct ones, listed in
`corpus/regexes.json`). The port writes them as Pele does, through `src/nimaki/jsregex.nim` on
nitely's pure Nim `regex` package
([decision 0016](../decisions/#0016-regular-expressions-as-pele-writes-them-on-nim-regex)):
`const RE_TITLE = jsre"/title([\t ][^\n\r]*|)/"`, then `RE_TITLE.exec(text)`,
`s.replace(re, "$1")`, `s.split(re)`. The wrapper translates each literal at compile time into
the package's syntax with JavaScript's meaning (`\s`, `\w`, `.`, `^` and `$` under `m`, the `i`
flag), and a pattern it cannot translate faithfully stops the build. What it cannot change:
JavaScript matches UTF-16 code units, so a `.` there can take half of an emoji, and here takes
it whole (`docs/divergences.md`). A pattern that holds `"` is written between triple quotes, as
`\"` ends a raw string. A regex applied to one character (`/\s/.test(c)`) stays a test on the
character. A hand-written scanner stays only where a regex cannot be faithful (a lone surrogate,
a count in UTF-16 units) or where it runs on every label of every drawing (`text/label.nim`,
`text/entities.nim`, `diagrams/common/fit.nim`, `svg/root.nim`: the engine compiled to JavaScript
costs microseconds a character), and says why in its comment. A pattern that is one class
repeated (`/\s+/y`) or plain text (`/</g`) is matched by the wrapper itself, without the engine.
""", nkNim, "Regular expressions"

nbNote """
Gantt reads the current time (`Date.now()`) and works in local time. The port takes `now`
from the options like Pele, and difftest fixes it and runs the oracle with `TZ=UTC`.
""", nkWarning, "Time"

nbNote """
JavaScript rounds a tie up, toward +∞; Nim away from zero. `Math.round(-2.5)` is `-2`,
`round(-2.5)` is `-3`. `(12.5).toFixed(0)` is `13`; `formatFloat(12.5, ffDecimal, 0)` is `12.`
(C's `printf`: a tie to the even digit, and the dot kept). Pie writes every percentage with
`toFixed`. Use our `jsRound` and `toFixed`, never `round` or `formatFloat`, where Pele rounds.
""", nkWarning, "Rounding ties"

nbNote """
V8 computes `Math.sin`, `cos`, `atan2`, `pow`, `log10` with its own port of fdlibm and `hypot`
with its own algorithm; Nim calls the C library. On 100,000 seeded inputs they differ in the
last bit 0.6% (`log10`) to 40% (`hypot`) of the time, and never after `num()`'s rounding, but a
bit can still flip a comparison in a layout. Call them through one module of ours (`jsmath`), so
a port of V8's versions can replace Nim's in one place when difftest finds a case. `sqrt` is exact
in both. Venn's layout, which iterates, found the cases: since then the C build computes `hypot`
as V8 does, and `sin`, `cos`, `acos`, `atan`, `atan2` with a port of V8's fdlibm (`fdlibm.nim`),
identical to Node on 200,000 inputs.
""", nkWarning, "Math functions"

nbNote """
JavaScript rounds after the multiplication and again after the sum in `a * b + c`. On arm64 a C
compiler may fuse the two into one instruction that rounds once, so the last bit differs and a
`ceil` makes it a pixel. `jsmath.nim` turns that off for the whole C build (`-ffp-contract=off`);
a program that overrides the C compiler's flags must keep it
([A wheel for Python](../devlog/a-wheel-for-python/)).
""", nkWarning, "Fused multiply-add"

nbNote """
`Math.max` and `Math.min` return NaN when any argument is NaN; Nim's `max` and `min` do not.
Pele's layout uses NaN for *unknown* (`hint`, `key`). Use `jsMax`/`jsMin` where NaN can reach.
""", nkWarning, "NaN"

nbNote """
A JavaScript `RangeError` (stack overflow from deep nesting) is caught by `render()` and reported
as a `limit` error. In Nim deep recursion crashes the process. Where Pele recurses on the input's
nesting, the port counts depth and raises the same `limit` error. Any other `RangeError` Pele can
throw (`String.fromCodePoint` of a bad code) is a `JsRangeError` of `errors.nim`, which `render()`
turns into the same `limit` error.
""", nkWarning, "Deep nesting"

nbNote """
Nim compares identifiers without case and underscores, except their first letter: `BOLD` and
`Bold` are one name, and so are `metrics.BOLD` and `measurer.Bold`. Pele has both (the table of
bold widths and `Style.Bold`). The core named the style bits `Bold`, `Italic`, `Mono`... (Pele's
`Style` members) and gave the other the module's name or a suffix (`BOLD_ATTR`).
""", nkWarning, "Two names that are one"

nbNote """
A closure that uses a `var` parameter (a `seq` passed by reference) does not compile in Nim.
Pele's local helpers often change the arrays of the function around them (`commit()` in
`label.ts`'s `wrap`): write them as a `template`, which pastes the code in place.
""", nkWarning, "Local helpers that change their surroundings"

nbNote """
Four ways of writing Nim compile to C but not to JavaScript (Nim 2.2), and the JavaScript build
is checked in CI. An address chosen by an `if` expression, `let p = if down: addr g.a else: addr
g.b`, loses its field in JavaScript: use `choose(down, g.a, g.b)` of `layout/layered.nim`, or an
`if` statement. A `ref` cast to `int` (`cast[int](node)`, a key by identity) is no number in
JavaScript: key the `Table` by the `ref` itself, with `proc hash(n: Node): Hash =
hash(cast[pointer](n))`, which is the address in C and an id in JavaScript. And an `if`
expression whose branch is a constant array made a `seq` (`if s.len > 0: s else: @DEFAULTS`)
loses that branch: assign it in an `if` statement. A `case` expression whose branch is one (`of 'a':
@KEYWORDS_A`) fails in JavaScript too: loop over one constant array instead, as the gantt lexer does. Last, a JavaScript number is a double: a product
of two 32-bit numbers can pass 2^53 and lose its low bits before Nim masks it (the JavaScript build
of Nim 2.2.4, which CI used until decision 0015, does). Multiply in 16-bit halves, as `imul` in
`diagrams/cynefin/boundaries.nim` does.
""", nkWarning, "Code that only C can run"

nbNote """
Some Nim runs in JavaScript, gives the same SVG, and is far slower, because a Nim string compiled
to JavaScript is an array of bytes, and copying it copies every byte, where a JavaScript string is
shared. Pele's stress tests (`nim r tools/peletests.nim`) found four cases on 14 November 2026. `for r
in s.runes` copies `s` at every byte it reads: use `codePoints(s)` of `js.nim`. A closure that
captures a long string copies it at each call: write the helper as a `template`. A label given to
each of thousands of pieces is thousands of copies: share it in a `ref object`
(`PacketLabel`, `SharedStyles`); not a `ref string`, which nim js gets wrong. And a `Table` keyed
by a long string hashes all of it at each lookup, where JavaScript caches a string's hash: key it
by something short. The step js-speed found more, the same day. A closure copies every parameter
it captures, a `seq` as much as a string, each time the closure is made: a helper inside a proc
called once a node, capturing a list of every edge, copied that list once a node (`fill` in
`layout/layered.nim` is a template now). `let src = lx.src` copies the field; read it through a
`template src: string = lx.src`. `return (a, b)` copies the tuple field by field through its type
information: in a function called once a character (`codePointAt`), set `result.a` and `result.b`
instead. `x = move y` still copies into an existing `x`, and `pop` copies what it removes: a stack
of long lists holds `ref object`s (`Statements` in `diagrams/block/parser.nim`). A list rebuilt
at each mention of a state, `a = a & b`, is `a.add b`, and the fields of a value about to be
dropped are handed over with `moveField` of `js.nim`. Hashing was slow too: Nim's default hashes
multiply 64-bit integers, which JavaScript does by hand, so `config.nims` picks murmur for strings
and the number itself for integers, in the JavaScript build only
([decision 0027](../decisions/#0027-fast-hashes-for-the-javascript-build-only)); a small dense set of
integers is still faster as a `seq` of marks (`inheritCrossedDirections` in
`layout/compound.nim`). And a JavaScript built-in beats its port: `jsString`, Number::toString,
calls the engine's `String(x)` in the JavaScript build. Even murmur is slow on a key looked up
millions of times, as Nim's JavaScript copies the string to hash it: such a table is keyed by
`StrKey` of `js.nim`, whose hash reads the bytes in place (the same number as murmur).
A `g` regex walked to its end (`matches`, `match`, `replace`) with capture groups takes time in
the square of the number of matches in the regex library, so `match`, which reads only the
whole text, gets a pattern without groups (`RE_TOKEN_TEXT` in `diagrams/gantt/dates.nim`); this
holds in the C build, since the JavaScript build matches with JavaScript's own `RegExp`
([decision 0019](../decisions/#0019-javascript-s-own-regexp-in-the-javascript-build)), which keeps
a converted copy of the text: never change a text in place while matching it. A value handed
back from a call is copied too: `result = f()`, a proc whose body ends in an expression, an
object built whole (`Rendered(svg: svg, ...)`), a field set from a call. A drawing or a source
of megabytes that passes through a few wrappers is copied at each one: hand it over with
`handOver(result, f())` of `js.nim`, set an object's fields one by one, and keep long texts out of
closures (`parseSource` in `core.nim`). A text that is only ever replaced, never changed in place,
can be shared that way (`preprocess`). `c in 0xD800 .. 0xDBFF` builds the range as an object at
each test: compare with `<=` in a loop over characters. Last, a compiler matter: Nim 2.2.4 appends a string to another with
`push.apply`, which overflows JavaScript's stack past about 100 KB; CI builds with 2.2.14
([decision 0015](../decisions/#0015-ci-builds-with-the-latest-nim-2-2-release)), which does not.
""", nkWarning, "Code that JavaScript runs slowly"

nbNote """
Pele's browser side (`mount.ts`, `zoom.ts`) works on values of the page: an element, its style,
an event, a host's options. The port keeps them as `JsObject` of `std/jsffi`, read with the
operators of `dom.nim`, each of which means what JavaScript means (`isFalse` is `=== false`,
`positive` is `> 0`, false for undefined), so that a test's fake element is read as Pele reads it.
Through jsffi, a method named after a JavaScript reserved word (`delete`) or after a proc in scope
(`refresh` inside `mountWith`) must be called by name: `obj.invoke("delete", key)`. An error
thrown by JavaScript is not Nim's, and `getCurrentException()` is nil for it: `caughtError()` gives
the value as it was thrown, and `jsThrow` throws it again unchanged. And no backticks in an
`importjs` pattern: Nim reads them itself.
""", nkNim, "The browser side: JavaScript values"

nbNote """
The older types (timeline, journey, flowchart, sequence...) are read by hand-written loops that
port Jison's compiled rules: `src.charCodeAt(p)`, then `p++`. With byte offsets, read the
character with `codeAt(src, p)` of `common/scan.nim` (a code point, -1 past the end) and step
with `sizeAt(src, p)` wherever the character tested can be outside ASCII (`isSpace`). A loop
that only looks for ASCII (a colon, `#`, a line break) can step byte by byte: no byte of a longer
character is ASCII. A `text.substring(n)` that drops a keyword and the `\s` after it drops
characters, not bytes (`substringFrom` of `js.nim`).
""", nkNim, "Hand-written lexers"

nbText: """
## The idiom map

One row per TypeScript idiom, with the one Nim translation everyone uses. The core and pie
filled it in; later steps add to it. The post
[What two ports teach](../devlog/what-two-ports-teach/) shows the look-alikes among them running,
and counts how often Pele uses each.

| TypeScript | Nim |
| --- | --- |
| `interface X { a: number; b?: string }` | `object` with `a: float` and `b: Option[string]`, or a default value when Pele treats missing and empty alike |
| `number` | `float` (JavaScript has only doubles); `int` only where the TypeScript does integer-only work and the result is the same |
| `readonly T[]`, `T[]` | `seq[T]` |
| `Map<K, V>` (insertion order) | `OrderedTable[K, V]` |
| `Set<T>` (insertion order) | `OrderedSet[T]` |
| `undefined` / `null` | `Option[T]`, or `nil` for `ref` types |
| `throw new PeleError(msg, code)` | `raise newPeleError(msg, code)` |
| `Math.round(x)` | `jsRound(x)`: `floor(x)`, plus one when `x - floor(x) >= 0.5` |
| `x.toFixed(n)` | `toFixed(x, n)` of ours (exact decimal value, ties up) |
| `` `${x}` ``, `String(x)` for a number | `jsString(x)` of ours (ECMAScript Number::toString) |
| `Math.sin` and the other libm calls | `jsmath.sin`... |
| `Math.max(a, b)` where NaN can occur | `jsMax(a, b)` |
| `Int32Array`, `Float64Array`, `Uint8Array` | `seq[int32]`, `seq[float]`, `seq[uint8]` |
| `Math.imul(a, b)`, `x >>> 0` | `uint32` arithmetic (wraps) |
| `x | 0`, `x ^ y`, `x >>> n` on a float (ToInt32 first) | ECMAScript ToInt32 (drop the fraction, wrap modulo 2^32; NaN and infinity give 0), then casts between `int32` and `uint32`, as in `cynefin/boundaries.nim` |
| `list.sort((a, b) => ...)` | `algorithm.sort` with the same comparator: both are stable |
| `withPalette(p, () => ...)` (a module global set for a call) | set the global, `try` the call, restore it in `finally` |
| a sticky regex `re.lastIndex = p; re.test(s) ? re.lastIndex : -1` | `re.matchEnd(s, p)`: the end of the match, or -1 |
| `re.lastIndex = p; m = re.exec(s)` with `g` or `y` | `let m = re.exec(s, p)`: `m.found`, `m.index`, `m.stop` (the next `lastIndex`), `m[1]`, `m.has(1)` |
| a `RegExp` built at run time, `new RegExp(source, flags)` | `newRegExp(source, flags)`; one built from constants is `jsre(source, flags)`, translated at compile time |
| `s.replace(re, (m, a) => ...)` | `s.replace(re, proc (m: JsMatch): string = ...)`, or the template `s.replaceWith(re, m): expr` where a `func` must stay a `func` |
| `s.replace(re, "$1")`, `s.split(re)`, `s.match(re)` | the same calls on a `jsre` (`$1`, `$&` and `$$` as in JavaScript) |
| `s.length` that is compared or printed | `utf16Len(s)` |
| `for (...) s.charCodeAt(i)` over a whole string | `for c in codeUnits(s)` |
| `s.trim()`, `trimStart()`, `trimEnd()` | `jsTrim`, `jsTrimStart`, `jsTrimEnd` (JavaScript's whitespace, wider than Nim's) |
| a string that may be `undefined` and is never `""` when set | `string`, with `""` for undefined (say so in a comment on the field) |
| a number option `options.padding ?? 8` | `Option[float]`: `options.padding.get(8)` |
| a `YamlValue` or `Config` (front matter, `%%{init}%%`) | `YamlValue` of `util/yaml.nim`: `nil` is undefined, kind `yNull` is null; `v["key"]` is nil when `v` is not a record |
| a `Diagram<Model>` | `Diagram` of `types.nim`, with the model as a `ref object of RootObj` |
| `Math.sin(x)` | `sin(x)` of `jsmath` (`import ../../jsmath`, and `from std/math import PI, ceil`) |
| `` `${n}` `` in an attribute | `jsString(n)`; but a coordinate goes through `num(n)` as in Pele |
| `Number(s)` of any text (a score, a value as written) | `jsToNumber(s)` (whitespace, `""` is 0, `Infinity`, `0x`; NaN otherwise); `jsNumber` only for what a lexer already checked |
| `names.sort()` with no comparator, `a < b` on strings | `sort(names, jsCompare)`: UTF-16 code unit order |
| `s.substring(n)` that drops a keyword and its space | `substringFrom(s, n)`: counts UTF-16 code units, not bytes |
| `src.charCodeAt(p)` in a lexer, then `p++` | `codeAt(src, p)`, then `p += sizeAt(src, p)` (`common/scan.nim`) |
| `for (const m of s.matchAll(re))`, a loop over `re.exec(s)` with `g` | `for m in re.matches(s)` |
| `lastIndex - 1` after a match of one character | `m.index`: offsets are bytes, and the character can be longer than one |
| a value that is a number or `undefined` (`seriesOf`) | an `int` with a named sentinel (`NO_SERIES = -1`) when no real value can be negative |
| a local arrow function that reads a `let` changed later (`eventTextW`) | a `template`, so it reads the current value |
| `a.rank - b.rank \|\| a.seq - b.seq` in a comparator | `(a.rank - b.rank).orElse(a.seq - b.seq)` (`orElse` of `layout/layered.nim`) |
| an inner function that changes an array its outer function was given as `var` | `let p = addr param`, then `template param: untyped = p[]`: a closure cannot capture a `var` parameter |
| `r[0]` that may read past the end (`undefined`, then NaN in arithmetic) | `if r.len > 0: r[0] else: NaN`; Nim stops where JavaScript reads `undefined` |
| `Object.is(a, b)` | equal, except that NaN is the same as NaN and 0 is not the same as -0 (`isSame` in `compound.nim`) |
| a field that is an array or `undefined`, read only for its items | an empty `seq`; a flag (`hasGroups`) where empty and undefined differ |
| `JSON.parse(text)` | `jsonParse(text)` of `js.nim` (strict, as JavaScript is; raises `JsSyntaxError`), never `std/json`'s `parseJson`, which accepts comments, trailing commas and `01` |
| `s.toLowerCase()` compared with a list of words | `unicode.toLower(s)`: JavaScript lowers more than ASCII (the Kelvin sign is `k`) |
| a value that is a string, a list or a nested list (`SeqItem` of sequence) | a variant `ref object` with one branch per shape, walked with an explicit stack |
| `x.toPrecision(p)`, `x.toExponential(d)`, `parseFloat(s)` | `toPrecision`, `toExponential`, `jsParseFloat` of `js.nim` (exact decimal, ties up; `jsParseFloat` reads the longest number at the start) |
| a token matcher that keeps state between calls (`unclosed` in `accDescr.ts`, a run of digits in radar) | a `scanner: proc (): Scanner` on the `TokenType`: the tokenizer makes the matcher once per text, so the state starts fresh |
| an arrow function made in a loop, keeping that turn's values | a closure returned by a proc of its own (`columnMap` in `treeview/box_drawing.nim`): closures made in a Nim loop share the loop's variables |
| an index into a string that enters arithmetic (a column, a depth) | UTF-16 code units: `utf16Len(s, 0, at)` from bytes, `unitOffset(s, first, units)` back to bytes |
| `{ ...a, x: 1 }`, a copy with a field changed | for an `object`, `var b = a; b.x = 1` or the constructor with every field; for a `ref object`, `result = T(); result[] = a[]`, then the field (`renamed` in `eventmodeling/parser.nim`): `var b = a` only shares a `ref` |
| `a === b` on two objects | `a == b` on two `ref`s: both compare identity. On an `object` (a value), Nim's `==` compares the fields |
| `Math.floor(a / b)`, `a % b` | `floor(a / b)` on floats, and `a mod b` (the sign of `a`, as `%`); never `div`, which cuts toward zero (`-7 div 2` is `-3`, `Math.floor(-7 / 2)` is `-4`) |
| `class X { ... }` with methods | a `ref object` and procs that take it first; a `private` field stays a field |

## Names

Names changed because they clash with Nim (filled in as they are met).

| TypeScript | Nim |
| --- | --- |
| `type` | `kind` (`diagramType` where the type of a diagram is meant) |
| `src/diagrams/common/fit-width.ts` | `fit_width.nim` (a module name has no `-`) |
| `boxDrawing.ts`, `accDescr.ts` | `box_drawing.nim`, `acc_descr.nim` (a module named `accDescr` would clash with its proc `accDescr`) |
| `end` | `stop` |
| `from` | `start` or `first` |
| `out` | `output` |
| `open` (a local) | `opening` |
| `Style.Bold` and its siblings | `Bold`, `Italic`, `Mono`, `Sub`, `Sup`, `Underline` (`int` bits) |
| `const enum T` of a parser | `T_name` constants (`T_newline`) |
| `T.END` beside `T.end` (style insensitivity makes them one name) | `T_STOP` for `T.END`; `T_end` stays the `end` keyword |
| `KIND` beside `Kind` | `kinds` (only the first letter of a Nim name is case sensitive) |
| `reach.of(node, side)` | `reachOf` (`of` is a keyword) |
| `LinkInfo` of `flowchart/types.ts` | `FlowLinkInfo` (the core's `LinkInfo` is a link in the SVG) |
| `const enum LINETYPE`, `PLACEMENT` of sequence | `LINETYPE_SOLID`, `PLACEMENT_OVER`... (`NO_TYPE` = -1 for an undefined `type`) |
| a message's `from` (sequence) | `start` |
"""

nbSave
