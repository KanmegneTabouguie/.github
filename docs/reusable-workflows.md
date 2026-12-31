# Reusable workflow catalog

Every reusable (`workflow_call`) workflow lives **once** here in `KanmegneTabouguie/.github` and is
consumed by a thin per-repo **caller**. Fix the logic here → every repo inherits it. All actions inside
are **SHA-pinned**. Copy the caller snippet verbatim; adjust inputs.

> **The permissions rule (bit everyone trips on):** a caller **cannot exceed its own** top-level
> `permissions:`. The reusable declares what it needs; the **caller must grant at least that**, or the run
> fails at startup. Each entry below lists the permissions the caller must set.

---

## `security-scan.yml` — DevSecOps backbone (every repo)

gitleaks (secret scan, **always blocks**) + Trivy filesystem + Trivy config/IaC (**report-only** by
default — the brownfield ratchet).

```yaml
jobs:
  security:
    uses: KanmegneTabouguie/.github/.github/workflows/security-scan.yml@main
    # with: { enforce-trivy: true }   # flip to block on vuln/misconfig once triaged
```
- **Inputs:** `trivy-severity` (default `CRITICAL,HIGH`), `enforce-trivy` (default `false`).
- **Caller permissions:** none beyond default (`contents: read`).
- **Needs in-repo:** a `.gitleaks.toml` at the root (allowlists SOPS/vendored/lockfiles).

## `codeql.yml` — SAST (repos with app source)

```yaml
on: { push: {branches:[main]}, pull_request: {branches:[main]}, schedule: [{cron: "27 3 * * 1"}] }
permissions: { contents: read, security-events: write, actions: read }   # REQUIRED on the caller
jobs:
  codeql:
    uses: KanmegneTabouguie/.github/.github/workflows/codeql.yml@main
    with: { language: javascript-typescript }   # python | go | java-kotlin | ruby | csharp | c-cpp | swift
```
- **Inputs:** `language` (default `javascript-typescript`).
- **Caller permissions:** `security-events: write` + `actions: read` (mandatory).

## `sbom-sign.yml` — supply chain (repos that build an image)

syft SBOM + cosign keyless sign/SBOM-attest + **SLSA build provenance** (`attest-build-provenance`,
pushed to the registry) — all for a pushed image **by digest**.
```yaml
jobs:
  supply-chain:
    needs: build                     # the job that pushed the image + output its digest
    uses: KanmegneTabouguie/.github/.github/workflows/sbom-sign.yml@main
    with:
      image: ghcr.io/kanmegnetabouguie/<name>@${{ needs.build.outputs.digest }}
```
- **Inputs:** `image` (full ref **by digest**, required).
- **Caller permissions:** `packages: write` + `id-token: write` + `attestations: write` + `contents: read`.
- **Note:** if the repo already signs inline (like `ktayl-iam`), just add syft + `cosign attest` to that
  job instead of calling this — don't double-sign.

## `verify-image.yml` — verify signature + provenance BEFORE deploy (the other half of signing)

Keyless `cosign verify` (identity + issuer) + `gh attestation verify` (SLSA provenance). **Fail-closed** —
gate a deploy on it so an unsigned/unverified image never ships. **Only for OUR images** (upstream/
third-party images can't match our identity — don't gate those).

```yaml
jobs:
  verify:
    uses: KanmegneTabouguie/.github/.github/workflows/verify-image.yml@main
    with: { image: ghcr.io/kanmegnetabouguie/<name>:${{ github.sha }} }
  deploy:
    needs: [verify]     # deploy runs ONLY if verify passed
    ...
```
- **Inputs:** `image` (required), `identity-regexp` (default `^https://github.com/KanmegneTabouguie/`), `oidc-issuer`, `verify-provenance` (default `true`).
- **Caller permissions:** `packages: read` + `attestations: read`.

## `scorecard.yml` — OpenSSF Scorecard (supply-chain posture)

```yaml
on: { branch_protection_rule: , schedule: [{cron: "19 4 * * 1"}], push: {branches:[main]} }
permissions: { contents: read, security-events: write, id-token: write }   # REQUIRED on the caller
jobs:
  scorecard:
    uses: KanmegneTabouguie/.github/.github/workflows/scorecard.yml@main
```
- **Caller permissions:** `security-events: write` + `id-token: write` (a `contents:read`-only caller → `startup_failure`).

## `dast-zap.yml` — DAST (web apps with a reachable public URL)

OWASP ZAP baseline (passive) against a running site. Report-only by default; writes a ZAP report issue.
```yaml
on: { workflow_dispatch: , schedule: [{cron: "41 5 * * 1"}] }
permissions: { contents: read, issues: write }   # issues: write for the ZAP report issue
jobs:
  dast:
    uses: KanmegneTabouguie/.github/.github/workflows/dast-zap.yml@main
    with: { target-url: https://your-public-app }
    # with: { fail-on-findings: true }   # enforce once clean
```
- **Inputs:** `target-url` (required), `fail-on-findings` (default `false`).
- **Target must be reachable** from the runner (no Cloudflare Access / login wall) and **owned by you**.

## `dora-emit.yml` — DORA metrics (repos that deploy)

Emits `dora_deployment{result}` + `dora_lead_time_seconds` via OTLP → Mimir, at the end of a deploy.
```yaml
jobs:
  dora:
    needs: [deploy]
    if: always()
    uses: KanmegneTabouguie/.github/.github/workflows/dora-emit.yml@main
    with: { result: ${{ needs.deploy.result }}, sha: ${{ github.sha }} }
    secrets:
      otlp-endpoint: ${{ secrets.GRAFANA_CLOUD_OTLP_ENDPOINT }}
      otlp-token:    ${{ secrets.GRAFANA_CLOUD_OTLP_TOKEN }}
```
- **Inputs:** `result` (required), `sha` (required), `environment` (default `prod`).
- **Secrets:** `otlp-endpoint`, `otlp-token` (set the two `GRAFANA_CLOUD_OTLP_*` as repo secrets).
- **Dashboard:** `shared-infra/deploy/grafana-dora/apply.sh` (imports `dashboards/dora.json`).

