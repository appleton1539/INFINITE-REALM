#!/usr/bin/env python3
"""Extract inline JavaScript from the static site and syntax-check it with Node.js.

This intentionally performs syntax validation only; browser APIs and Supabase calls
are not executed in CI.
"""
from __future__ import annotations

import argparse
import re
import subprocess
import tempfile
from pathlib import Path


SCRIPT_RE = re.compile(
    r"<script\b(?P<attrs>[^>]*)>(?P<body>[\s\S]*?)</script\s*>",
    re.IGNORECASE,
)
MODULE_RE = re.compile(r"""\btype\s*=\s*["']module["']""", re.IGNORECASE)
SRC_RE = re.compile(r"""\bsrc\s*=""", re.IGNORECASE)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("html_file", nargs="?", default="index.html")
    args = parser.parse_args()

    html_path = Path(args.html_file)
    if not html_path.is_file():
        raise SystemExit(f"ERROR: HTML file not found: {html_path}")

    html = html_path.read_text(encoding="utf-8")
    blocks = list(SCRIPT_RE.finditer(html))
    if not blocks:
        raise SystemExit("ERROR: no inline script blocks found")

    failures = []
    with tempfile.TemporaryDirectory(prefix="ir-js-check-") as temp_dir:
        temp_path = Path(temp_dir)
        for index, match in enumerate(blocks, start=1):
            body = match.group("body")
            if SRC_RE.search(match.group("attrs")):
                continue
            if not body.strip():
                failures.append(f"script #{index}: empty inline script")
                continue

            is_module = bool(MODULE_RE.search(match.group("attrs")))
            suffix = ".mjs" if is_module else ".js"
            source_path = temp_path / f"inline-{index}{suffix}"
            source_path.write_text(body, encoding="utf-8")

            result = subprocess.run(
                ["node", "--check", str(source_path)],
                text=True,
                capture_output=True,
                check=False,
            )
            if result.returncode:
                failures.append(
                    f"script #{index} ({'module' if is_module else 'classic'}):\n"
                    f"{result.stdout}{result.stderr}"
                )
            else:
                print(
                    f"PASS: script #{index} "
                    f"({'module' if is_module else 'classic'}, {len(body)} chars)"
                )

    if failures:
        print("\n".join(failures))
        return 1

    print(f"PASS: syntax checked {len(blocks)} inline script blocks in {html_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
