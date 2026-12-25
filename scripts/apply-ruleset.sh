#!/usr/bin/env bash
# =============================================================================
# apply-ruleset.sh — apply a branch-protection ruleset to ONE repo (idempotent).
# Create-or-update by ruleset name. Pace this across repos — never a tight sweep.
#
#   ./scripts/apply-ruleset.sh KanmegneTabouguie/shared-infra
#   ./scripts/apply-ruleset.sh <owner/repo> [path/to/ruleset.json]
#
# Needs: gh authed with `repo` scope (admin on the target repo). The Phase-0 baseline
# (rulesets/main-protection.json) blocks force-push + branch deletion on the default branch —
# non-disruptive for a solo direct-push workflow. See docs/golden-path.md for the stricter target.
# =============================================================================
set -euo pipefail

REPO="${1:?usage: apply-ruleset.sh <owner/repo> [ruleset.json]}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
JSON="${2:-${HERE}/rulesets/main-protection.json}"
test -f "$JSON" || { echo "❌ ruleset file not found: $JSON"; exit 1; }

NAME="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["name"])' "$JSON")"
ID="$(gh api "repos/${REPO}/rulesets" --jq ".[] | select(.name==\"${NAME}\") | .id" 2>/dev/null | head -1 || true)"

if [ -n "${ID:-}" ]; then
  echo "↻ updating ruleset '${NAME}' (id ${ID}) on ${REPO}"
  gh api -X PUT "repos/${REPO}/rulesets/${ID}" --input "$JSON" >/dev/null
else
  echo "+ creating ruleset '${NAME}' on ${REPO}"
  gh api -X POST "repos/${REPO}/rulesets" --input "$JSON" >/dev/null
fi
echo "✅ ${REPO}: ruleset '${NAME}' active"
