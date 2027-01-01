"""Fit an upstream patch of rust_backend/Cargo.toml to FetchF's workspace.

FetchF keeps fewer crates than Mornye, so its [workspace] members and
exclude lines differ and upstream hunks on them never apply. This drops
those hunks, and added lines that point at a crate or vendored package
FetchF doesn't have, then prints the patch to apply with --recount.
The names it left out go to stderr, one per line.

Usage: trim-cargo-patch.py PATCH
"""
import os
import re
import sys

text = open(sys.argv[1], encoding="utf-8").read()
head, _, body = text.partition("\n@@")
hunks = ["@@" + h for h in body.split("\n@@")] if body else []
kept = []
left_out = set()
# Packages FetchF lacks that the patch adds by path, so their release
# profiles go too.
missing = {
    m.group(1)
    for m in re.finditer(r'^\+\s*([\w-]+)\s*=\s*\{.*path\s*=\s*"((?:crates|vendor)/[^"]+)"', text, re.M)
    if not os.path.exists(os.path.join("rust_backend", m.group(2)))
}
workspace_line = re.compile(r"^[-+ ](members|exclude)\s*=")
path_line = re.compile(r'^\+\s*([\w-]+)\s*=\s*\{.*path\s*=\s*"((?:crates|vendor)/[^"]+)"')
profile_line = re.compile(r"^\+\[profile\.release\.package\.([\w-]+)\]")
for hunk in hunks:
    lines = hunk.split("\n")
    if any(workspace_line.match(l) and l[0] in "+-" for l in lines[1:]):
        for l in lines[1:]:
            m = re.search(r'"crates/([\w-]+)"', l)
            if l.startswith("+") and m and not os.path.isdir(f"rust_backend/crates/{m.group(1)}"):
                left_out.add(f"crates/{m.group(1)}")
        continue
    out = [lines[0]]
    skip_profile = False
    for l in lines[1:]:
        m = path_line.match(l)
        if m and not os.path.exists(os.path.join("rust_backend", m.group(2))):
            left_out.add(m.group(2))
            # A comment line added just above it belongs to it.
            while len(out) > 1 and out[-1].startswith("+#"):
                out.pop()
            continue
        p = profile_line.match(l)
        if p:
            crate = p.group(1)
            skip_profile = crate in missing or (crate.startswith("mornye-") and not os.path.isdir(
                f"rust_backend/crates/{crate[len('mornye-'):]}"))
            if skip_profile:
                left_out.add(f"profile for {crate}")
                continue
        elif skip_profile and l.startswith("+"):
            if l.strip() == "+":
                skip_profile = False
            continue
        else:
            skip_profile = False
        out.append(l)
    if any(l.startswith(("+", "-")) for l in out[1:]):
        kept.append("\n".join(out))
for name in sorted(left_out):
    print(name, file=sys.stderr)
if kept:
    sys.stdout.write(head + "\n" + "\n".join(kept).rstrip("\n") + "\n")
