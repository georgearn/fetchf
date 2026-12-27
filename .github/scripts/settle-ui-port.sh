#!/usr/bin/env bash
# After port-upstream.sh, make the ported look build in FetchF.
#
# Upstream's widgets and screens lean on each other and on code FetchF
# removed. Until `flutter analyze lib` is clean, this:
# - adds strings the new code uses from upstream's ARB files,
# - adds new upstream files the new code imports (never files that
#   FetchF removed),
# - backs out each ported look file that still has errors, or that a
#   file with errors imports, to FetchF's version from before the sync.
# What was backed out is listed in $REPORT, so nothing drops silently.
#
# Env: START (FetchF before the sync), BASE (upstream at the last
# sync), UPSTREAM_REF, REPORT. Needs flutter on PATH. Exit 1 when the
# errors aren't in ported files, so a person has to look.
set -euo pipefail

upstream_ref=${UPSTREAM_REF:-upstream/main}
report=${REPORT:-/dev/stdout}
tmp=${RUNNER_TEMP:-/tmp}
mapfile -t ui_paths < <(grep -v '^[[:space:]]*\(#\|$\)' .github/upstream-ui-paths.txt)

touched="$tmp/ui-touched.txt"
git diff --name-only "$START" HEAD -- "${ui_paths[@]}" > "$touched"
backed=()
removed_needed=()

back_out() {
  local f=$1
  if git cat-file -e "$START:$f" 2>/dev/null; then
    git checkout --quiet "$START" -- "$f"
  else
    git rm --quiet -f -- "$f" 2>/dev/null || rm -f -- "$f"
  fi
  sed -i "\#^$f\$#d" "$touched"
  backed+=("- \`$f\`")
}

# The files of $1's Dart library: its owner and every part of it.
library_files() {
  local f=$1 dir owner p
  dir=$(dirname "$f")
  owner=$(sed -nE "s/^part of '([^']+)';/\1/p" "$f" | head -1)
  if [ -n "$owner" ]; then owner=$(realpath -m --relative-to=. "$dir/$owner"); else owner=$f; fi
  [ -f "$owner" ] || return 0
  echo "$owner"
  for p in $(sed -nE "s/^part '([^']+)';/\1/p" "$owner"); do
    realpath -m --relative-to=. "$(dirname "$owner")/$p"
  done
}

for round in $(seq 1 40); do
  flutter analyze --no-fatal-infos --no-fatal-warnings lib > "$tmp/analyze.log" 2>&1 || true
  errors=$(grep -c 'error •' "$tmp/analyze.log" || true)
  echo "Round $round: $errors errors"
  [ "$errors" = 0 ] && break

  # Strings the new code asks for.
  if python3 .github/scripts/add-upstream-strings.py "$tmp/analyze.log" "$upstream_ref"; then
    dart scripts/gen_l10n.dart > /dev/null
    continue
  fi

  # New upstream files the new code imports.
  added=0
  for f in $(grep -oE "Target of URI doesn't exist: 'package:mornye/[^']+'" "$tmp/analyze.log" \
      | sed -E "s#.*package:mornye/#lib/#; s#'\$##" | sort -u); do
    if git cat-file -e "$BASE:$f" 2>/dev/null; then
      removed_needed+=("\`$f\`")
      continue
    fi
    grep -qxF -- "- \`$f\`" <(printf '%s\n' "${backed[@]:-}") && continue
    if git cat-file -e "$upstream_ref:$f" 2>/dev/null; then
      mkdir -p "$(dirname "$f")"
      git show "$upstream_ref:$f" > "$f"
      git add -- "$f"
      echo "$f" >> "$touched"
      added=$((added + 1))
    fi
  done
  [ "$added" -gt 0 ] && continue

  # Back out ported files with errors, and ported files that a file
  # with errors imports.
  culprits=()
  for f in $(grep 'error •' "$tmp/analyze.log" | awk -F' • ' '{print $(NF-1)}' | cut -d: -f1 | sort -u); do
    if grep -qxF "$f" "$touched"; then
      culprits+=("$f")
    else
      # What it imports, and the library its parts share (part / part of).
      for i in $(grep -oE "package:mornye/[^']+" "$f" | sed 's#package:mornye/#lib/#') \
          $(library_files "$f"); do
        grep -qxF "$i" "$touched" && culprits+=("$i")
      done
    fi
  done
  if [ "${#culprits[@]}" -eq 0 ]; then
    {
      echo; echo "### The ported look doesn't build"
      echo "These errors aren't in files the sync changed, so nothing was pushed:"
      echo '```'; grep 'error •' "$tmp/analyze.log" | head -20; echo '```'
    } >> "$report"
    exit 1
  fi
  for f in $(printf '%s\n' "${culprits[@]}" | sort -u); do back_out "$f"; done
done

if [ "$errors" != 0 ]; then
  { echo; echo "### The ported look doesn't build"; echo "Still $errors errors after 40 rounds; nothing was pushed."; } >> "$report"
  exit 1
fi

# Drop new upstream Dart files that nothing here uses, as when only a
# file FetchF removed needed them. Repeat, since one can free another.
while :; do
  dropped=0
  for f in $(git diff --name-only --diff-filter=A "$START" HEAD -- 'lib/*.dart'; git ls-files --others --exclude-standard -- 'lib/*.dart'); do
    [ -f "$f" ] || continue
    name=$(basename "$f")
    if ! grep -rqE "package:mornye/${f#lib/}|['/]$name'" lib --include='*.dart' --exclude="$name"; then
      git rm --quiet -f -- "$f" 2>/dev/null || rm -f -- "$f"
      dropped=$((dropped + 1))
    fi
  done
  [ "$dropped" = 0 ] && break
done

git add -A lib third_party assets 2>/dev/null || true
if ! git diff --cached --quiet; then
  git commit --quiet -m "style: Fit upstream look changes to FetchF" \
    -m "Strings and new files the ported widgets and screens use, with the changes that don't build in FetchF backed out."
fi

if [ "${#backed[@]}" -gt 0 ] || [ "${#removed_needed[@]}" -gt 0 ]; then
  {
    echo; echo "### Look changes backed out because they don't build in FetchF"
    echo "They need code FetchF removed (player, history, backup, transfer...) or a change it doesn't have yet."
    printf '%s\n' "${backed[@]}" | sort -u
    if [ "${#removed_needed[@]}" -gt 0 ]; then
      echo; echo "Removed FetchF files they asked for: $(printf '%s\n' "${removed_needed[@]}" | sort -u | paste -sd' ' -)"
    fi
  } >> "$report"
fi
