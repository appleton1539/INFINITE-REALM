"""Check local script/style references for the static Pages artifact without deploying."""
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit
import json

root = Path(__file__).resolve().parents[1]
errors = []
checked = 0

class References(HTMLParser):
    def __init__(self, page):
        super().__init__()
        self.page = page

    def handle_starttag(self, tag, attrs):
        global checked
        attrs = dict(attrs)
        value = attrs.get("src") if tag == "script" else (
            attrs.get("href") if tag == "link" and "stylesheet" in (attrs.get("rel") or "").split() else None
        )
        if not value:
            return
        url = urlsplit(value)
        if url.scheme or url.netloc:
            return
        target = (root / unquote(url.path.lstrip("/")) if url.path.startswith("/")
                  else self.page.parent / unquote(url.path)).resolve()
        checked += 1
        if not target.is_relative_to(root) or not target.is_file():
            errors.append(f"{self.page.relative_to(root)}: {value}")

pages = [*root.glob("*.html"), root / "docs/index.html", root / "ai-trpg-slides/index.html"]
for page in pages:
    if page.exists():
        References(page).feed(page.read_text(encoding="utf8"))
json.loads((root / "version.json").read_text(encoding="utf8"))
if errors:
    raise SystemExit("Missing or unsafe local references:\n" + "\n".join(errors))
print(f"PASS: {len(pages)} pages, {checked} local script/style references, valid version.json")
