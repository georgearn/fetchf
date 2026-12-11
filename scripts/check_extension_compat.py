#!/usr/bin/env python3
"""Check that FetchF can still run the extensions it fetches with.

Extensions declare the app version and runtime features they need
(minAppVersion, requiredRuntimeFeatures). FetchF refuses an extension
whose needs are above what it reports, so when Mornye moves on and
extension authors follow, fetching stops working here. This script
compares FetchF with three things:

1. Upstream Mornye: its app version and SUPPORTED_RUNTIME_FEATURES at
   the given git ref and its newest release tag.
2. The registries listed in .github/extension-registries.txt: each
   JavaScript extension's min_app_version, and the minAppVersion and
   requiredRuntimeFeatures in its package's manifest.json.

It writes a Markdown report and exits 1 when an extension can't run
here, or 2 when upstream is ahead in a way extensions are likely to
follow. Standard library only.
"""

from __future__ import annotations

import argparse
import io
import json
import re
import subprocess
import sys
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP_INFO = "lib/constants/app_info.dart"
ENVIRONMENT = "rust_backend/crates/extensions/src/environment.rs"
MAX_PACKAGE_BYTES = 64 << 20
USER_AGENT = "fetchf-extension-compat-check"


def version_parts(version: str) -> list[int]:
    """Mirror compare_versions in environment.rs: non-numbers count as 0."""
    parts = []
    for part in version.strip().removeprefix("v").split("."):
        try:
            parts.append(int(part))
        except ValueError:
            parts.append(0)
    return parts


def newer(first: str, second: str) -> bool:
    """True when version first is above version second."""
    left, right = version_parts(first), version_parts(second)
    width = max(len(left), len(right))
    left += [0] * (width - len(left))
    right += [0] * (width - len(right))
    return left > right


def app_version(text: str) -> str:
    match = re.search(r"static\s+const\s+String\s+version\s*=\s*'([^']+)'", text)
    if not match:
        raise ValueError(f"no version in {APP_INFO}")
    return match.group(1)


def runtime_features(text: str) -> dict[str, int]:
    start = text.find("SUPPORTED_RUNTIME_FEATURES")
    end = text.find(".collect()", start)
    if start < 0 or end < 0:
        raise ValueError(f"no SUPPORTED_RUNTIME_FEATURES in {ENVIRONMENT}")
    pairs = re.findall(r'\(\s*"([^"]+)"\s*,\s*(\d+)\s*\)', text[start:end])
    return {name: int(version) for name, version in pairs}


def git_show(ref: str, path: str) -> str:
    return subprocess.run(
        ["git", "show", f"{ref}:{path}"],
        cwd=ROOT, check=True, capture_output=True, text=True,
    ).stdout


def latest_release(remote: str) -> str:
    output = subprocess.run(
        ["git", "ls-remote", "--tags", "--refs", remote, "v*"],
        cwd=ROOT, check=True, capture_output=True, text=True,
    ).stdout
    tags = [line.split("refs/tags/", 1)[1] for line in output.splitlines()]
    tags = [tag for tag in tags if re.fullmatch(r"v\d+(\.\d+)*", tag)]
    return max(tags, key=version_parts, default="")


def fetch(url: str, limit: int) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=60) as response:
        body = response.read(limit + 1)
    if len(body) > limit:
        raise ValueError(f"larger than {limit} bytes")
    return body


def registry_url(entry: str) -> str:
    """Resolve a registry the way the app does (repository/urls.rs)."""
    entry = entry.strip()
    if "raw.githubusercontent.com" in entry:
        return entry
    match = re.match(r"https?://github\.com/([^/]+)/([^/?#]+)", entry)
    if match:
        owner, repository = match.group(1), match.group(2).removesuffix(".git")
        return f"https://raw.githubusercontent.com/{owner}/{repository}/HEAD/registry.json"
    return entry


def first(entry: dict, *keys: str) -> str:
    for key in keys:
        value = entry.get(key)
        if isinstance(value, str) and value.strip():
            return value.strip()
    return ""


def feature_gaps(required: list, provided: dict[str, int]) -> list[str]:
    """Mirror validate_gates: name or name@version, version defaults to 1."""
    gaps = []
    for raw in required or []:
        name = str(raw).strip()
        if not name:
            continue
        wanted = 1
        if "@" in name:
            feature, _, version = name.rpartition("@")
            if feature:
                name = feature
                wanted = int(version) if version.isdigit() and int(version) > 0 else 1
        have = provided.get(name)
        if have is None:
            gaps.append(f"runtime feature `{name}` is missing")
        elif have < wanted:
            gaps.append(f"runtime feature `{name}@{wanted}` (FetchF has @{have})")
    return gaps


