---
title: A Python package over the C ABI
status: proposed
date: 2026-12-16
---

## Context

Python could already call nimaki through its C ABI (`src/nimaki/capi.nim`), if the person calling
it built the library and wrote the `ctypes` code. diagrammari's proposal counts on that door for
its Python package. A package that `pip` installs needs three choices: how Python reaches the
library, which platforms get a built file (a *wheel*), and where the wheels are found.

## Decision

1. **`python/` holds a package named `nimaki`**, one module of `ctypes` over the C ABI, with no
   dependencies. What the C ABI does not offer (icons, math) the package does not offer either: a
   new door opens in `capi.nim` first.
2. **One wheel per platform, for every Python 3** (`py3-none-<platform>`). The library does not
   use Python's own C interface, so it does not care which Python loads it.
3. **The platforms**: Linux with glibc and with musl (Alpine), and macOS, on x86-64 and arm64;
   Windows on x86-64. `.github/workflows/wheels.yml` builds them with cibuildwheel.
4. **A wheel must draw as Pele on its own platform** (decision 0004): each one is installed and
   draws the whole corpus before it is kept.
5. **The version is nimaki's**, read from `nimaki.nimble` (decision 0020).
6. **A release carries the wheels**, attached by the workflow, as decision 0023 does for the
   JavaScript files. Publishing on PyPI waits for Pietro: the name there would be his.

## Consequences

- `pip install` works from a file of a release, with no Nim and no compiler.
- A change to the port is checked on five machines, not only on Linux x86-64.
- There is no source package: building from source needs the repository and `tools/setup.sh`.
- An option added to the C ABI must be added to `render` in Python; a test fails until it is.
