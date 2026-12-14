"""Validate article outputs without using published values as targets."""
import json
import sys
from pathlib import Path

from docx import Document
from PIL import Image

res = Path(sys.argv[1] if len(sys.argv) > 1 else ".") / "results"


def require(condition, message):
    if not condition:
        raise SystemExit("Layout check failed: " + message)


shapes = {"Table 1": (34, 6), "Table 2": (25, 6), "Table S1": (25, 6),
          "Table S2": (25, 6), "Table S3": (30, 4)}
tables = []
for stem in ("manuscript", "supplementary"):
    ms = json.loads((res / (stem + ".json")).read_text(encoding="utf8"))
    tables.extend(s["table"] for s in ms["sections"] if "table" in s)
    require((res / (stem + ".pdf")).stat().st_size > 0, stem)

word = Document(res / "tables.docx")
require([t["label"] for t in tables] == list(shapes) and len(word.tables) == 5, "table order")
for spec, table in zip(tables, word.tables):
    label = spec["label"]
    nr, nc = shapes[label]
    rows = spec["rows"]
    require(len(rows) == len(spec["row_style"]) == nr and
            all(len(row) == nc for row in [spec["header"], *rows]), label)
    require((len(table.rows), len(table.columns)) == (nr + 1, nc), label + " DOCX")
    if nr == 25:
        groups = ["PA(Never)", "PA(0–40)", "PA(41–65)",
                  "PA(65+)" if label == "Table S2" else "PA(> 65)", "PA(Ever)"]
        require([r[0].split("<sup>")[0] for r, st in zip(rows, spec["row_style"])
                 if st == "grp"] == groups, label + " groups")
        require(rows[0][2:] == ["1.00(Ref)"] * 4, label + " reference")
        for start in (2, 8, 14, 20):
            block = rows[start:start+5]
            require([r[0].split("<sup>")[0] for r in block] ==
                    ["LMM", "LMP", "LMS", "Possible sarcopenia", "Sarcopenia"]
                    and all(all(r[1:]) for r in block), label + " outcomes")
    else:
        require([r[0] for r in rows[-5:]] == ["Never", "0–40", "41–65", "65+", "Ever"],
                label + " activity order")
    print(f"{label}: {nr} rows x {nc} columns")
require(tables[1]["rows"] == tables[2]["rows"], "Table 2 and S1 differ")
for stem, aspect in (("fig1_forest", 608/528), ("figS1_flow", 610/402)):
    for suffix in (".png", ".tif"):
        with Image.open(res / (stem + suffix)) as im:
            require(abs(im.width / im.height - aspect) < .01 and
                    min(im.info.get("dpi", (0, 0))) >= 599, stem + suffix)
            im.verify()
print("Structure and image checks passed. Inspect the rendered pages for visual fidelity.")