## `release-please.yml` — automated releases + SemVer tags (every repo)

Conventional commits on `main` → a **release PR** (bumps version + CHANGELOG); merging it creates the
**git tag + GitHub Release**. The standard so every repo has versioned releases, not ad-hoc tags.

```yaml
on: { push: { branches: [main] } }
permissions: { contents: write, pull-requests: write }   # REQUIRED on the caller
jobs:
  release:
    uses: KanmegneTabouguie/.github/.github/workflows/release-please.yml@main
```
- **Caller permissions:** `contents: write` + `pull-requests: write` (mandatory — creates the PR, tag, release).
- **Needs in-repo:** `release-please-config.json` + `.release-please-manifest.json` (templates in
  `templates/`; set `package-name` + `release-type`: `node` bumps `package.json`, `simple` uses `version.txt`).
- **Outputs:** `release_created` (bool) + `tag_name` (e.g. `v1.2.0`) — a build job can `needs: [release]`
  and **dual-tag the image with the SemVer** when `release_created == 'true'` (optional enhancement).
- **Caveat:** the release PR is created with `GITHUB_TOKEN`, so it won't itself trigger other workflows
  (GitHub's by-design limit). If you need the release PR's own CI to run, pass a PAT instead.

## `image-semver-tag.yml` — SemVer dual-tagging (image repos, on release)

Aliases an already-built `:<sha>` image to `:1.2.0` + `:v1.2.0` (+ floating `1` / `1.2`) **without
rebuilding** (`buildx imagetools` copy by digest → cosign signature stays valid). Pairs with
`release-please`.

```yaml
on: { release: { types: [published] } }
permissions: { contents: read, packages: write }
jobs:
  semver-tag:
    uses: KanmegneTabouguie/.github/.github/workflows/image-semver-tag.yml@main
    with:
      image: ghcr.io/kanmegnetabouguie/<name>
      version: ${{ github.event.release.tag_name }}   # v1.2.0
      source-tag: ${{ github.sha }}                    # the :<sha> image to alias (default: github.sha)
```
- **Inputs:** `image` (repo, no tag), `version` (SemVer ±`v`), `source-tag` (default `github.sha`), `also-floating` (default `true`).
- **Caller permissions:** `packages: write`.
- **Prereq:** the `:<source-tag>` image must already exist (CI built it on that commit). The source
  digest is unchanged → no re-sign needed (cosign signs by digest). Trigger on **`release: published`**
  (release-please publishes the Release), not on the build.

## `release-sbom.yml` — attach SBOM to the GitHub Release (CRA)

On release, generate an SPDX SBOM (of the image, or the repo filesystem) and upload it to the GitHub
Release — "machine-readable SBOM stored with each release."

```yaml
on: { release: { types: [published] } }
permissions: { contents: write, packages: read }
jobs:
  sbom:
    uses: KanmegneTabouguie/.github/.github/workflows/release-sbom.yml@main
    with: { image: ghcr.io/kanmegnetabouguie/<name>:${{ github.event.release.tag_name }} }   # optional
```
- **Inputs:** `image` (optional — empty = filesystem SBOM). **Caller permissions:** `contents: write` + `packages: read`.

---

## Standby catalogue — apply where/when needed (not blanket-applied)

These are **ready but deliberately not applied everywhere** — pick them up per-repo or when a need appears:

| Item | What / where | Apply |
|---|---|---|
| **Strict PR-gate** | `rulesets/main-protection-strict.json` (PR-required + linear history) | `scripts/apply-ruleset.sh <owner/repo> rulesets/main-protection-strict.json` — **product/app repos** (not direct-push infra repos) |
| **`security.txt`** | `templates/security.txt` → `public/.well-known/security.txt` | **public web repos**, during fan-out |
| **`.npmrc`** | `templates/.npmrc` (save-exact, registry pin) | **npm repos**, during fan-out |
| **`release-sbom.yml`** | attach SBOM to the Release | repos that cut releases (wire the caller above) |
| **Dependency-Track** | post-release SBOM→CVE monitoring — a **running service** | stand up when a shipped product needs continuous monitoring (SBOMs already produced) |
| **CRA governance** | incident-reporting runbook · CE · technical docs | only when placing a product on the **EU market** (scope decision in `supply-chain.md`) |
| **Incident-response runbook** (shift-right) | documented detect→triage→contain→disclose process + owner | when a prod product has real users/data (folds into CRA reporting) |
| **Runtime threat detection** (shift-right) | Falco/OSS or cloud runtime security on the host | need-first — only for a prod product that warrants it (today: observability + verify-before-deploy + rollback cover the baseline) |
| **Remediation-time metric** (shift-right) | time-to-patch / MTTR-for-vulns alongside DORA | small DORA add; Dependabot gives it implicitly today |

**Tiers:** adopt at the right scale — `adopt.sh --minimal` for scripts/non-prod vs full for products.
See **[adoption-tiers.md](adoption-tiers.md)**.

---

## Pinning & upkeep

- Actions are **SHA-pinned** (`# vX` comment kept for readability). Bump via the SHA, not the tag.
- `codeql-action` is on **v4** (v3 deprecated Dec 2026).
- When you change a reusable workflow, every caller picks it up on its next run (that's the point) — so
  test the change on one reference repo first.
