# `.github` — golden-path defaults for all KanmegneTabouguie repos

This repo is the **paved road**: one opinionated DevOps + DevSecOps baseline that every repo adopts
identically. It is *not* shared runtime infrastructure — each repo gets **its own** copy of the
pipeline/config; this repo just **defines** the standard and hosts the pieces that can be centralised.

## What lives here

| Path | Role | How it reaches a repo |
|---|---|---|
| `CONTRIBUTING.md` | community-health **default** | **auto-propagated** by GitHub (verified on user-account repos) |
| `SECURITY.md` | security-policy template | **copied** into each repo — SECURITY default-propagation is unreliable on **user** accounts (unlike orgs), so copy it to guarantee presence (propagation, where it works, is a bonus) |
| `.pre-commit-config.yaml` | the standard local pre-commit (gitleaks + hygiene) | **copied** into each repo (pre-commit configs don't propagate) + `pre-commit install` |
| `.gitleaks.toml` | secret-scan allowlist (SOPS blobs, `.env.example`, vendored code, lockfiles) | **copied** into each repo root (gitleaks reads it there — local + CI) |
| `CODEOWNERS` | template | **copied** into each repo (CODEOWNERS doesn't propagate) |
| `rulesets/main-protection.json` | branch-protection ruleset | **applied** per repo via `scripts/apply-ruleset.sh` |
| `workflow-templates/` *(Phase 1+)* | reusable CI/CD/security **`workflow_call`** workflows | **called** by a ~10-line caller in each repo |
| `docs/golden-path.md` | the full standard + phased rollout | read it |
| `docs/reusable-workflows.md` | **catalog** — every reusable workflow + copy-paste caller + inputs/permissions + standby items | reuse it |
| `docs/adoption-tiers.md` | **minimal vs full** — scale the golden path to the code (scripts vs products) | pick a tier |
| `docs/rollout-status.md` | phase status + per-repo adoption tracker + lessons | track it |
| `docs/dora.md` | DORA pipeline (OTLP→Mimir) + dashboard | — |
| `docs/supply-chain.md` | supply-chain coverage · SLSA level · continuous monitoring · CRA readiness | — |
| `docs/dependency-policy.md` | typosquat / slopsquat / dependency-confusion controls | — |

## The rollout (need-first, phased)

- **Phase 0 (this):** `.github` defaults · pre-commit (gitleaks) · `SECURITY.md`/`CODEOWNERS` ·
  branch-protection baseline (block force-push + deletion).
- **Phase 1:** one reusable CI workflow (lint/unit/build + Trivy image scan + secret scan) → thin caller per repo.
- **Phase 2:** CodeQL (SAST) + Dependabot + SBOM (syft) + cosign signing.
- **Phase 3:** IaC scan (hadolint/Trivy config) + OpenSSF Scorecard + DAST (ZAP) for web + a DORA dashboard.

All tooling is **free/OSS** (CodeQL/Dependabot/secret-scanning free on public repos; Trivy/gitleaks/
syft/cosign/Scorecard OSS) — consistent with the cost-capped posture.

See **`docs/golden-path.md`** for the full standard and the per-repo adoption checklist.
