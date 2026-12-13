#!/usr/bin/env bash
# Port upstream Mornye commits that touch the fetching code into FetchF.
#
# FetchF removed most of Mornye (player, Cast, Link, desktop...), so a
# plain merge would bring those back. Instead each new upstream commit
# that touches a path in .github/upstream-watch-paths.txt is applied
# here with only its changes to those paths, as one local commit.
# Commits about the removed converter are skipped.
#
# Starts from the upstream commit in .github/upstream-synced (or the
# merge base) and records the new upstream head there when done.
#
# Outputs (GITHUB_OUTPUT): changed=true|false, conflict=true|false,
# rust=true|false, dart=true|false. Writes a Markdown report to $REPORT.
# Exit 0 when the work tree is ready to push or nothing changed; exit 1
# on a conflict, after resetting the branch to where it started.
set -euo pipefail

upstream_ref=${UPSTREAM_REF:-upstream/main}
paths_file=.github/upstream-watch-paths.txt
synced_file=.github/upstream-synced
report=${REPORT:-/dev/stdout}
out=${GITHUB_OUTPUT:-/dev/null}
tmp=${RUNNER_TEMP:-/tmp}
skip_re='convert|conversion|dither|transcod'

start=$(git rev-parse HEAD)
head=$(git rev-parse "$upstream_ref")
if [ -s "$synced_file" ]; then
  base=$(tr -d '[:space:]' < "$synced_file")
else
  base=$(git merge-base HEAD "$upstream_ref")
fi
mapfile -t paths < <(grep -v '^[[:space:]]*\(#\|$\)' "$paths_file")

if [ "$base" = "$head" ]; then
  echo "Up to date with upstream \`${head:0:9}\`." > "$report"
  { echo "changed=false"; echo "conflict=false"; echo "rust=false"; echo "dart=false"; } >> "$out"
  exit 0
fi

mapfile -t commits < <(git rev-list --reverse --topo-order --no-merges \
  "$base..$head" -- "${paths[@]}")

ported=()
skipped=()
for c in "${commits[@]}"; do
  subject=$(git log -1 --format=%s "$c")
  line="- \`${c:0:9}\` $subject"
  if grep -qiE "$skip_re" <<<"$subject"; then
    skipped+=("$line (converter, removed here)")
    continue
  fi

  git diff --binary "$c^" "$c" -- "${paths[@]}" > "$tmp/port.patch"
  if ! git apply --3way --index "$tmp/port.patch" 2> "$tmp/apply.err"; then
    files=$(git diff --name-only --diff-filter=U; grep -oE 'error: [^:]+: patch does not apply' "$tmp/apply.err" \
      | sed -E 's/error: (.*): patch does not apply/\1/' || true)
    {
      echo "Upstream commit \`${c:0:9}\` doesn't apply to FetchF, so nothing was pushed."
      echo
      echo "**$subject**"
      echo
      echo "Files to port by hand:"
      printf '%s\n' "$files" | sort -u | sed '/^$/d; s/^/- `/; s/$/`/'
      echo
      echo "Upstream commit: https://github.com/mornyeapp/Mornye/commit/$c"
      if [ "${#ported[@]}" -gt 0 ]; then
        echo
        echo "These applied cleanly before it and were dropped with it:"
        printf '%s\n' "${ported[@]}"
      fi
      echo
      echo "After porting by hand, write \`${c}\` into \`$synced_file\` and the next run goes on from there."
    } > "$report"
    git reset --quiet --hard "$start"
    { echo "changed=false"; echo "conflict=true"; echo "rust=false"; echo "dart=false"; } >> "$out"
    exit 1
  fi

  if git diff --cached --quiet; then
    skipped+=("$line (already here)")
    continue
  fi
  GIT_AUTHOR_NAME=$(git log -1 --format=%an "$c") \
  GIT_AUTHOR_EMAIL=$(git log -1 --format=%ae "$c") \
  GIT_AUTHOR_DATE=$(git log -1 --format=%aI "$c") \
    git commit --quiet -m "$subject" \
      -m "Ported from mornyeapp/Mornye@$c, fetching paths only."
  ported+=("$line")
done

echo "$head" > "$synced_file"
git add "$synced_file"
git commit --quiet -m "chore: Record upstream sync at ${head:0:9}"

changed_files=$(git diff --name-only "$start" HEAD)
rust=false; dart=false
grep -q '^rust_backend/' <<<"$changed_files" && rust=true
grep -qE '^(lib|test)/' <<<"$changed_files" && dart=true
{ echo "changed=true"; echo "conflict=false"; echo "rust=$rust"; echo "dart=$dart"; } >> "$out"

{
  echo "Upstream \`${base:0:9}\`..\`${head:0:9}\`: **${#ported[@]}** commit(s) ported."
  if [ "${#ported[@]}" -gt 0 ]; then echo; echo "### Ported"; printf '%s\n' "${ported[@]}"; fi
  if [ "${#skipped[@]}" -gt 0 ]; then echo; echo "### Skipped"; printf '%s\n' "${skipped[@]}"; fi
} > "$report"
