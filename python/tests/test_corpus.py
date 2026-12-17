"""Every case of the corpus through the installed package, against Pele: the same bytes."""
import os
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone

import nimaki
import pele

os.environ["TZ"] = "UTC"  # as the oracle runs; gantt reads the time zone
if hasattr(time, "tzset"):
    time.tzset()


def draw(source: str) -> tuple:
    try:
        r = nimaki.render(source, now=datetime.fromtimestamp(pele.NOW / 1000, timezone.utc))
        return True, r.type, r.svg, r.width, r.height
    except nimaki.PeleError as e:
        return False, e.type, e.code, e.message


def test_corpus():
    answers = pele.answers()
    cases = pele.cases()
    different = []
    for c in cases:
        a = answers[c["id"]]
        keys = ("type", "svg", "width", "height") if a["ok"] else ("type", "code", "message")
        if draw(c["source"]) != (a["ok"], *(a[k] for k in keys)):
            different.append(c["id"])
    assert not different, f"{len(different)} of {len(cases)} cases differ from Pele"


def test_corpus_from_threads():
    """Five rounds: a library that mixes up its threads' memory crashes only now and then."""
    sources = [c["source"] for c in pele.cases()]
    with ThreadPoolExecutor(4) as pool:
        drawn = list(pool.map(draw, sources * 5))
    assert drawn == [draw(s) for s in sources] * 5
