"""Render a Markdown report to PDF (Markdown -> HTML -> WeasyPrint). Image paths are relative to the .md file.
Usage: python3 report/build_pdf.py report/SOMRS_Report.md "SOMRS report"
       python3 report/build_pdf.py bonus_mcp/SOMRS_MCP_Bonus_Report.md "SOMRS MCP bonus"
Writes the PDF next to the .md file and prints its page count."""
import pathlib
import sys

import markdown
import weasyprint

src = pathlib.Path(sys.argv[1]).resolve()
footer = sys.argv[2] if len(sys.argv) > 2 else src.stem
out = src.with_suffix(".pdf")
body = markdown.markdown(src.read_text(encoding="utf-8"), extensions=["tables", "fenced_code"])
css = """
@page { size: A4; margin: 16mm 16mm 17mm 16mm;
  @bottom-center { content: "%s · " counter(page) " / " counter(pages); font-size: 8pt; color: #8a96a5; } }
body { font-family: "DejaVu Sans", sans-serif; font-size: 9pt; line-height: 1.42; color: #1d2733; }
h1 { font-size: 17pt; color: #1f4e79; margin: 0 0 4pt; }
h2 { font-size: 12pt; color: #1f4e79; border-bottom: 1.5px solid #1f4e79; padding-bottom: 2pt; margin: 13pt 0 5pt; }
h3 { font-size: 10pt; color: #1f4e79; margin: 9pt 0 3pt; }
p { margin: 0 0 5pt; } ul, ol { margin: 0 0 5pt; padding-left: 15pt; } li { margin-bottom: 2pt; }
code { font-family: "DejaVu Sans Mono", monospace; font-size: 8pt; background: #f1f4f8; padding: 0 2px; }
pre { background: #f1f4f8; padding: 5pt; font-size: 7.8pt; white-space: pre-wrap; }
pre code { background: none; padding: 0; }
table { border-collapse: collapse; width: 100%%; margin: 4pt 0 8pt; font-size: 8pt; page-break-inside: auto; }
tr { page-break-inside: avoid; }
th { background: #1f4e79; color: #fff; text-align: left; padding: 3pt 4pt; }
td { border: 1px solid #d5dce5; padding: 3pt 4pt; vertical-align: top; }
tr:nth-child(even) td { background: #f7f9fc; }
img { max-width: 100%%; max-height: 120mm; display: block; margin: 5pt auto; border: 1px solid #e3e8ef; }
""" % footer
html = f"<html><head><meta charset='utf-8'><style>{css}</style></head><body>{body}</body></html>"
doc = weasyprint.HTML(string=html, base_url=str(src.parent) + "/").render()
doc.write_pdf(out)
print(out, len(doc.pages), "pages")
