---
title: Options that Pele does not have, off unless asked for
status: accepted
date: 2026-12-22
---

## Context

nimaki draws what Pele draws, byte for byte (decisions 0003, 0004). A drawing of Pele asks the
page for its colours, `var(--pele-line,#1f1f1f)`. That is right in a browser, and it is unreadable
for many other programs: rsvg-convert paints the drawing black, Inkscape and CairoSVG show little
or nothing. The review of 0.3.0 found that this is the first thing a Nim or Python program meets when
it wants a PNG. Pele has no option for it, and is made for web pages, where it needs none.

## Decision

1. **nimaki may have an option that Pele does not have**, when a program outside the browser needs
   it. It is off unless asked for, so the default drawing stays identical to Pele's.
2. **Such an option changes the finished drawing**, in a module of its own that is not a port, and
   not the ported files.
3. **The first is `standalone`** (`src/nimaki/standalone.nim`): each variable is replaced by the
   value it has when the page sets none, and the drawing has a fixed size (`responsive` is off
   unless asked for). In a browser the picture is the same, pixel by pixel.
4. **An option has the same name in every door**: Nim, the C ABI, Python (in snake case) and
   JavaScript.

## Consequences

- difftest compares the default drawings, as before. An option of nimaki's own has its own test:
  `tests/test_standalone.nim` runs it on every drawing of the corpus.
- If a later Pele has an option of the same name, Pele's meaning wins (decision 0003).
- The page *Using nimaki* marks the options that are nimaki's own.
