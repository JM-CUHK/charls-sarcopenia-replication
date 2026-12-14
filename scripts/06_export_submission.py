#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
06_export_submission.py  —  STEP 6 (optional, last)

Turns the two PDFs into the loose files most editorial systems ask for:
editable tables (.docx, three-line style) and print-ready figures (.tif).

Usage:
    python 06_export_submission.py [PROJECT_ROOT]

Inputs : results/manuscript.json, results/supplementary.json, results/*.png
Outputs: results/tables.docx        Table 1, Table 2, Tables S1-S3
         results/fig1_forest.tif    600 dpi, LZW
         results/figS1_flow.tif     600 dpi, LZW (already written by 03b_flow_chart.R)
"""

import html
import json
import re
import sys
from pathlib import Path

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Mm, Pt, RGBColor

SUP = {"a": "\u1d43", "b": "\u1d47", "c": "\u1d9c", "d": "\u1d48", "e": "\u1d49"}


def plain(s):
    """Turn the tiny bit of inline HTML used in the tables into plain text."""
    s = re.sub(r"<sup>([a-zA-Z])</sup>", lambda m: SUP.get(m.group(1), m.group(1)), s or "")
    s = s.replace("<br>", "\n")
    s = s.replace("&nbsp;", " ").replace("<b>", "").replace("</b>", "")
    s = re.sub(r"<[^>]+>", "", s)
    return html.unescape(s)


def set_tbl_borders(table):
    """Three-line layout: top rule, rule under the header, bottom rule."""
    tbl = table._tbl
    pr = tbl.tblPr
    borders = OxmlElement("w:tblBorders")
    for edge, sz in (("top", 8), ("bottom", 8)):
        el = OxmlElement("w:%s" % edge)
        el.set(qn("w:val"), "single")
        el.set(qn("w:sz"), str(sz))
        el.set(qn("w:color"), "000000")
        borders.append(el)
    for edge in ("left", "right", "insideH", "insideV"):
        el = OxmlElement("w:%s" % edge)
        el.set(qn("w:val"), "none")
        el.set(qn("w:sz"), "0")
        borders.append(el)
    pr.append(borders)


def rule_under_row(row, sz=4):
    for cell in row.cells:
        tcPr = cell._tc.get_or_add_tcPr()
        b = OxmlElement("w:tcBorders")
        el = OxmlElement("w:bottom")
        el.set(qn("w:val"), "single")
        el.set(qn("w:sz"), str(sz))
        el.set(qn("w:color"), "000000")
        b.append(el)
        tcPr.append(b)


def add_table(doc, spec, first):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(0 if first else 10)
    p.paragraph_format.space_after = Pt(2)
    r = p.add_run("%s  " % spec["label"])
    r.bold = True
    r.font.size = Pt(9)
    r2 = p.add_run(plain(spec["caption"]))
    r2.bold = False
    r2.font.size = Pt(9)

    header = [plain(h) for h in spec["header"]]
    rows = spec["rows"]
    styles = spec.get("row_style") or [""] * len(rows)
    t = doc.add_table(rows=1, cols=len(header))
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = False
    set_tbl_borders(t)
    widths = ([42, 22, 43, 36, 24, 13] if spec["label"] == "Table 1" else
              [41, 16, 31, 31, 31, 30] if len(header) == 6 else [55, 49, 49, 27])
    for col, width in zip(t.columns, widths):
        col.width = Mm(width)
        col.cells[0].width = Mm(width)

    hdr = t.rows[0]
    # repeat the header when a long table breaks across pages
    trPr = hdr._tr.get_or_add_trPr()
    trPr.append(OxmlElement("w:tblHeader"))
    for i, h in enumerate(header):
        cell = hdr.cells[i]
        cell.text = ""
        par = cell.paragraphs[0]
        par.paragraph_format.space_after = Pt(1)
        par.paragraph_format.space_before = Pt(1)
        if i:
            par.alignment = WD_ALIGN_PARAGRAPH.LEFT
        run = par.add_run(h)
        run.bold = True
        run.font.size = Pt(7.5)
    rule_under_row(hdr)

    for r, st in zip(rows, styles):
        row = t.add_row()
        row._tr.get_or_add_trPr().append(OxmlElement("w:cantSplit"))
        cells = row.cells
        for i, val in enumerate(r[:len(header)]):
            par = cells[i].paragraphs[0]
            par.paragraph_format.space_after = Pt(0.5)
            par.paragraph_format.space_before = Pt(0.5)
            if i:
                par.alignment = WD_ALIGN_PARAGRAPH.LEFT
            run = par.add_run(plain(val))
            run.font.size = Pt(7.5)
            if not i and st == "ind":
                par.paragraph_format.left_indent = Mm(3)

    if spec.get("note"):
        pn = doc.add_paragraph()
        pn.paragraph_format.space_before = Pt(2)
        pn.paragraph_format.space_after = Pt(4)
        rn = pn.add_run(plain(spec["note"]))
        rn.font.size = Pt(6.5)
        rn.font.color.rgb = RGBColor(0x33, 0x33, 0x33)


def main():
    root = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path.cwd()
    res = root / "results"
    ms = json.loads((res / "manuscript.json").read_text(encoding="utf-8"))
    docs = [ms]
    sp = res / "supplementary.json"
    if sp.exists():
        docs.append(json.loads(sp.read_text(encoding="utf-8")))

    specs = []
    for d in docs:
        for sec in d.get("sections", []):
            if sec.get("table"):
                specs.append(sec["table"])
    if not specs:
        raise SystemExit("no tables found in the json files")

    doc = Document()
    st = doc.styles["Normal"]
    st.font.name = "Arial"
    st.font.size = Pt(9)
    st.element.rPr.rFonts.set(qn("w:eastAsia"), "SimSun")
    for s in doc.sections:
        s.page_width, s.page_height = Mm(210), Mm(297)
        s.left_margin = s.right_margin = Mm(15)
        s.top_margin = s.bottom_margin = Mm(15)

    for i, spec in enumerate(specs):
        if i:
            doc.add_page_break()
        add_table(doc, spec, first=(i == 0))

    out = res / "tables.docx"
    doc.save(out)
    print("tables.docx written: %s  (%d tables)" % (out, len(specs)))

    # ---- figures -> TIFF ---------------------------------------------------
    try:
        from PIL import Image
    except ImportError:
        print("Pillow not available; skipping TIFF export.")
        return
    for png in ("fig1_forest.png", "figS1_flow.png"):
        src = res / png
        if not src.exists():
            print("  %s missing, skipped" % png)
            continue
        dst = res / (src.stem + ".tif")
        im = Image.open(src).convert("RGB")
        im.save(dst, format="TIFF", compression="tiff_lzw", dpi=(600, 600))
        print("  %s -> %s (%dx%d, 600 dpi)" % (png, dst.name, im.width, im.height))


if __name__ == "__main__":
    main()
