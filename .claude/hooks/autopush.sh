#!/usr/bin/env bash
# Stop hook: commit and push allowlisted analysis outputs (see .gitignore) to GitHub.
# Never blocks Claude: always exits 0.
cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" || exit 0
# Paused while changes await review: delete .claude/autopush.off to resume.
[ -f .claude/autopush.off ] && exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0
git add -A >/dev/null 2>&1
if ! git diff --cached --quiet; then
  git commit -q -m "Auto-update analysis $(date -u +%Y-%m-%dT%H:%MZ)" >/dev/null 2>&1
fi
# Push only once a remote exists.
if git remote get-url origin >/dev/null 2>&1; then
  git push -q origin HEAD >/dev/null 2>&1
fi
exit 0
