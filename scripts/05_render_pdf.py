#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
05_render_pdf.py  —  STEP 5
Render results/manuscript.json into a BMC Geriatrics style PDF.

Usage:
    python 05_render_pdf.py [PROJECT_ROOT] [MANUSCRIPT_JSON]

Default: ROOT = F:/CHARLS/sarcopenia_replicate
         JSON = ROOT/results/manuscript.json
Output:  ROOT/output/manuscript.html
         ROOT/results/manuscript.pdf
"""

import html
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

CHROME_CANDIDATES = [
    # Windows
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    # macOS
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
    "/Applications/Chromium.app/Contents/MacOS/Chromium",
    # Linux
    "/usr/bin/google-chrome",
    "/usr/bin/google-chrome-stable",
    "/usr/bin/chromium",
    "/usr/bin/chromium-browser",
    "/snap/bin/chromium",
]

SKILL_DIR = Path(__file__).resolve().parent.parent
TEMPLATE = SKILL_DIR / "assets" / "bmc_template.html"


def esc(s):
    return html.escape(str(s), quote=False)


def find_chrome():
    override = os.environ.get("CHROME_PATH", "").strip()
    if override:
        if os.path.exists(override):
            return override
        raise SystemExit(
            "CHROME_PATH is set to %r but that file does not exist." % override)
    for c in CHROME_CANDIDATES:
        if os.path.exists(c):
            return c
    raise SystemExit(
        "Chrome/Edge not found; cannot render the PDF.\n"
        "Install Chrome, or point CHROME_PATH at an existing Chrome/Edge binary.\n"
        "Steps 0-4 do not need a browser; only this last one does.")


def author_block(ms):
    parts = []
    for a in ms.get("authors", []):
        nm = esc(a["name"])
        if a.get("sup"):
            nm += "<sup>%s</sup>" % esc(a["sup"])
        if a.get("corr"):
            nm += "<sup>*</sup>"
        parts.append(nm)
    return ", ".join(parts)


def render_paragraphs(paras):
    out = []
    for i, p in enumerate(paras):
        cls = ' class="first"' if i == 0 else ""
        out.append("<p%s>%s</p>" % (cls, p))
    return "\n".join(out)


def render_table(t):
    raw = bool(t.get("html"))
    cv = (lambda c: c) if raw else esc
    ncol = len(t["header"])

    head = "".join(
        '<th class="%s">%s</th>' % ("num" if i else "", cv(h))
        for i, h in enumerate(t["header"])
    )

    styles = t.get("row_style") or [""] * len(t["rows"])
    body = []
    for r, st in zip(t["rows"], styles):
        cells = []
        for i, c in enumerate(r):
            if i >= ncol:
                break
            cells.append('<td class="%s">%s</td>' % ("num" if i else "", cv(c)))
        body.append('<tr class="%s">%s</tr>' % (st, "".join(cells)))

    note = '<div class="tblnote">%s</div>' % t["note"] if t.get("note") else ""
    return (
        '<div class="span tblwrap" data-table="%s">'
        '<div class="cap"><b>%s</b>&nbsp;&nbsp;%s</div>'
        '<table class="three-line"><thead><tr>%s</tr></thead><tbody>%s</tbody></table>'
        "%s</div>"
    ) % (esc(t["label"]), esc(t["label"]), t["caption"], head, "".join(body), note)


def render_figure(f):
    src = Path(f["path"])
    if not src.is_absolute():
        src = Path(f.get("_root", ".")) / src
    uri = src.as_uri()
    return (
        '<div class="span figwrap">'
        '<img src="%s">'
        '<div class="cap"><b>%s</b>&nbsp;&nbsp;%s</div></div>'
    ) % (uri, esc(f["label"]), f["caption"])


def build_html(ms, root):
    blocks = []

    # ---- front matter ----
    # A supplement has no authors: just the title, a line naming the article it
    # belongs to, and a contents list.
    affs = "".join(
        '<div class="affil"><sup>%s</sup>%s</div>' % (esc(k), v)
        for k, v in ms.get("affiliations", {}).items()
    )
    corr = ms.get("corresponding", "")
    front = ['<h1 class="title">%s</h1>' % esc(ms["title"])]
    if ms.get("subtitle"):
        front.append('<div class="subtitle">%s</div>' % esc(ms["subtitle"]))
    if ms.get("authors"):
        front.append('<div class="authors">%s</div>' % author_block(ms))
    if affs:
        front.append(affs)
    if corr:
        front.append('<div class="corr">%s</div>' % corr)
    if ms.get("contents"):
        front.append(
            '<div class="contents"><b>Contents</b><ol>%s</ol></div>'
            % "".join("<li>%s</li>" % esc(c) for c in ms["contents"]))
    blocks.append('<div class="front">%s</div>' % "".join(front))

    # ---- abstract ----
    ab = ms.get("abstract", {})
    if ab:
        ab_parts = "".join(
            '<p><span class="rh">%s</span> %s</p>' % (esc(k), v) for k, v in ab.items()
        )
        kw = ms.get("keywords", [])
        blocks.append(
            '<div class="abstract"><h2>Abstract</h2>%s</div>'
            '<div class="keywords"><b>Keywords:</b> %s</div>'
            % (ab_parts, ", ".join(esc(k) for k in kw))
        )

    # ---- body: alternate two-column text blocks and full-width blocks ----
    chunks = []
    buf = []

    def flush_text():
        if buf:
            chunks.append(("text", '<div class="cols">%s</div>' % "".join(buf)))
            buf.clear()

    for sec in ms.get("sections", []):
        if sec.get("heading"):
            buf.append("<h2>%s</h2>" % esc(sec["heading"]))
        if sec.get("paras"):
            buf.append(render_paragraphs(sec["paras"]))
        for sub in sec.get("subsections", []):
            buf.append("<h3>%s</h3>" % esc(sub["heading"]))
            buf.append(render_paragraphs(sub.get("paras", [])))
        if sec.get("table"):
            flush_text()
            chunks.append(("span", render_table(sec["table"])))
        if sec.get("figure"):
            flush_text()
            chunks.append(("span", render_figure(sec["figure"])))
    flush_text()
    blocks.append("".join(h for _, h in chunks))

    # ---- declarations ----
    dec = ms.get("declarations", {})
    if dec:
        d = ['<div class="decl">']
        for k, v in dec.items():
            d.append("<h2>%s</h2><p>%s</p>" % (esc(k), v))
        d.append("</div>")
        blocks.append("".join(d))

    # ---- references ----
    refs = ms.get("references", [])
    if refs:
        items = "".join("<li>%s</li>" % r for r in refs)
        blocks.append(
            '<div class="backmatter"><h2>References</h2><ol class="refs">%s</ol></div>' % items
        )

    tpl = TEMPLATE.read_text(encoding="utf-8")
    return tpl.replace("{{TITLE}}", esc(ms["title"])).replace("{{CONTENT}}", "\n".join(blocks))


def chrome_pdf(chrome, html_path, pdf_path):
    tmp_profile = tempfile.mkdtemp(prefix="chrome_pdf_")
    cmd = [
        chrome,
        "--headless=new",
        "--disable-gpu",
        "--no-sandbox",
        "--no-pdf-header-footer",
        "--run-all-compositor-stages-before-draw",
        "--virtual-time-budget=8000",
        "--user-data-dir=%s" % tmp_profile,
        "--print-to-pdf-no-header",
        "--print-to-pdf=%s" % pdf_path,
        html_path.as_uri(),
    ]
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=180)
    shutil.rmtree(tmp_profile, ignore_errors=True)
    if not os.path.exists(pdf_path):
        raise SystemExit("Chrome failed to produce PDF.\n%s\n%s" % (r.stdout, r.stderr))


def stamp(pdf_path, ms):
    """Add the running head and page numbers."""
    try:
        import fitz
    except ImportError:
        print("PyMuPDF not available; skipping running head.")
        return
    doc = fitz.open(pdf_path)
    n = doc.page_count
    left = ms.get("running_head", "")
    pre = ms.get("page_prefix", "")          # "" for the manuscript, "S" for the supplement
    for i, page in enumerate(doc):
        w = page.rect.width
        y = 28
        if left:
            page.insert_text((46, y), left, fontname="tiro", fontsize=7.5,
                             color=(0.35, 0.35, 0.35))
        right = "Page %s%d of %s%d" % (pre, i + 1, pre, n)
        tw = fitz.get_text_length(right, fontname="tiro", fontsize=7.5)
        page.insert_text((w - 46 - tw, y), right, fontname="tiro", fontsize=7.5,
                         color=(0.35, 0.35, 0.35))
        page.draw_line(fitz.Point(46, y + 5), fitz.Point(w - 46, y + 5),
                       color=(0.75, 0.75, 0.75), width=0.4)
    doc.saveIncr()
    doc.close()


def main():
    root = (Path(sys.argv[1]).resolve() if len(sys.argv) > 1
            else Path.cwd())
    mpath = Path(sys.argv[2]).resolve() if len(sys.argv) > 2 else root / "results" / "manuscript.json"
    if not mpath.exists():
        raise SystemExit("%s not found. Pass the json path as the second argument, or run "
                         "04_manuscript.py first." % mpath)

    ms = json.loads(mpath.read_text(encoding="utf-8"))
    stem = mpath.stem                       # "manuscript" or "supplementary"
    for sec in ms.get("sections", []):
        if sec.get("figure"):
            sec["figure"]["_root"] = str(root)

    outdir = root / "output"
    outdir.mkdir(parents=True, exist_ok=True)
    html_path = outdir / ("%s.html" % stem)
    html_path.write_text(build_html(ms, root), encoding="utf-8")

    raw = outdir / ("%s_raw.pdf" % stem)
    final = root / "results" / ("%s.pdf" % stem)
    final.parent.mkdir(parents=True, exist_ok=True)

    chrome_pdf(find_chrome(), html_path, raw)
    shutil.copyfile(raw, final)
    stamp(final, ms)

    try:
        import fitz
        d = fitz.open(final)
        print("PDF ready: %s (%d pages)" % (final, d.page_count))
        d.close()
    except ImportError:
        print("PDF ready: %s" % final)


if __name__ == "__main__":
    main()
