# Changelog

Every release of nimaki, newest first. A version is `MAJOR.MINOR.PATCH` and its tag is
`vMAJOR.MINOR.PATCH`; how the numbers move, and what each release promises, is decision 0020
(*Versions and releases*, on the site's Decisions page). Each release says which Pele it draws as.

## 0.4.0 (22 December 2026)

The fixes of an adversarial review of 0.3.0 (the post *An adversarial review*, on the site's
devlog). The default drawings change in one case, where they now match Pele; there is a new
option, so the minor number moves (decision 0020).

**Draws as:** Pele 1.13.0 (commit `3a2f075`, 30 October 2026), which draws the diagram types of
Mermaid 12.1.0. Nim 2.2.4 or later; the JavaScript build of large diagrams needs Nim 2.2.14.

### New

- **`standalone`**, an option of `render` in Nim, Python, JavaScript and C: the colours are written
  in the drawing, so that programs that are not browsers can show it or turn it into a PNG
  (rsvg-convert, Inkscape, CairoSVG). Off unless asked for (decision 0025).
- **`render`, `parse`, `detectType`, `supports` and `modelJson` may be called from any thread** and
  from async handlers (decision 0026). They take turns. Before, such a program did not compile, or
  crashed.
- **A page, *Using nimaki***: every option, errors, the diagram as data, a PNG, threads.

### Fixed

- A diagram nested thousands of levels deep could crash the program in a thread, whose stack is
  small (railroad, sequence, state, class, block, and an `init` directive). Now it draws, or gives
  a `limit` error.
- `modelJson` gives an error (`ModelTooLarge`) for a model nested more than 1,000 levels deep.
- `\N` in a label breaks the line, as `\n` does and as in Pele: a label such as `C:\New` was
  drawn on one line.
- The line and column of an error after an entity code such as `#quot;` are Pele's.

## 0.3.0 (22 December 2026)

nimaki for Python: a package on PyPI with a wheel for each platform, and the fixes that building
it on every platform found. The drawings are those of 0.2.0 except on arm64, where they now match
Pele too; a new way in, so the minor number moves (decision 0020).

**Draws as:** Pele 1.13.0 (commit `3a2f075`, 30 October 2026), which draws the diagram types of
Mermaid 12.1.0. Nim 2.2.4 or later; the JavaScript build of large diagrams needs Nim 2.2.14.

### New

- **A Python package**, `nimaki`: `pip install nimaki` draws Mermaid from Python with no Nim and
  no Node, `render` and `parse` over the C ABI, with wheels for Linux (glibc and musl) and macOS
  on x86-64 and arm64, and Windows on x86-64, each checked against Pele on its own platform.
  Releases attach the wheels and publish them on PyPI (decision 0024). The Python API is low
  level and may change before 1.0. By Antonio ([@tmnd1991](https://github.com/tmnd1991)),
  pull request [#125](https://github.com/pietroppeter/nimaki/pull/125).

### Fixed

Found by Antonio while building the wheels on every platform (#125):

- On arm64, Apple silicon included, the C compiler fused `a * b + c` into one instruction that
  rounds once: 3 of 2,256 cases differed from Pele (a gantt one pixel wider). The C build now
  turns that off (`-ffp-contract=off`).
- The C library could crash its host when several threads drew, took over Ctrl-C, and let a bug
  end the host instead of giving an error; `nimaki_parse` could write gigabytes for deeply nested
  blocks and now gives a `limit` error.
- Three texts read otherwise than Pele: a railroad title of one quote mark, a C4 boundary inside
  one of the same id, a sequence diagram's `link` label.
- `tools/setup.sh` fetched the Intel Nim on Apple silicon; `reference/fetch.sh` did not work with
  macOS's own bash.

## 0.2.0 (15 November 2026)

Pele's browser side, Pele's models through every door, and a JavaScript build small enough for a
page: the release for diagrammari to start from. Pietro held it back until the JavaScript build was
smaller (15 November 2026); it now is. The drawings are the same as 0.1.0's; the API grows,
and the page's `nimaki` changes shape, so the minor number moves (decision 0020).

**Draws as:** Pele 1.13.0 (commit `3a2f075`, 30 October 2026), which draws the diagram types of
Mermaid 12.1.0. Nim 2.2.4 or later; the JavaScript build of large diagrams needs Nim 2.2.14.

### New

- **Pele's browser side**, in the JavaScript build: `mount(element, text, options)` puts a
  diagram in an element and keeps it fitted (drawn again when the element changes width or the
  fonts load, the last good drawing kept dimmed under an error), and `enableZoom` lets a reader
  enlarge and pan a drawing that was shrunk to fit (`src/nimaki/mount.nim`, `zoom.nim`,
  `window.nim`). Pele's own tests of both pass on the port.
- **The canvas measurer**: in a browser, the JavaScript build measures text with the page's own
  font through a canvas, as Pele does; everywhere else, with Pele's `metricsMeasurer` as before.
- **The page's `nimaki` is Pele's `pele`**: `render` (now throws `nimaki.PeleError`, as Pele's
  does, instead of returning `{ok: false}`), `parse` (Pele's model object), `mount`,
  `enableZoom`, `detectType`, `supports`, `registered`, `forgetTextWidths`, `metricsMeasurer`,
  and the lazy entry point's `load`, `renderAsync` and `mountAsync`, with every type already
  loaded.
- **Models as JSON**: `modelJson(parse(text))` of `nimaki/modeljson` gives a model in the shape of
  Pele's (a Map an object, a Set an array), and the C ABI has **`nimaki_parse`**, the same request
  as `nimaki_render`, answering `{"ok": true, "type", "mermaidType", "model"}`.
- **Pele's test suites**: 6,981 of 6,992 pass on the JavaScript build, none failed; 6 meet only a
  time bound of Pele's, 5 are known (`tools/peletests/known.txt`).
- **Every ported file is conformant** (decision 0014).
- **A smaller JavaScript build** (decision 0022): `tools/webbuild.nim` builds the files a page
  loads, with `-d:danger` and minified by the esbuild of Pele's lock file: `nimaki.js` with every
  type (698 KB compressed, from 1.4 MB), `nimaki-core.js` with none, and `nimaki-<type>.js` for
  each type. `-d:nimakiTypes=<types>` builds any set of types: flowchart, sequence, pie and
  timeline together are 243 KB compressed, Pele's bundle 277 KB.
- **Lazy loading**: builds on one page join under one `nimaki`, and `nimaki.load(type)` adds
  `nimaki-<type>.js` from the folder of the first script, as Pele's lazy entry point loads a type.
- `difftest --web` compares the minified files with Pele, loaded in Node as a page loads them.
- **Downloads**: the release carries the JavaScript files, each one and all of them in
  `nimaki-js-0.2.0.zip`, built from the tag and checked against Pele by a workflow (decision 0023).

### Changed

- A type a build does not draw raises Pele's `unsupported-diagram` (`Diagram type "x" is not
  supported yet.`), which replaces 0.1.0's `unsupported` code.
- The JavaScript build parses URLs with the browser's own `URL`, as Pele does; the C build keeps
  the port of ada's IDNA.
- `nimaki.render` in a page throws on an error, as Pele's `render` does. A page that compares
  the browser's drawing with one made at build time passes `measurer: nimaki.metricsMeasurer`,
  since the default in a browser is now the canvas.

### What it does not hold

- **`register`**: the types are chosen at compile time in Nim.
- **Icons and math through the C ABI**: Pele takes them as callbacks; the Nim API has them, the C
  ABI does not yet.

## 0.1.0 (15 November 2026)

The first release: every diagram type of Pele 1.13.0, ported to Nim and drawn byte for byte as
Pele draws it.

**Draws as:** Pele 1.13.0 (commit `3a2f075`, 30 October 2026), which draws the diagram types of
Mermaid 12.1.0. Nim 2.2.4 or later; the JavaScript build of large diagrams needs Nim 2.2.14.

### What it holds

- **All 33 diagram types of Pele**, from pie to agentflow. On the referee's 2,234 cases (Pele's
  corpus and compat inputs, 2,118, and diagrammari's Mermaid text, 116), nimaki's SVG is identical
  to Pele's run in Node, byte for byte, with the same text measurer, in both builds:
  - the **C build** (`nim c`), and
  - the **JavaScript build** (`nim js`), checked by `tools/difftest.nim --js`.
- **The fuzzer**: 120,500 mutated inputs over all 33 types and labels in the C build, and
  47,000 over 23 types in the JavaScript build, all identical to Pele.
- **Pele's own test suites** (6,992 tests) run on the JavaScript build: 6,949 pass. The rest are
  sorted, none failed: 25 call Pele's browser side, 12 meet only a time bound of Pele's (the
  JavaScript build is slower on stress tests), 1 tests the canvas measurer, 5 are known and
  explained in `tools/peletests/known.txt`.
- **The Nim API** (`import nimaki`): `render(text, options)`, `parse(text, options)`, which gives
  the model of a diagram, `render(model, options)`, `detectType`, `supports`, and `PeleError` with
  Pele's code, line, column and snippet. Models are in Pele's shape; on the corpus 1,745 of them
  are the same as Pele's `parse()` gives, 0 different (the other 373 inputs are errors in both).
- **The JavaScript entry point** `src/nimaki/web.nim`, for pages: `globalThis.nimaki.render`.
- **The C ABI** `src/nimaki/capi.nim` and `capi.h`, for other languages: `nimaki_render`,
  `nimaki_free`, `nimaki_pele_version` and the new `nimaki_version`, JSON in and JSON out, with
  the names diagrammari's runner of Pele uses. From Python it draws every case as Pele does.
- **The version in code**: `nimakiVersion`, `peleVersion`, `peleCommit` and `mermaidVersion`
  (`src/nimaki/version.nim`), exported by `nimaki`.
- **A nimble package**: `nimaki.nimble`, so that a project can `requires "nimaki == 0.1.0"`, or
  pin the tag with atlas. The renderer needs nitely's `regex` 0.27 and `unicodedb` 0.14, nothing
  else.

### What it does not hold

- **Pele's browser side**: `mount`, `enableZoom` and lazy loading. A page that needs them still
  loads Pele's own bundle. It is planned for a later release.
- **Pele's canvas measurer**: nimaki measures text with Pele's `metricsMeasurer` (font metrics
  tables, the measurer Pele uses in Node), not with a browser canvas.
- **Icons and math through the C ABI**: Pele takes them as callbacks; the Nim API has them, the C
  ABI does not yet.

### Known differences from Pele

Three, all at the edges of text, each explained in `docs/divergences.md` (on the site's Decisions
page): bytes that are not UTF-8 read as U+FFFD; a regular expression never stops inside an emoji;
a capture inside a repeated group keeps its last value. No case of the referee or the fuzzer
draws differently because of them.

### Good to know

- Every ported file is `conformant` (decision 0014), except `text/measurer.nim`, which ports only
  the metrics measurer and stays `draft`.
- nimaki's own `nim.cfg` picks Nim's faster hashes for the JavaScript build (decision 0017). A
  project that imports nimaki keeps its own configuration: it draws the same (all 2,234 cases were
  checked with Nim's default hashes for this release), but large diagrams are slower in its
  JavaScript build unless it adds `-d:nimStringHash2 -d:nimIntHash1`.
