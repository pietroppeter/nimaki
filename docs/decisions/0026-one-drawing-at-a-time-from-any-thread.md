---
title: One drawing at a time, from any thread
status: accepted
date: 2026-12-22
---

## Context

nimaki keeps some state in globals, as Pele does: the diagram types, the compiled regular
expressions, the palette of the drawing being made. So Nim's compiler refused `render` in a thread
and in an async handler (*not GC-safe*), and a program that silenced the compiler crashed. The C
ABI had a lock of its own; Nim programs had none.

A lock alone did not stop the crashes. Under ORC each thread has its own list of objects to check
for cycles, and with Nim's own allocator each thread has its own heap: a cache filled by a thread
that has ended points to memory that is gone.

Three ways were possible: state of its own for each thread, so that threads draw at the same time;
one thread that draws for all; or one lock, with care for the two things above.

## Decision

1. **Each public call takes one lock** (`src/nimaki/turns.nim`): `render`, `parse`, `detectType`,
   `supports`, `modelJson`. The lock is reentrant, because an icon or math callback may draw.
2. **A thread leaves nothing behind**: it empties its cycle list before it lets go of the lock, and
   empties nimaki's caches when it ends.
3. **Only then are the calls declared `gcsafe`.** A new global that is filled while drawing must
   have its `onThreadEnd` line; `tests/test_threads.nim` is where to try it.
4. The older `--mm:refc` is left as it was: there the compiler still refuses.

## Consequences

- Threads take turns; they do not draw faster together. A drawing takes well under a millisecond on
  average, so a server is rarely held up by it. State for each thread would touch hundreds of ported
  constants, and would leave the port further from Pele's files.
- Emptying the cycle list looks at the program's own pending objects too. A program that keeps
  hundreds of thousands of objects in cycles, and touches them between drawings, pays for that at each
  drawing (measured: 4 ms with 200,000 objects). `--threads:off` avoids it.
- A library called from threads that Nim did not start needs `-d:useMalloc`, as the C ABI is built.
