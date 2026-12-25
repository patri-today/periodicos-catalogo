#!/usr/bin/env python3
"""Revisa catalog.json, lo ordena (un periódico por línea) para publicarlo."""
import collections, json, pathlib, sys

here = pathlib.Path(__file__).parent
data = json.loads((here / "catalog.json").read_text("utf-8"))
papers, errors = data["newspapers"], []
for key in ("id", "url"):
    for value, times in collections.Counter(p.get(key) for p in papers).items():
        if times > 1:
            errors.append(f"{key} repetido: {value}")
regional = [n for r in data["regions"].values() for items in r.values() for n in items]
for p in papers + regional:
    if not p.get("name") or not p.get("url", "").startswith("http") or \
            not p.get("countryCode") or not p.get("language") or p.get("categoryId") not in range(1, 6):
        errors.append(f"ficha incompleta: {p}")
if errors:
    sys.exit("\n".join(errors))

row = lambda p: json.dumps(p, ensure_ascii=False)
regions = ",\n".join(
    f'  {row(c)}: {{\n' + ",\n".join(
        f'    {row(r)}: [\n' + ",\n".join("      " + row(n) for n in items) + "\n    ]"
        for r, items in rs.items()) + "\n  }" for c, rs in data["regions"].items())
out = (f'{{\n"version": {data["version"]},\n"newspapers": [\n' +
       ",\n".join("  " + row(p) for p in papers) + '\n],\n"regions": {\n' + regions + "\n}\n}\n")
assert json.loads(out) == data
(here / "catalog.json").write_text(out, "utf-8")
print(len(papers), "periódicos,", len(regional), "regionales, versión", data["version"])
