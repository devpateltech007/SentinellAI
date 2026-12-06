"""Render the report figures to PNG for Google Docs (which cannot insert SVG).

Run from this folder with the ComplianceLens virtual environment (it has Playwright):

    ../compliance-lens/.venv/bin/python render.py            # every figure
    ../compliance-lens/.venv/bin/python render.py fig-2-1    # one figure

Each src/<name>.html is drawn in Chromium and its #fig element saved as <name>.png at
3x scale, so it stays sharp at full page width in print. SVG charts listed in SVGS are
wrapped in a page and saved the same way.
"""

import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

HERE = Path(__file__).resolve().parent
SRC = HERE / "src"
DOCS = HERE.parent / "compliance-lens" / "docs" / "figures"

# Existing matplotlib charts from the experiment write-up -> figure names.
SVGS = {
    "fig-7-1-accuracy-by-rule": DOCS / "accuracy-by-rule.svg",
    "fig-7-3-false-pass-fail": DOCS / "false-pass-fail.svg",
    "fig-7-4-review-by-kind": DOCS / "review-by-kind.svg",
}

IMAGES = HERE.parent / "compliance-lens" / "docs" / "images"

# Dashboard screenshots (from the made-up "Example Labs" audit, so no real account data):
# figure name -> (file, crop box in pixels or None for the whole picture).
SCREENSHOTS = {
    "fig-4-1-dashboard-results": (IMAGES / "dashboard-results.png", None),
    "fig-4-2-review-queue": (IMAGES / "dashboard-queue.png", (0, 0, 1280, 450)),
    "fig-5-1-rule-detail": (IMAGES / "dashboard-detail.png", (0, 0, 1280, 1445)),
}

# The audit report's cover: the top of the sample report, down to its disclaimer box.
REPORT = HERE.parent / "compliance-lens" / "docs" / "sample-report.html"
COVER = "fig-4-3-report-cover"

SVG_PAGE = """<!doctype html><meta charset="utf-8">
<style>html,body{{margin:0;background:#fff}}#fig{{display:inline-block}}
#fig img{{display:block;width:{width}px}}</style>
<div id="fig"><img src="{src}"></div>"""


def shoot(page, url: str, out: Path) -> None:
    page.goto(url)
    page.wait_for_load_state("networkidle")
    page.locator("#fig").screenshot(path=str(out))
    print("wrote", out.name)


def framed(name: str, src: Path, box) -> None:
    """Crop a screenshot and give it a thin grey frame so it stands out on a white page."""
    from PIL import Image, ImageOps

    img = Image.open(src).convert("RGB")
    if box:
        img = img.crop(box)
    ImageOps.expand(img, border=2, fill=(201, 200, 191)).save(HERE / f"{name}.png")
    print("wrote", f"{name}.png")


def cover(browser) -> None:
    page = browser.new_page(device_scale_factor=3, viewport={"width": 900, "height": 1200})
    page.goto(REPORT.as_uri())
    bottom = page.evaluate(
        """() => {
          const el = [...document.querySelectorAll('p, div, aside, blockquote')]
            .find(e => e.textContent.trim().startsWith('This report supports an auditor'));
          return el.getBoundingClientRect().bottom;
        }"""
    )
    page.screenshot(path=str(HERE / f"{COVER}.png"), clip={"x": 0, "y": 0, "width": 900, "height": bottom + 18})
    page.close()
    print("wrote", f"{COVER}.png")


def scale_of(html: Path) -> float:
    """A figure may ask for its own scale: <meta name="scale" content="2">."""
    import re

    m = re.search(r'<meta name="scale" content="([0-9.]+)">', html.read_text())
    return float(m.group(1)) if m else 3


def main(only: list[str]) -> None:
    with sync_playwright() as p:
        browser = p.chromium.launch()
        for html in sorted(SRC.glob("*.html")):
            if html.name.startswith(".") or (only and html.stem not in only):
                continue
            page = browser.new_page(device_scale_factor=scale_of(html), viewport={"width": 1400, "height": 1000})
            shoot(page, html.as_uri(), HERE / f"{html.stem}.png")
            page.close()
        page = browser.new_page(device_scale_factor=3, viewport={"width": 1400, "height": 1000})
        for name, svg in SVGS.items():
            if only and name not in only:
                continue
            wrapper = SRC / f".{name}.wrap.html"
            wrapper.write_text(SVG_PAGE.format(src=svg.as_uri(), width=900))
            shoot(page, wrapper.as_uri(), HERE / f"{name}.png")
            wrapper.unlink()
        for name, (src, box) in SCREENSHOTS.items():
            if not only or name in only:
                framed(name, src, box)
        if not only or COVER in only:
            cover(browser)
        browser.close()


if __name__ == "__main__":
    main(sys.argv[1:])
