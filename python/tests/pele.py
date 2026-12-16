"""Pele's answers to the corpus, drawn in Node by tools/oracle.mjs and kept in build/python/.

    python python/tests/pele.py    draws them now, for a place without Node (a wheel's container)
"""
import hashlib
import json
import os
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
NOW = 1767225600000  # 2026-01-01T00:00:00Z, as tools/difftest.nim


def cases() -> list[dict]:
    files = [REPO / "corpus" / name for name in ("cases.json", "diagrammari.json")]
    return [{"id": c["id"], "source": c["source"], "options": {"now": NOW}}
            for f in files for c in json.loads(f.read_text("utf-8"))["cases"]]


def answers() -> dict[str, dict]:
    asked = "".join(json.dumps(c) + "\n" for c in cases()).encode()
    pin = (REPO / "reference/PIN").read_bytes()
    kept = REPO / "build/python" / f"pele-{hashlib.sha256(pin + asked).hexdigest()[:12]}.jsonl"
    if not kept.exists():
        package = os.environ.get("PELE_PACKAGE", REPO / "reference/npm/package")
        run = subprocess.run(["node", REPO / "tools/oracle.mjs", package], input=asked,
                             stdout=subprocess.PIPE, env={**os.environ, "TZ": "UTC"}, check=True)
        kept.parent.mkdir(parents=True, exist_ok=True)
        kept.write_bytes(run.stdout)
    return {a["id"]: a for a in map(json.loads, kept.read_bytes().splitlines())}


if __name__ == "__main__":
    print(len(answers()), "answers of Pele")
