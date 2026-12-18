"""Render SOMRS_Demo_Guide_AR.html to PDF with Chromium (handles Arabic shaping and RTL).
Usage: python3 docs/demo_guide/build_pdf.py   ->  docs/SOMRS_Demo_Guide_AR.pdf"""
import pathlib, shutil
from playwright.sync_api import sync_playwright

here = pathlib.Path(__file__).resolve().parent
src, out = here / "SOMRS_Demo_Guide_AR.html", here.parent / "SOMRS_Demo_Guide_AR.pdf"
chrome = shutil.which("chromium") or shutil.which("google-chrome")
footer = ('<div style="width:100%;font-size:8px;color:#8a96a5;font-family:DejaVu Sans;'
          'text-align:center;">SOMRS · Demo guide · <span class="pageNumber"></span> / <span class="totalPages"></span></div>')
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=chrome) if chrome else p.chromium.launch()
    page = b.new_page()
    page.goto(src.as_uri(), wait_until="networkidle")
    page.pdf(path=str(out), format="A4", print_background=True, prefer_css_page_size=True,
             display_header_footer=True, header_template="<div></div>", footer_template=footer)
    b.close()
print(out)
