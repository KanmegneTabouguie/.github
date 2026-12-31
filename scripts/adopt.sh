#!/usr/bin/env bash
# =============================================================================
# adopt.sh — bring ONE repo onto the golden path. Run one repo at a time, PACED — never sweep
# many repos in a burst (anti-suspension). It only COPIES files + applies the ruleset + enables
# Dependabot alerts; it does NOT commit/push — review the diff, then commit deliberately.
#
#   ./scripts/adopt.sh [--minimal] <path-to-local-clone>
#
#   (default) FULL  — products/apps: hygiene files + dependabot version-PRs + release config + ruleset.
#                     NEXT wires the full CI (security + CodeQL + release).
#   --minimal       — occasional/non-prod (scripts, internal tools, prototypes): secret-scan +
#                     hygiene + baseline ruleset + Dependabot alerts ONLY. Skips CodeQL/DAST/
#                     Scorecard/release. See docs/adoption-tiers.md.
# =============================================================================
set -euo pipefail

MINIMAL=false
case "${1:-}" in --minimal) MINIMAL=true; shift ;; esac
REPO_DIR="${1:?usage: adopt.sh [--minimal] <path-to-local-clone>}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
test -d "$REPO_DIR/.git" || { echo "❌ not a git clone: $REPO_DIR"; exit 1; }
OWNER_REPO="$(git -C "$REPO_DIR" remote get-url origin | sed -E 's#^(https://github.com/|git@github.com:)##; s#\.git$##')"
echo "▶ adopting golden path ($( $MINIMAL && echo MINIMAL || echo FULL )) into ${OWNER_REPO}  (${REPO_DIR})"

# 1) hygiene files — BOTH tiers (secret scan + pre-commit + CODEOWNERS + security policy)
for f in .gitleaks.toml .pre-commit-config.yaml CODEOWNERS SECURITY.md; do
  if [ -e "$REPO_DIR/$f" ]; then echo "  ·  $f exists — left as-is"; else cp "$HERE/$f" "$REPO_DIR/$f"; echo "  +  $f"; fi
done

# 2) FULL-only: dependabot version-PRs + release-please config
if ! $MINIMAL; then
  if [ ! -e "$REPO_DIR/.github/dependabot.yml" ]; then
    mkdir -p "$REPO_DIR/.github"; cp "$HERE/templates/dependabot.yml" "$REPO_DIR/.github/dependabot.yml"
    echo "  +  .github/dependabot.yml (TRIM to the repo's stack)"
  else echo "  ·  .github/dependabot.yml exists — left as-is"; fi
  for f in release-please-config.json .release-please-manifest.json; do
    if [ -e "$REPO_DIR/$f" ]; then echo "  ·  $f exists — left as-is"; else cp "$HERE/templates/$f" "$REPO_DIR/$f"; echo "  +  $f (set package-name + release-type)"; fi
  done
fi

# 3) branch-protection ruleset (baseline — both tiers)
"$HERE/scripts/apply-ruleset.sh" "$OWNER_REPO"

# 4) Dependabot ALERTS + security updates (both tiers — cheap, valuable even for scripts)
gh api -X PUT "repos/${OWNER_REPO}/vulnerability-alerts"    >/dev/null 2>&1 && echo "  ✓ Dependabot alerts enabled"
gh api -X PUT "repos/${OWNER_REPO}/automated-security-fixes" >/dev/null 2>&1 && echo "  ✓ Dependabot security updates enabled"

if $MINIMAL; then
cat <<'EOF'

NEXT (MINIMAL — occasional/non-prod):
  • pre-commit install && pre-commit run --all-files   (gitleaks blocks leaks before they leave your laptop)
  • commit the lockfile (package-lock.json / poetry.lock / go.sum) — pinned deps = reproducible
  • add a short README: exact runtime version + how to run it (so it still works in 6 months)
  • (optional, light) a CI that ONLY runs the security backbone:
      jobs: { security: { uses: KanmegneTabouguie/.github/.github/workflows/security-scan.yml@main } }
  • SKIP CodeQL / DAST / Scorecard / release-please (overkill for non-prod — scale up if it graduates).
  • review the diff, then ONE commit + push. Pause before the next repo.
EOF
else
cat <<'EOF'

NEXT (FULL — product/app):
  • add a 'security' job to the repo's CI:  uses: KanmegneTabouguie/.github/.github/workflows/security-scan.yml@main
  • (SAST) add .github/workflows/codeql.yml calling codeql.yml with the repo's language
  • add .github/workflows/release.yml calling release-please.yml (permissions: contents+pull-requests write)
    after setting package-name + release-type in release-please-config.json
  • image repos: wire sbom-sign + image-semver-tag + release-sbom; web repos: dast-zap + security.txt
  • consider the STRICT ruleset: scripts/apply-ruleset.sh <owner/repo> rulesets/main-protection-strict.json
  • pre-commit install && pre-commit run --all-files
  • review the diff, then ONE commit + push. Pause before the next repo.
EOF
fi
