#!/usr/bin/env bash
# =============================================================================
# adopt.sh — bring ONE repo onto the golden path (Phase 0 + the CI security job).
# Run it one repo at a time, PACED — never sweep many repos in a burst (anti-suspension).
#
#   ./scripts/adopt.sh <path-to-local-clone>
#   ex: ./scripts/adopt.sh ~/Developer/cloudplateform/langfuse-selfhost
#
# It only COPIES the per-repo files + applies the branch ruleset. It does NOT commit/push —
# you review the diff, then commit + push deliberately (one repo, then pause before the next).
# =============================================================================
set -euo pipefail

REPO_DIR="${1:?usage: adopt.sh <path-to-local-clone>}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
test -d "$REPO_DIR/.git" || { echo "❌ not a git clone: $REPO_DIR"; exit 1; }
OWNER_REPO="$(git -C "$REPO_DIR" remote get-url origin | sed -E 's#^(https://github.com/|git@github.com:)##; s#\.git$##')"
echo "▶ adopting golden path into ${OWNER_REPO}  (${REPO_DIR})"

# 1) per-repo files (copy only if absent — never clobber an existing one)
for f in .gitleaks.toml .pre-commit-config.yaml CODEOWNERS SECURITY.md; do
  if [ -e "$REPO_DIR/$f" ]; then echo "  ·  $f exists — left as-is"; else cp "$HERE/$f" "$REPO_DIR/$f"; echo "  +  $f"; fi
done
if [ ! -e "$REPO_DIR/.github/dependabot.yml" ]; then
  mkdir -p "$REPO_DIR/.github"; cp "$HERE/templates/dependabot.yml" "$REPO_DIR/.github/dependabot.yml"
  echo "  +  .github/dependabot.yml (TRIM to the repo's stack before committing)"
else echo "  ·  .github/dependabot.yml exists — left as-is"; fi

# release-please config (set package-name + release-type before committing)
for f in release-please-config.json .release-please-manifest.json; do
  if [ -e "$REPO_DIR/$f" ]; then echo "  ·  $f exists — left as-is"; else cp "$HERE/templates/$f" "$REPO_DIR/$f"; echo "  +  $f (set package-name + release-type)"; fi
done

# 2) branch-protection ruleset (idempotent)
"$HERE/scripts/apply-ruleset.sh" "$OWNER_REPO"

# 3) Dependabot ALERTS + security updates (repo settings — the dependabot.yml only enables version PRs)
gh api -X PUT "repos/${OWNER_REPO}/vulnerability-alerts"    >/dev/null 2>&1 && echo "  ✓ Dependabot alerts enabled"
gh api -X PUT "repos/${OWNER_REPO}/automated-security-fixes" >/dev/null 2>&1 && echo "  ✓ Dependabot security updates enabled"

cat <<EOF

NEXT (do by hand, paced):
  • add a 'security' job to the repo's CI calling the reusable backbone:
      jobs:
        security:
          uses: KanmegneTabouguie/.github/.github/workflows/security-scan.yml@main
  • (SAST) add .github/workflows/codeql.yml calling codeql.yml with the repo's language
  • add .github/workflows/release.yml calling release-please.yml (permissions: contents+pull-requests write)
    after setting package-name + release-type in release-please-config.json
  • pre-commit install && pre-commit run --all-files
  • review the diff, then ONE commit + push. Pause before the next repo.
EOF
