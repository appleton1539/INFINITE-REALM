#!/usr/bin/env python3
"""Guard the redesign branch against accidental removal of existing UI hooks."""
from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

ID_RE = re.compile(r"""\bid\s*=\s*["']([^"']+)["']""", re.IGNORECASE)
SECTION_RE = re.compile(
    r"""<section\b(?=[^>]*\bid\s*=\s*["']([^"']+)["'])[^>]*>""",
    re.IGNORECASE,
)
FUNCTION_RE = re.compile(
    r"""(?:async\s+)?function\s+([A-Za-z_$][\w$]*)\s*\("""
)


def fail(message: str) -> None:
    print(f"FAIL: {message}", file=sys.stderr)
    raise SystemExit(1)


def read_base_file(ref: str, path: str) -> str:
    try:
        return subprocess.check_output(
            ["git", "show", f"{ref}:{path}"], text=True, encoding="utf-8"
        )
    except subprocess.CalledProcessError:
        fail(f"cannot read {path} from base ref {ref}")
    raise AssertionError("unreachable")


def count_tag(source: str, tag: str) -> int:
    return len(re.findall(rf"<{tag}\b", source, re.IGNORECASE))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-ref", default="origin/main")
    args = parser.parse_args()

    current_path = Path("index.html")
    create_page_path = Path("create-instance.html")
    create_script_path = Path("scripts/create-instance.js")
    css_path = Path("styles/redesign.css")
    if not current_path.is_file() or not css_path.is_file():
        fail("index.html or styles/redesign.css is missing")

    base = read_base_file(args.base_ref, "index.html")
    current = current_path.read_text(encoding="utf-8")
    moved_page = create_page_path.read_text(encoding="utf-8") if create_page_path.is_file() else ""
    moved_script = create_script_path.read_text(encoding="utf-8") if create_script_path.is_file() else ""
    current_ui = "\n".join((current, moved_page))
    current_code = "\n".join((current, moved_script))
    css = css_path.read_text(encoding="utf-8")

    base_ids = ID_RE.findall(base)
    current_ids = ID_RE.findall(current_ui)
    duplicates = sorted({
        value
        for source in (current, moved_page)
        for value in set(ID_RE.findall(source))
        if ID_RE.findall(source).count(value) > 1
    })
    dynamic_id_prefixes = {
        prefix
        for prefix, marker in {
            "aiRoomKey-": 'id="aiRoomKey-${safe(instance.id)}"',
        }.items()
        if marker in current
    }
    intentionally_replaced_ids = {
        "instanceGmNote-",
        "instancePlayerViewBtn",
        "instanceGmViewBtn",
        "gmInstanceManagementCard",
        "gmInstanceManagement",
    }
    missing_ids = sorted(
        (set(base_ids) - set(current_ids)) - dynamic_id_prefixes - intentionally_replaced_ids
    )
    if missing_ids:
        fail("existing HTML IDs were removed: " + ", ".join(missing_ids[:20]))
    if duplicates:
        fail("duplicate HTML IDs: " + ", ".join(duplicates[:20]))

    base_sections = SECTION_RE.findall(base)
    current_sections = SECTION_RE.findall(current)
    missing_sections = sorted(set(base_sections) - set(current_sections))
    if missing_sections:
        fail("existing page sections were removed: " + ", ".join(missing_sections))

    base_functions = set(FUNCTION_RE.findall(base))
    current_functions = set(FUNCTION_RE.findall(current_code))
    intentional_replacements = {
        "irNormalizeRelayUrl",  # removed with the central Relay endpoint validator
        "irStoryRelayRequest",  # replaced by authenticated Supabase RPC calls
        "loadGmInstanceManagement",  # moved into the private instance room roster
    }
    missing_functions = sorted((base_functions - current_functions) - intentional_replacements)
    if missing_functions:
        fail("existing JavaScript functions were removed: " + ", ".join(missing_functions[:20]))

    intentional_control_reductions = {"input": 1}
    for tag in ("input", "select", "textarea"):
        before, after = count_tag(base, tag), count_tag(current_ui, tag)
        allowed_reduction = intentional_control_reductions.get(tag, 0)
        if after < before - allowed_reduction:
            fail(f"{tag} controls decreased from {before} to {after}")

    if "./styles/redesign.css" not in current:
        fail("redesign stylesheet is not linked from index.html")

    if "terms.html" in base and "terms.html" not in current:
        fail("existing terms page link is missing")

    if css.count("{") != css.count("}"):
        fail("redesign CSS braces are unbalanced")

    print(
        "PASS: redesign integrity guard — "
        f"{len(base_sections)} existing sections, "
        f"{len(set(base_ids) - set(missing_ids))} existing IDs retained, "
        f"{len(base_functions) - len(intentional_replacements)} existing functions retained; "
        f"{count_tag(current_ui, 'input')} inputs, "
        f"{count_tag(current_ui, 'select')} selects, "
        f"{count_tag(current_ui, 'textarea')} textareas across the main and moved creation pages."
    )
    print("PASS: no duplicate IDs; stylesheet linked; CSS braces balanced.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
