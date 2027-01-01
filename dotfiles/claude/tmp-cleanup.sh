#!/usr/bin/env bash
# SessionEnd hook for Claude Code: delete the session's .tmp folder (see CLAUDE.md).
# Kept while another live session is open in the same directory, since they share
# it; the last one to end deletes it.
set -u

input="$(cat)"
dir="${CLAUDE_PROJECT_DIR:-$(jq -r '.cwd // empty' <<<"$input")}"
tmp="$dir/.tmp"
# Only a real folder carrying the `*` .gitignore that CLAUDE.md asks for, so a
# .tmp that belongs to the project itself is never touched.
[ -n "$dir" ] && [ -d "$tmp" ] && [ ! -L "$tmp" ] || exit 0
[ "$(cat "$tmp/.gitignore" 2>/dev/null)" = "*" ] || exit 0

# This session is an ancestor of the hook; it does not count as another one.
own=" " pid=$$
while [ "${pid:-0}" -gt 1 ]; do
  own+="$pid "
  pid="$(awk '/^PPid:/ { print $2 }' "/proc/$pid/status" 2>/dev/null)"
done

for f in "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"/sessions/*.json; do
  [ -e "$f" ] || continue
  pid="$(basename "$f" .json)"
  [[ "$own" == *" $pid "* ]] && continue
  kill -0 "$pid" 2>/dev/null || continue
  [ "$(jq -r '.cwd // empty' "$f" 2>/dev/null)" = "$dir" ] && exit 0
done

# Rename first, then delete in the background: SessionEnd hooks get little time,
# and a build tree can take longer than that to remove.
gone="$dir/.tmp.deleting.$$"
mv -T -- "$tmp" "$gone" && setsid -f rm -rf -- "$gone" >/dev/null 2>&1
exit 0
