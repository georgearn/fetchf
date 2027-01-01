#!/usr/bin/env bash
# Port upstream Mornye commits into FetchF: the fetching code and the
# app's look.
#
# FetchF removed most of Mornye (player, Cast, Link, desktop...), so a
# plain merge would bring those back. Instead each new upstream commit
# is applied here with only its changes to two sets of paths, as one
# local commit:
#
# - Fetching code (.github/upstream-watch-paths.txt): applied whole; a
#   change that doesn't apply stops the sync for porting by hand.
# - The look (.github/upstream-ui-paths.txt): theme, icons, widgets and
#   screens, file by file. New upstream files come in; files FetchF
#   removed stay out; FetchF's own versions in
#   .github/upstream-ui-keep.txt are never touched. A change that needs
#   a removed file or doesn't fit is listed in the report, and the sync
#   goes on. settle-ui-port.sh then backs out what doesn't build.
#
# Commits about the removed converter are skipped.
#
# Starts from the upstream commit in .github/upstream-synced (or the
# merge base) and records the new upstream head there when done.
#
# Outputs (GITHUB_OUTPUT): changed=true|false, conflict=true|false,
# rust=true|false, dart=true|false, ui=true|false, start=<sha>, base=<sha>. Writes a Markdown report to $REPORT.
# Exit 0 when the work tree is ready to push or nothing changed; exit 1
# on a conflict, after resetting the branch to where it started.
set -euo pipefail

upstream_ref=${UPSTREAM_REF:-upstream/main}
paths_file=.github/upstream-watch-paths.txt
ui_paths_file=.github/upstream-ui-paths.txt
ui_keep_file=.github/upstream-ui-keep.txt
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
mapfile -t ui_paths < <(grep -v '^[[:space:]]*\(#\|$\)' "$ui_paths_file")
mapfile -t ui_keep < <(grep -v '^[[:space:]]*\(#\|$\)' "$ui_keep_file")

if [ "$base" = "$head" ]; then
  echo "Up to date with upstream \`${head:0:9}\`." > "$report"
  { echo "changed=false"; echo "conflict=false"; echo "rust=false"; echo "dart=false"; echo "ui=false"; } >> "$out"
  exit 0
fi
echo "start=$start" >> "$out"
echo "base=$base" >> "$out"

kept=()     # FetchF's own files that upstream changed
missed=()   # upstream look changes that don't fit FetchF's version
removed=()  # upstream look changes in files FetchF removed

is_kept() {
  local f=$1 k
  for k in "${ui_keep[@]}"; do [ "$f" = "$k" ] && return 0; done
  return 1
}

# Apply commit $1's changes to the look, file by file, to the index.
port_ui() {
  local c=$1 short=${1:0:9} st a b f
  while IFS=$'\t' read -r st a b; do
    f=${b:-$a}
    if is_kept "$f" || is_kept "$a"; then
      kept+=("\`$f\`")
      continue
    fi
    case "$st" in
      D)
        [ -e "$a" ] && git rm --quiet -- "$a"
        ;;
      A)
        if [ -e "$f" ]; then
          git diff --quiet --no-index -- <(git show "$c:$f") "$f" 2>/dev/null \
            || missed+=("- \`$f\` ($short, FetchF has its own file there)")
        else
          mkdir -p "$(dirname "$f")"
          git show "$c:$f" > "$f"
          git add -- "$f"
        fi
        ;;
      *)
        # M, or R/C with the old path in $a and the new one in $b.
        if [ ! -e "$a" ]; then
          removed+=("\`$f\`")
          continue
        fi
        git diff --binary -M "$c^" "$c" -- "$a" "$f" > "$tmp/ui.patch"
        if ! git apply --3way --index "$tmp/ui.patch" 2>/dev/null; then
          git reset --quiet -- "$a" "$f" 2>/dev/null || true
          git checkout --quiet HEAD -- "$a" 2>/dev/null || true
          [ "$a" != "$f" ] && rm -f -- "$f"
          missed+=("- \`$f\` ($short)")
        fi
        ;;
    esac
  done < <(git diff --name-status -M "$c^" "$c" -- "${ui_paths[@]}" | awk -F'\t' '{print substr($1,1,1) "\t" $2 "\t" $3}')
}

