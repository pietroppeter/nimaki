"""nimaki: Mermaid text to SVG diagrams, drawn as Pele draws them.

    import nimaki
    nimaki.render('pie\\n  "Dogs" : 386\\n  "Cats" : 85').svg

A thin layer over nimaki's C ABI (src/nimaki/capi.nim): JSON in, JSON out, through ctypes.
"""
import ctypes
import json
import re
import sys
from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
from typing import Any

__all__ = ["Link", "Parsed", "PeleError", "Rendered", "parse", "pele_version", "render"]

_name = {"darwin": "libnimaki.dylib", "win32": "nimaki.dll"}.get(sys.platform, "libnimaki.so")
_lib = ctypes.CDLL(str(Path(__file__).parent / _name))
for _f in (_lib.nimaki_render, _lib.nimaki_parse):
    _f.argtypes = [ctypes.c_char_p]
    _f.restype = ctypes.c_void_p  # a pointer, so that it can be given back
_lib.nimaki_free.argtypes = [ctypes.c_void_p]
_lib.nimaki_free.restype = None
_lib.nimaki_version.restype = _lib.nimaki_pele_version.restype = ctypes.c_char_p

__version__: str = _lib.nimaki_version().decode()
pele_version: str = _lib.nimaki_pele_version().decode()
"""The Pele release this build draws as."""


class PeleError(ValueError):
    """A text that does not draw. `code` is Pele's: syntax, semantic, limit, unsupported-diagram;
    or nimaki's: internal (a bug, or an option of the wrong type), request."""

    def __init__(self, message: str, code: str, type: str | None, line: int, column: int, snippet: str):
        super().__init__(message, code, type, line, column, snippet)  # all of them, so it pickles
        self.message, self.code, self.type = message, code, type
        self.line, self.column, self.snippet = line, column, snippet

    def __str__(self) -> str:
        return self.message


@dataclass(frozen=True)
class Link:
    id: str
    href: str
    internal: bool


@dataclass(frozen=True)
class Rendered:
    svg: str
    width: float
    height: float
    type: str
    mermaid_type: str
    links: list[Link]

    def _repr_svg_(self) -> str:  # Jupyter shows the drawing
        return self.svg


@dataclass(frozen=True)
class Parsed:
    type: str
    mermaid_type: str
    model: dict[str, Any]
    """The diagram as data, in the shape of Pele's model."""


def _ask(call, source: str, options: dict[str, Any]) -> dict[str, Any]:
    if not isinstance(source, str):
        raise TypeError(f"source must be str, not {type(source).__name__}")
    camel = {re.sub("_(.)", lambda m: m[1].upper(), k): v for k, v in options.items() if v is not None}
    pointer = call(json.dumps({"source": source, "options": camel}, allow_nan=False).encode())
    try:
        answer = json.loads(ctypes.string_at(pointer))
    finally:
        _lib.nimaki_free(pointer)
    if not answer.pop("ok"):
        raise PeleError(**answer)
    return answer


def render(
    source: str,
    *,
    font_size: float | None = None,
    font_family: str | None = None,
    font_family_mono: str | None = None,
    monospace: Sequence[str] | None = None,
    padding: float | None = None,
    max_width: float | None = None,
    responsive: bool | None = None,
    standalone: bool | None = None,
    auto_direction: bool | None = None,
    direction_breakpoint: float | None = None,
    id_prefix: str | None = None,
    links: bool | None = None,
    link_rel: str | None = None,
    link_schemes: Sequence[str] | None = None,
    images: bool | None = None,
    image_schemes: Sequence[str] | None = None,
    limit: int | None = None,
    output_limit: int | None = None,
    max_edges: int | None = None,
    now: datetime | None = None,
    config: Mapping[str, Any] | None = None,
) -> Rendered:
    """Draws a diagram. The options are Pele's render options; None is Pele's default.

    `standalone` is nimaki's own: with True the colours are written in the SVG, for programs that
    do not read CSS variables (rsvg-convert, Inkscape, CairoSVG). `now` is the time a gantt chart
    treats as now. Raises PeleError when the text does not draw.
    """
    options = {k: v for k, v in locals().items() if k != "source"}
    if now is not None:
        options["now"] = now.timestamp() * 1000
    a = _ask(_lib.nimaki_render, source, options)
    return Rendered(a["svg"], a["width"], a["height"], a["type"], a["mermaidType"],
                    [Link(**link) for link in a["links"]])


def parse(
    source: str,
    *,
    limit: int | None = None,
    max_edges: int | None = None,
    config: Mapping[str, Any] | None = None,
) -> Parsed:
    """Reads a diagram without drawing it. Raises PeleError when the text does not parse."""
    a = _ask(_lib.nimaki_parse, source, {"limit": limit, "max_edges": max_edges, "config": config})
    return Parsed(a["type"], a["mermaidType"], a["model"])
