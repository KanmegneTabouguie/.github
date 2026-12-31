# The Golden Path — standardized DevOps + DevSecOps for every repo

One opinionated baseline, applied identically to every KanmegneTabouguie repo. Not shared runtime
infra — each repo gets **its own** pipeline/config; this repo **defines** the standard and centralises
what can be centralised (community-health defaults + reusable workflows).

## Delivery model

- **Community-health default** (`CONTRIBUTING.md`) → GitHub auto-propagates from this `.github` repo to
  any repo lacking its own (verified on user-account repos).
- **Per-repo files** (`SECURITY.md`, `.pre-commit-config.yaml`, `CODEOWNERS`, the CI **caller**) →
  copied in. `SECURITY.md` is copied because default-propagation of a security policy is **unreliable on
  a user account** (works for orgs) — copying guarantees it's present; CODEOWNERS + pre-commit never
  propagate. Keep callers thin so the real logic stays central.
- **Living logic** (CI/CD/security) → **reusable `workflow_call` workflows** here, called by a ~10-line
  per-repo caller → fix once, every repo inherits. (Proven pattern: the BMAD bridge.)

## The gate order (fail fast, cheap → expensive)

```
pre-commit (secret/format/lint)
  → PR CI (lint → unit → SAST → secret → deps → build → image-scan → SBOM/sign)
  → merge gate (branch ruleset + CODEOWNERS)
  → deploy (health-gate + rollback)
  → runtime (Dependabot/Scorecard alerts, observability/DORA)
```

## The stack (all free / OSS)

| Concern | Tool | Phase |
|---|---|---|
| Secret scan (local) | **gitleaks** (pre-commit) | 0 |
| Hygiene (local) | pre-commit-hooks (yaml, large-files, EOF, private-key) | 0 |
| Commit convention | conventional-pre-commit (feeds release-please) | 0 |
| Automated releases + SemVer tags | **`release-please.yml`** (reusable) + `release-please-config.json`/`.release-please-manifest.json` → release PR → tag + GitHub Release | 1 |
| Image SemVer dual-tagging | **`image-semver-tag.yml`** — on release, alias the `:<sha>` image to `:1.2.0`/`:v1.2.0` (no rebuild; digest+signature intact) | 2 (image repos) |
| Branch protection | repo **ruleset** (`rulesets/main-protection.json`) | 0 |
| Lint/format/types | per-language (ruff/eslint/gofmt/tsc) | 1 |
| Unit + coverage | pytest/vitest/go test | 1 |
| Container image scan | **Trivy** (CRITICAL, ignore-unfixed) | 1 |
| Secret scan (CI) | gitleaks + GitHub secret scanning + push protection | 1 |
| SAST | **CodeQL** (+ Semgrep OSS) | 2 |
| Dependency vulns | **Dependabot** alerts + update PRs; OSV-Scanner | 2 |
| SBOM | **syft** | 2 |
| Image signing | **cosign** (keyless) | 2 |
| IaC/Dockerfile | **hadolint** + Trivy config | 3 |
| Supply-chain score | **OpenSSF Scorecard** | 3 |
| DAST (web only) | OWASP **ZAP baseline** vs dev deploy | 3 |
| Delivery metrics | **DORA** (deploy freq, lead time, CFR, MTTR) in Grafana | 3 |

Supply-chain hygiene baked into every workflow: **Actions pinned to a commit SHA** (done across all
central reusable workflows — Phase 3), least-privilege `permissions:` on `GITHUB_TOKEN`, `concurrency`
guards, and **pace GitHub automation (never burst)**. OpenSSF Scorecard (`scorecard.yml`) scores this
posture; DAST (`dast-zap.yml`) scans running web apps; DORA metrics → Grafana (`docs/dora.md`).

### Brownfield ratchet (how adoption doesn't break existing repos)

- **Secrets (gitleaks) always block** — a leaked credential is never acceptable.
- **Vuln + IaC-misconfig (Trivy) is report-only by default** (`enforce-trivy: false`). Adopting the gate
  on an existing repo therefore **won't turn its CI red** on day one — it surfaces the debt in the logs.
  Triage/fix the findings, then flip the caller to `enforce-trivy: true` to make it blocking. Ratchet up,
  never adopt-and-break.

## Branch-protection ruleset — baseline vs target

**Phase-0 baseline (active, non-disruptive for solo direct-push):**
- `deletion` — can't delete the default branch.
- `non_fast_forward` — can't force-push `main`.

**Target state (opt-in — adopt WITH the PR workflow in Phase 1; would change today's direct-push flow):**
- `pull_request` (`required_approving_review_count: 0` for solo → PR required, self-merge OK) +
  `require_code_owner_review` on sensitive paths.
- `required_status_checks` — the reusable CI must pass before merge.
- `required_signatures` — only once **all** commits are GPG-signed (some repos are currently unsigned).
- `required_linear_history`.

Flip to target by editing `rulesets/main-protection.json` and re-running `scripts/apply-ruleset.sh`.

## Per-repo adoption checklist

1. Copy `.pre-commit-config.yaml` + `.gitleaks.toml` + `CODEOWNERS` + `SECURITY.md` into the repo; `pre-commit install`.
2. Add your language's lint/test hooks on top of the baseline.
3. `scripts/apply-ruleset.sh <owner/repo>` (paced — one repo at a time).
4. (Phase 1+) add the thin CI caller → `uses: KanmegneTabouguie/.github/.github/workflows/ci.yml@main`.
5. `CONTRIBUTING.md` inherits from `.github` automatically (or override intentionally).

## Phase 2 wiring (per repo)

```yaml
# .github/workflows/codeql.yml — SAST
on: { push: {branches:[main]}, pull_request: {branches:[main]}, schedule: [{cron: "27 3 * * 1"}] }
permissions: { contents: read, security-events: write, actions: read }
jobs:
  codeql:
    uses: KanmegneTabouguie/.github/.github/workflows/codeql.yml@main
    with: { language: javascript-typescript }   # or python / go / java-kotlin / ...
```

- **Dependabot:** copy `templates/dependabot.yml` → `.github/dependabot.yml`, trim to the repo's stack.
- **SBOM + signing:** after the repo's CI pushes an image, add a job that calls `sbom-sign.yml` with the
  image **digest** (keyless cosign via OIDC — needs `packages: write` + `id-token: write`).

## Fast per-repo adoption

`scripts/adopt.sh <local-clone>` copies the per-repo files (never clobbers) + applies the ruleset, then
prints the CI/CodeQL wiring to add by hand. **Run one repo at a time, paced.**

## Rollout order (need-first)

**Phase 0** (this) → **Phase 1** reusable CI → **Phase 2** SAST/deps/SBOM/sign → **Phase 3** IaC/Scorecard/DAST/DORA.
Prove each phase on **one reference repo** (`shared-infra`) before fanning out, and spread the fan-out
over time (anti-burst).
