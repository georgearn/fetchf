"""Add strings the analyzer reports missing, copied from upstream's ARBs.

Usage: add-upstream-strings.py ANALYZE_LOG UPSTREAM_REF
Exits 0 when it added at least one string, 1 otherwise.
"""
import collections
import json
import os
import re
import subprocess
import sys

log = open(sys.argv[1], encoding="utf-8").read()
ref = sys.argv[2]
keys = set(re.findall(
    r"The (?:getter|method) '(\w+)' isn't defined for the type 'AppLocalizations'", log))
added = 0
if keys:
    arb_dir = "lib/l10n/arb"
    for name in sorted(os.listdir(arb_dir)):
        path = f"{arb_dir}/{name}"
        try:
            upstream = json.loads(
                subprocess.check_output(["git", "show", f"{ref}:{path}"], text=True),
                object_pairs_hook=collections.OrderedDict)
        except subprocess.CalledProcessError:
            continue
        with open(path, encoding="utf-8") as f:
            ours = json.load(f, object_pairs_hook=collections.OrderedDict)
        changed = False
        for key in sorted(keys):
            if key in upstream and key not in ours:
                ours[key] = upstream[key]
                if "@" + key in upstream:
                    ours["@" + key] = upstream["@" + key]
                changed = True
                added += 1
        if changed:
            with open(path, "w", encoding="utf-8") as f:
                json.dump(ours, f, ensure_ascii=False, indent=2)
                f.write("\n")
print(f"Strings added: {added}")
sys.exit(0 if added else 1)
