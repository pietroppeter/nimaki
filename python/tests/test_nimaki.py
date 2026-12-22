"""The Python layer. That the package draws as Pele does is test_corpus.py's to check."""
import inspect
import pickle
import re
import signal
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path

import pytest

import nimaki

PIE = 'pie title Pets\n  "Dogs" : 386\n  "Cats" : 85\n'
GANTT = "gantt\n  dateFormat YYYY-MM-DD\n  section S\n  A :2026-01-01, 30d\n"
REPO = Path(__file__).parents[2]


def test_versions():
    assert f'version       = "{nimaki.__version__}"' in (REPO / "nimaki.nimble").read_text()
    assert f"TAG={nimaki.pele_version}\n" in (REPO / "reference/PIN").read_text()


def test_render():
    r = nimaki.render(PIE)
    assert r.svg.startswith("<svg") and r.svg == r._repr_svg_()
    assert r.width > 0 and r.height > 0
    assert (r.type, r.mermaid_type, r.links) == ("pie", "pie", [])


def test_links():
    r = nimaki.render('flowchart LR\n  A --> B\n  click A "https://example.com"\n')
    assert [(link.href, link.internal) for link in r.links] == [("https://example.com/", False)]


def test_parse():
    p = nimaki.parse("flowchart LR\n  A[Uno è] --> B\n")
    assert p.type == "flowchart"
    assert p.model["nodes"]["A"]["text"] == "Uno è"
    assert [(e["start"], e["end"]) for e in p.model["edges"]] == [("A", "B")]


@pytest.mark.parametrize("call", [nimaki.render, nimaki.parse])
def test_errors(call):
    with pytest.raises(nimaki.PeleError) as caught:
        call('pie\n  "Dogs" 386\n')
    e = caught.value
    assert (e.code, e.type, e.line) == ("syntax", "pie", 2)
    assert str(e).startswith("Parse error on line 2") and e.snippet in str(e)
    assert vars(pickle.loads(pickle.dumps(e))) == vars(e)


def test_options_reach_nimaki():
    """Every option of capi.nim is an argument of render, and the other way round."""
    asked = set(re.findall(r'j\.hasKey\("(\w+)"\)', (REPO / "src/nimaki/capi.nim").read_text()))
    given = set(inspect.signature(nimaki.render).parameters) - {"source"}
    assert {re.sub("_(.)", lambda m: m[1].upper(), k) for k in given} == asked


def test_options():
    assert 'id="x-' in nimaki.render("sankey-beta\na,b,1\n", id_prefix="x-").svg
    assert nimaki.render(PIE, font_size=30).svg != nimaki.render(PIE).svg
    with pytest.raises(nimaki.PeleError) as caught:
        nimaki.render(PIE, limit=5)
    assert caught.value.code == "limit"
    with pytest.raises(TypeError):
        nimaki.render(PIE, fontsize=30)
    with pytest.raises(TypeError):
        nimaki.render(PIE.encode())


def test_now():
    inside, outside = (nimaki.render(GANTT, now=datetime(y, 1, 10, tzinfo=timezone.utc)).svg for y in (2026, 2030))
    assert inside != outside


def test_threads():
    with ThreadPoolExecutor(8) as pool:
        assert len(set(pool.map(lambda _: nimaki.render(PIE).svg, range(64)))) == 1


def test_a_bug_is_an_error_not_a_crash():
    with pytest.raises(nimaki.PeleError) as caught:
        nimaki.render(PIE, monospace="abc")  # a list, for nimaki
    assert caught.value.code == "internal"
    assert nimaki.render(PIE).svg


def test_texts_that_crashed():
    assert nimaki.render('railroad-abnf-beta\ntitle "').width == 16
    nested = 'C4Context\nBoundary(b0, "A") {\nBoundary(b0, "B") {\nSystem(s, "S")\n}\n}\n'
    assert nimaki.parse(nested).type == "c4"
    link = nimaki.parse("sequenceDiagram\nparticipant a\nlink a: Doché@ https://e.com")
    assert "Doch" in link.model["actors"]["a"]["links"]


def test_a_model_has_a_limit():
    for text in ("block-beta\n" + "block\n" * 1500 + "a\n" + "end\n" * 1500,
                 "C4Context\n" + "".join(f'Boundary(b{i}, "A") {{\n' for i in range(1500))
                 + 'System(s, "S")\n' + "}\n" * 1500):
        with pytest.raises(nimaki.PeleError) as caught:
            nimaki.parse(text)
        assert caught.value.code == "limit"


def test_ctrl_c_stays_python_s():
    with pytest.raises(KeyboardInterrupt):
        signal.raise_signal(signal.SIGINT)