def check_registry(entry: str, version: str, features: dict[str, int]):
    """Return (checked count, list of problem lines, list of error lines)."""
    url = registry_url(entry)
    try:
        registry = json.loads(fetch(url, 8 << 20).decode("utf-8", "replace"))
    except Exception as error:  # noqa: BLE001 - reported, not fatal
        return 0, [f"- Registry `{entry}` could not be read ({error})"], []
    problems, errors, checked = [], [], 0
    for item in registry.get("extensions") or []:
        if not isinstance(item, dict):
            continue
        runtime = first(item, "runtime")
        if runtime and runtime.lower() != "javascript":
            continue
        checked += 1
        name = first(item, "display_name", "displayName", "name", "id") or "?"
        label = f"{name} {first(item, 'version')}".strip()
        gaps = []
        listed = first(item, "min_app_version", "minAppVersion")
        if listed and newer(listed, version):
            gaps.append(f"app {listed} (registry)")
        download = first(item, "download_url", "downloadUrl")
        if download:
            try:
                package = zipfile.ZipFile(io.BytesIO(fetch(download, MAX_PACKAGE_BYTES)))
                manifest = json.loads(package.read("manifest.json").decode("utf-8", "replace"))
                needed = first(manifest, "minAppVersion")
                if needed and newer(needed, version):
                    gaps.append(f"app {needed} (manifest)")
                gaps += feature_gaps(manifest.get("requiredRuntimeFeatures"), features)
            except Exception as error:  # noqa: BLE001 - reported, not fatal
                errors.append(f"`{label}` from `{entry}`: package not checked ({error})")
        if gaps:
            problems.append(f"- **{label}** from `{entry}` needs " + "; ".join(gaps))
    return checked, problems, errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--upstream-ref", default="upstream/main")
    parser.add_argument("--upstream-remote", default="upstream")
    parser.add_argument("--registries", default=".github/extension-registries.txt")
    parser.add_argument("--report", default="extension-compat.md")
    args = parser.parse_args()

    version = app_version((ROOT / APP_INFO).read_text())
    features = runtime_features((ROOT / ENVIRONMENT).read_text())

    up_version = app_version(git_show(args.upstream_ref, APP_INFO))
    up_features = runtime_features(git_show(args.upstream_ref, ENVIRONMENT))
    release = latest_release(args.upstream_remote)

    ahead = []
    for label, other in ((f"`{args.upstream_ref}`", up_version), (f"release `{release}`", release)):
        if other and newer(other, version):
            ahead.append(f"- Mornye {label} reports app **{other}**; FetchF reports **{version}**.")
    for name, wanted in sorted(up_features.items()):
        have = features.get(name)
        if have is None:
            ahead.append(f"- Mornye provides runtime feature `{name}@{wanted}`; FetchF does not have it.")
        elif have < wanted:
            ahead.append(f"- Mornye provides runtime feature `{name}@{wanted}`; FetchF has `@{have}`.")

    registries = []
    path = ROOT / args.registries
    if path.exists():
        registries = [
            line.strip() for line in path.read_text().splitlines()
            if line.strip() and not line.lstrip().startswith("#")
        ]
    checked, problems, errors = 0, [], []
    for entry in registries:
        count, found, failed = check_registry(entry, version, features)
        checked += count
        problems += found
        errors += failed

    lines = [
        f"FetchF reports app **{version}** with {len(features)} runtime features "
        f"to extensions (`{APP_INFO}`, `{ENVIRONMENT}`).",
        "",
    ]
    if problems:
        lines += ["### Extensions or registries FetchF can no longer use", *problems, ""]
    if ahead:
        lines += [
            "### Mornye is ahead",
            "Extension authors follow Mornye, so these gaps tend to become",
            "extensions that FetchF refuses. Port the runtime change from",
            "`rust_backend/crates/extensions` and raise `AppInfo.version`",
            "only once FetchF provides everything that version promises.",
            *ahead,
            "",
        ]
    if errors:
        lines += ["### Not checked", *(f"- {line}" for line in errors), ""]
    if registries:
        lines.append(f"Checked {checked} extension(s) in {len(registries)} registr{'y' if len(registries) == 1 else 'ies'}.")
    else:
        lines.append(f"No registries listed in `{args.registries}`, so no extension was checked.")
    if not problems and not ahead:
        lines.insert(2, "Everything checked can run here.\n")

    report = "\n".join(lines) + "\n"
    Path(args.report).write_text(report)
    print(report)
    if problems:
        return 1
    if ahead:
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