# When only rust_backend/Cargo.toml stops commit $1, the clash is
# usually the [workspace] lines FetchF trimmed, or a crate it removed.
# Apply the rest, and the Cargo.toml hunks that fit FetchF's workspace.
cargo_notes=()
port_with_trimmed_cargo() {
  local c=$1 failing left
  failing=$( (git diff --name-only --diff-filter=U; grep -oE 'error: [^:]+: patch does not apply' "$tmp/apply.err" \
    | sed -E 's/error: (.*): patch does not apply/\1/') | sort -u | sed '/^$/d' || true)
  [ "$failing" = "rust_backend/Cargo.toml" ] || return 1
  git reset --quiet --hard HEAD
  git diff --binary "$c^" "$c" -- "${paths[@]}" ':!rust_backend/Cargo.toml' > "$tmp/rest.patch"
  if [ -s "$tmp/rest.patch" ] && ! git apply --3way --index "$tmp/rest.patch" 2>> "$tmp/apply.err"; then
    return 1
  fi
  git diff "$c^" "$c" -- rust_backend/Cargo.toml > "$tmp/cargo.patch"
  python3 .github/scripts/trim-cargo-patch.py "$tmp/cargo.patch" > "$tmp/cargo-trimmed.patch" 2> "$tmp/cargo-left.txt"
  if [ -s "$tmp/cargo-trimmed.patch" ] && ! git apply --index --recount "$tmp/cargo-trimmed.patch" 2>> "$tmp/apply.err"; then
    git reset --quiet --hard HEAD
    return 1
  fi
  left=$(paste -sd',' "$tmp/cargo-left.txt" | sed 's/,/, /g')
  if [ -n "$left" ]; then cargo_notes+=("- \`${c:0:9}\` left out of \`rust_backend/Cargo.toml\`: $left"); fi
  return 0
}

mapfile -t commits < <(git rev-list --reverse --topo-order --no-merges \
  "$base..$head" -- "${paths[@]}" "${ui_paths[@]}")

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
  if [ -s "$tmp/port.patch" ] && ! git apply --3way --index "$tmp/port.patch" 2> "$tmp/apply.err" \
      && ! port_with_trimmed_cargo "$c"; then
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
    { echo "changed=false"; echo "conflict=true"; echo "rust=false"; echo "dart=false"; echo "ui=false"; } >> "$out"
    exit 1
  fi
  port_ui "$c"

  if git diff --cached --quiet; then
    skipped+=("$line (already here)")
    continue
  fi
  GIT_AUTHOR_NAME=$(git log -1 --format=%an "$c") \
  GIT_AUTHOR_EMAIL=$(git log -1 --format=%ae "$c") \
  GIT_AUTHOR_DATE=$(git log -1 --format=%aI "$c") \
    git commit --quiet -m "$subject" \
      -m "Ported from mornyeapp/Mornye@$c: fetching code and look only."
  ported+=("$line")
done

echo "$head" > "$synced_file"
git add "$synced_file"
git commit --quiet -m "chore: Record upstream sync at ${head:0:9}"

changed_files=$(git diff --name-only "$start" HEAD)
rust=false; dart=false; ui=false
grep -q '^rust_backend/' <<<"$changed_files" && rust=true
grep -qE '^(lib|test|third_party)/' <<<"$changed_files" && dart=true
if git diff --quiet "$start" HEAD -- "${ui_paths[@]}"; then :; else ui=true; fi
{ echo "changed=true"; echo "conflict=false"; echo "rust=$rust"; echo "dart=$dart"; echo "ui=$ui"; } >> "$out"

{
  echo "Upstream \`${base:0:9}\`..\`${head:0:9}\`: **${#ported[@]}** commit(s) ported."
  if [ "${#ported[@]}" -gt 0 ]; then echo; echo "### Ported"; printf '%s\n' "${ported[@]}"; fi
  if [ "${#skipped[@]}" -gt 0 ]; then echo; echo "### Skipped"; printf '%s\n' "${skipped[@]}"; fi
  if [ "${#missed[@]}" -gt 0 ]; then
    echo; echo "### Look changes that don't fit FetchF's version (port by hand)"
    printf '%s\n' "${missed[@]}" | sort -u
  fi
  if [ "${#removed[@]}" -gt 0 ]; then
    echo; echo "### Look changes in files FetchF removed"
    printf '%s\n' "${removed[@]}" | sort -u | paste -sd' ' -
  fi
  if [ "${#cargo_notes[@]}" -gt 0 ]; then
    echo; echo "### Rust workspace parts FetchF doesn't have"
    printf '%s\n' "${cargo_notes[@]}"
  fi
  if [ "${#kept[@]}" -gt 0 ]; then
    echo; echo "### FetchF's own versions kept"
    printf '%s\n' "${kept[@]}" | sort -u | paste -sd' ' -
  fi
  if git diff --quiet "${start}" HEAD -- pubspec.yaml; then
    if git diff --quiet "$base" "$head" -- pubspec.yaml; then :; else
      echo; echo "Upstream changed \`pubspec.yaml\`; check whether the look needs a package bump."
    fi
  fi
} > "$report"
