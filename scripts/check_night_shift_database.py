"""Read-only inventory. Historical findings are reported without modifying migrations."""
from collections import defaultdict
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
migrations = sorted((root / "supabase/migrations").glob("*.sql"))
patches = sorted((root / "supabase/patches").glob("*.sql"))
versions = defaultdict(list)
definitions = defaultdict(list)
for path in migrations + patches:
    if path in migrations:
        match = re.match(r"(\d+)_", path.name)
        if match:
            versions[match.group(1)].append(path.name)
    sql = path.read_text(encoding="utf8")
    for name in re.findall(r"create\s+(?:or\s+replace\s+)?function\s+(?:public\.)?([\w]+)\s*\(", sql, re.I):
        definitions[name.lower()].append(path)
calls = set()
for path in [*root.glob("*.html"), *(root / "scripts").glob("*.js")]:
    calls.update(re.findall(r"\.rpc\(\s*['\"]([\w]+)['\"]", path.read_text(encoding="utf8")))
print(f"migrations={len(migrations)} patches={len(patches)} literal_rpc={len(calls)}")
for version, files in versions.items():
    if len(files) > 1:
        print("DUPLICATE", version, ", ".join(files))
for name in sorted(calls):
    paths = definitions.get(name, [])
    if not paths:
        print("MISSING", name)
    elif not any(p in migrations for p in paths):
        print("PATCH_ONLY", name)
for path in migrations:
    if "pg_get_functiondef" in path.read_text(encoding="utf8").lower():
        print("DYNAMIC_FUNCTION_DEFINITION", path.name)
