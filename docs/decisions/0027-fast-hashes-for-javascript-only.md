---
title: Fast hashes for the JavaScript build only
status: accepted
date: 2026-12-28
---

## Context

Decision 0017 put `define:nimStringHash2` and `define:nimIntHash1` in `nim.cfg`, for every
build, because Nim 2.2 reads `nim.cfg` before it knows the backend. Two things since then:

- Nim reads the `nim.cfg` and `config.nims` of every folder above the file it compiles. A
  program kept inside this repository that is not nimaki, such as the timing program of the
  posts on Nimaid, got nimaki's hashes too, and was slower with them (post *Nimaid 0.6.2, timed
  again*, correction of 27 December 2026).
- Pietro asked on 28 December 2026 that the defines apply to the JavaScript build only.

`config.nims` cannot test `defined(js)` either: it is false there, for the same reason. But it
can read the command line: `getCommand()` is `js` for `nim js`, and `paramStr` gives the options,
among them `-b:js` or `--backend:js` for `nim r` and `nim c`.

## Decision

`config.nims` defines `nimStringHash2` and `nimIntHash1` when the command builds JavaScript
(`nim js`, or a `-b:js` / `--backend:js` option before the file). `nim.cfg` no longer defines
them. The C build uses Nim's default hashes.

## Consequences

- The C build hashes as any Nim program does. Timed on the corpus, it is as fast as with murmur
  (post *Fast hashes for JavaScript only*), and the referee finds all 2,234 cases identical.
- The JavaScript build keeps the fast hashes, and also draws all 2,234 cases identically.
- The two builds no longer iterate a plain `Table` in the same order. Nothing drawn may depend
  on that order anyway (decision 0017): Pele's `Map` and `Set` are `OrderedTable` and
  `OrderedSet`. `StrKey` (`js.nim`) still hashes as murmur in JavaScript and as `hash(string)` in
  C.
- As before, neither file reaches a program outside this repository: a project that depends on
  nimaki keeps its own configuration, and its JavaScript build is faster with
  `-d:nimStringHash2 -d:nimIntHash1`, which the page *Using nimaki* says.
- A JavaScript build started some other way (an option file, `--backend` set in a `.nims` of its
  own) is not seen, and gets the default hashes: the same drawings, a little more slowly.
