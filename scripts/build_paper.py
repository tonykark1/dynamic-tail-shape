"""Render paper/manuscript.md to paper/manuscript.html and paper/manuscript.pdf (no LaTeX or pandoc needed).

Markdown -> HTML with Python-Markdown (math protected and typeset by KaTeX), then HTML -> PDF with headless
Microsoft Edge or Chrome. The author line comes from paper/AUTHOR.txt if that file exists.
Usage: python scripts/build_paper.py [--html-only]
"""
from __future__ import annotations

import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import markdown

ROOT = Path(__file__).resolve().parents[1]
PAPER = ROOT / "paper"
KATEX = "https://cdnjs.cloudflare.com/ajax/libs/KaTeX/0.16.9"
BROWSERS = [r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
            r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
            r"C:\Program Files\Google\Chrome\Application\chrome.exe", "msedge", "google-chrome", "chromium"]

CSS = """
@page { size: A4; margin: 22mm 20mm 22mm 20mm; }
body { font-family: "Charter", "Georgia", "Cambria", serif; font-size: 10.5pt; line-height: 1.45; color: #1f2523;
       max-width: 46em; margin: 2em auto; padding: 0 1em; }
h1.title { font-size: 19pt; line-height: 1.2; margin: 0 0 .3em; }
.meta { color: #5d6763; margin-bottom: 1.6em; font-size: 10pt; }
h2 { font-size: 13pt; margin: 1.6em 0 .5em; border-bottom: 1px solid #d9ddd8; padding-bottom: .15em; break-after: avoid; }
h3 { font-size: 11pt; margin: 1.2em 0 .4em; break-after: avoid; }
p, li { text-align: justify; hyphens: auto; }
table { border-collapse: collapse; margin: .8em 0 1.1em; font-size: 9pt; width: 100%; break-inside: avoid; }
th, td { padding: .28em .5em; border-bottom: 1px solid #e3e6e2; vertical-align: top; }
th { border-bottom: 1.5px solid #1f2523; text-align: left; }
td:not(:first-child), th:not(:first-child) { font-variant-numeric: tabular-nums; }
img { max-width: 100%; display: block; margin: .8em auto .3em; break-inside: avoid; }
p.caption { font-size: 8.8pt; color: #5d6763; text-align: center; margin-top: 0; }
code { font-size: 8.8pt; background: #f1f3f0; padding: 0 .2em; border-radius: 2px; }
h2#abstract + p { font-size: 10pt; background: #f6f7f4; padding: .8em 1em; border-left: 3px solid #1C695F; }
a { color: #1C695F; }
"""


def render_html() -> Path:
    text = (PAPER / "manuscript.md").read_text(encoding="utf8")
    meta = {}
    m = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if m:
        for line in m.group(1).splitlines():
            k, _, v = line.partition(":")
            meta[k.strip()] = v.strip().strip('"')
        text = text[m.end():]
    maths: list[str] = []

    def keep(match: re.Match) -> str:
        maths.append(match.group(0)); return f"@@MATH{len(maths) - 1}@@"
    text = re.sub(r"\$\$.+?\$\$", keep, text, flags=re.S)
    text = re.sub(r"(?<![\\$\w])\$(?!\s)[^$\n]+?(?<!\s)\$(?!\w)", keep, text)
    body = markdown.markdown(text, extensions=["tables", "fenced_code", "sane_lists", "attr_list"])
    # figure captions: an image alone in a paragraph gets its alt text as a caption
    body = re.sub(r'<p><img alt="([^"]*)" src="([^"]*)" ?/?></p>',
                  r'<img alt="\1" src="\2"><p class="caption">\1</p>', body)

    def back(match: re.Match) -> str:
        s = maths[int(match.group(1))]
        return f"\\[{s[2:-2]}\\]" if s.startswith("$$") else f"\\({s[1:-1]}\\)"
    body = re.sub(r"@@MATH(\d+)@@", back, body)
    author_file = PAPER / "AUTHOR.txt"
    author = author_file.read_text(encoding="utf8").strip() if author_file.exists() else ""
    head = f"""<!doctype html><html lang="en"><head><meta charset="utf-8">
<title>{meta.get('title', 'Manuscript')}</title>
<link rel="stylesheet" href="{KATEX}/katex.min.css">
<script defer src="{KATEX}/katex.min.js"></script>
<script defer src="{KATEX}/contrib/auto-render.min.js"
 onload="renderMathInElement(document.body,{{delimiters:[{{left:'\\\\[',right:'\\\\]',display:true}},{{left:'\\\\(',right:'\\\\)',display:false}}]}})"></script>
<style>{CSS}</style></head><body>
<h1 class="title">{meta.get('title', '')}</h1>
<div class="meta">{author + ' · ' if author else ''}{meta.get('date', '')}</div>
"""
    out = PAPER / "manuscript.html"
    out.write_text(head + body + "\n</body></html>\n", encoding="utf8", newline="\n")
    return out


def render_pdf(html: Path) -> Path:
    exe = next((b for b in BROWSERS if Path(b).exists() or shutil.which(b)), None)
    if exe is None:
        sys.exit("No Edge/Chrome found; open paper/manuscript.html and print to PDF instead.")
    pdf = PAPER / "manuscript.pdf"
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:   # own profile, so a running browser is not reused
        new = Path(tmp) / "new.pdf"
        subprocess.run([exe, "--headless", "--disable-gpu", "--no-pdf-header-footer", "--run-all-compositor-stages-before-draw",
                        "--virtual-time-budget=20000", f"--user-data-dir={Path(tmp) / 'profile'}", f"--print-to-pdf={new}", html.resolve().as_uri()],
                       check=True, capture_output=True, timeout=180)
        for _ in range(120):   # Edge can return before the file is complete
            if new.exists() and new.read_bytes()[-1024:].rstrip().endswith(b"%%EOF"):
                break
            time.sleep(.5)
        else:
            sys.exit("The browser produced no PDF; manuscript.pdf was left unchanged.")
        shutil.copyfile(new, pdf)
    from portable import portable
    portable(pdf)
    return pdf


if __name__ == "__main__":
    h = render_html(); print("wrote", h)
    if "--html-only" not in sys.argv:
        print("wrote", render_pdf(h))
