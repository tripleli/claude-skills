#!/bin/bash
# Regression test: create-pr step 1 builds the PR title and body by following
# the PR rules in the target repo's CLAUDE.md (#3).
# Takes no arguments (there is no single-file form); any argument is ignored.
set -u
cd "$(dirname "$0")/.." || exit 1

rc=0
step1=$(awk '/^1\. \*\*Push branch/{on=1} /^2\. \*\*/{on=0} on' create-pr/SKILL.md)
if printf '%s\n' "$step1" | grep -qF -- 'CLAUDE.md' && printf '%s\n' "$step1" | grep -qF -- 'PR title or description'; then
  echo "✅ create-pr step 1 follows the target CLAUDE.md's PR title or description rules"
else
  echo "❌ create-pr/SKILL.md step 1 does not mention CLAUDE.md and 'PR title or description'"; rc=1
fi
exit $rc
