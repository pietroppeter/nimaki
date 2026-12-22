---
title: A Python package over the C ABI
status: accepted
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
   JavaScript files, **and puts them on PyPI** as `nimaki`, under Pietro's account. The workflow
   publishes with PyPI's *trusted publishing*: PyPI trusts this repository's `wheels.yml`, in the
   GitHub environment `pypi`, so no password or token is kept anywhere.
7. **The Python API is low level and may change before 1.0**: `render` and `parse`, as the C
   ABI gives them. The opinionated Python package is diagrammari's (`import mari`), which can
   depend on this one.

## Consequences

- Accepted by Pietro on 22 December 2026, with the pull request merged and PyPI wanted.

- `pip install nimaki` works, with no Nim and no compiler, from the first release after 0.2.0.
- A change to the port is checked on five machines, not only on Linux x86-64.
- There is no source package: building from source needs the repository and `tools/setup.sh`.
- An option added to the C ABI must be added to `render` in Python; a test fails until it is.
