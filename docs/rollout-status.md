# Golden-path rollout — status & tracker

Living record of what's shipped and which repos have adopted it. Pair with `golden-path.md` (the standard).

## Phase status

| Phase | Scope | State |
|---|---|---|
| **0** | `.github` defaults · `pre-commit`+gitleaks · `.gitleaks.toml` · `SECURITY.md`/`CODEOWNERS` · branch ruleset (block force-push + deletion) | ✅ **done**, proven on `shared-infra` |
| **1** | reusable `security-scan.yml` (gitleaks + Trivy fs/config) called by a thin per-repo CI job | ✅ **done**, green on `shared-infra` |
| **2** | reusable `codeql.yml` (SAST) · `dependabot.yml` template · reusable `sbom-sign.yml` (syft + cosign) | 🟡 **built**; proving on `ktayl-iam` |
| **3** | OpenSSF Scorecard · DAST (ZAP) for web · DORA dashboard · SHA-pin actions | ✅ **DONE** — Scorecard proven (shared-infra) · **DAST proven** (`Portfolio`→kanmegne.com: 0 FAIL / 9 WARN, ZAP issue) · all central workflows SHA-pinned (codeql v4) · **DORA live**: dashboard imported (`kanmegnea.grafana.net/d/a8ng9l`), `dora-emit` wired into `langfuse-selfhost` + `ktayl-iam` deploys, **emit proven** (langfuse: `HTTP 200 result=success lead=63s`); `GRAFANA_TOKEN` in SOPS |

## What's in `.github` (the central definitions)

- `security-scan.yml` — reusable: gitleaks (always blocks) + Trivy fs/config (report-only via `enforce-trivy`, ratchet).
- `codeql.yml` — reusable SAST (input `language`, default `javascript-typescript`).
- `sbom-sign.yml` — reusable: syft SBOM + cosign sign/attest + **SLSA build provenance** of a pushed image (by digest).
- `verify-image.yml` — reusable: cosign verify + SLSA provenance verify (fail-closed) → gates a deploy.
- `scorecard.yml` — reusable OpenSSF Scorecard (SARIF → Security tab).
- `release-please.yml` — reusable automated releases + SemVer tags (+ `templates/release-please-config.json` + `.release-please-manifest.json`).
- `image-semver-tag.yml` — reusable: on release, alias the `:<sha>` image to `:1.2.0`/`:v1.2.0` (no rebuild).
- `dast-zap.yml` — reusable OWASP ZAP baseline for web apps (report-only via `fail-on-findings`).
- `docs/dora.md` + `dashboards/dora.json` — DORA design + Grafana scaffold.
- **All central reusable workflows pin their actions to a commit SHA** (supply-chain hardening).
- `templates/dependabot.yml` — copy to `.github/dependabot.yml` per repo (npm/pip/gomod/docker + github-actions, weekly).
- `.gitleaks.toml`, `.pre-commit-config.yaml`, `CODEOWNERS`, `SECURITY.md` — per-repo copies; `CONTRIBUTING.md` auto-propagates.
- `scripts/apply-ruleset.sh`, `scripts/adopt.sh` — paced per-repo adoption.

## Adoption tracker (per repo)

Legend: ruleset = branch protection · PC = pre-commit+gitleaks files · SEC = CI security job · CQL = CodeQL · DEP = dependabot · SBOM = sign/SBOM.

| Repo | ruleset | PC | SEC | CQL | DEP | SBOM | Notes |
|---|---|---|---|---|---|---|---|
| `shared-infra` | ✅ | ✅ | ✅ | — (infra) | ⬜ | — (no image) | Scorecard ✅ |
| `ktayl-iam` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (live) | DORA emit wired ✅ |
| `langfuse-selfhost` | ✅ | ✅ | ✅ | — (config) | ✅ | — (upstream img) | DORA emit proven ✅ |
| `Portfolio` | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | — | DAST ✅ (kanmegne.com) |
| *(others — paced batches via `scripts/adopt.sh`)* | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | |

## Lessons baked into the standard (from the reference runs)

1. **Pin action versions correctly** — a bad tag (`trivy-action@0.28.0`) fails the job, not a real finding; use `@v0.36.0`.
2. **Brownfield ratchet** — Trivy vuln/misconfig is **report-only by default**; secrets (gitleaks) **always block**. Adoption never turns an existing repo's CI red on day one.
3. **`.gitleaks.toml` allowlist** — SOPS ciphertext, `.env.example`, vendored code (`odoo/extra-addons/`), lockfiles are false-positive classes; allowlist them tightly (a vendored OIDC addon's test fixtures tripped the first full-history scan).
4. **SECURITY.md is copied, not propagated** on a user account (only `CONTRIBUTING.md` propagated).

## Pacing (anti-burst — MANDATORY)

Fan-out is done in **small paced batches** (a few repos, spread over time), never a rapid sweep of
pushes/PRs/merges across many repos — that pattern previously triggered a GitHub account suspension.
Use `scripts/adopt.sh <owner/repo>` one repo at a time and leave real gaps between batches.
