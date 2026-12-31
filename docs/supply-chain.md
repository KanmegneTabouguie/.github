# Software supply-chain security — coverage, SLSA & CRA readiness

How the golden path maps to software-supply-chain security (the SolarWinds/Log4j/XZ problem space):
**inventory → provenance → verify → monitor**, plus where EU CRA obligations sit.

## Controls coverage

| Control | Status | Where |
|---|---|---|
| Pin CI actions by commit SHA | ✅ | all central reusable workflows |
| OpenSSF Scorecard | ✅ | `scorecard.yml` |
| Dependabot — alerts + security + version PRs | ✅ | `dependabot.yml` + enabled via `adopt.sh` |
| SAST / DAST / SCA / secrets | ✅ | CodeQL · ZAP · Trivy+Dependabot · gitleaks+GH |
| License scan | ✅ | `security-scan.yml` (Trivy, report-only) |
| SBOM (SPDX) | ✅ | `sbom-sign.yml` / inline (syft) |
| Artifact signing (keyless cosign) | ✅ | `sbom-sign.yml` / inline |
| **SLSA build provenance** | ✅ | `sbom-sign.yml` / inline (`attest-build-provenance`, pushed to registry) |
| **Verify signature + provenance before deploy** | ✅ | `verify-image.yml` / inline (fail-closed) |
| Ephemeral hosted builds | ✅ | GitHub-hosted runners |
| Typosquat / dependency-confusion policy | ✅ | `dependency-policy.md` + `.npmrc` template |
| `security.txt` (machine-readable disclosure) | ✅ (template) | `templates/security.txt` → per-site |
| **PR-gate enforcement** | ⚠️ opt-in | `main-protection-strict.json` (apply to product repos; baseline on direct-push repos) |
| **Continuous SBOM→CVE monitoring of shipped releases** | ⚠️ lightweight | see below |
| CRA governance (incident reporting, CE, tech-docs) | ❌ deferred | see below |

## SLSA level

With **SHA-pinned actions + hosted ephemeral builds + signed provenance (attest-build-provenance) +
verify-before-deploy**, our image builds reach ~**SLSA Build Level 2+** (non-falsifiable provenance
tied to the build, verified before use). Level 3 (hardened/isolated builder, two-person review) is a
further step — the strict PR-gate + a dedicated builder would get there.

## Continuous monitoring (the "shipped artifact just became vulnerable" gap)

- **Now (lightweight, free):** GitHub **dependency graph + Dependabot alerts** flag new CVEs in a repo's
  dependencies on `main` — and Dependabot **security-update PRs** propose the fix. That covers "a dep we
  ship got a new CVE" for the default branch.
- **Deferred (heavier):** **Dependency-Track** — ingest each release's SBOM and continuously re-evaluate
  it against new CVEs (covers *released* artifacts, not just `main`). It's a **running service** →
  stand it up only when we ship versioned products that need post-release monitoring (need-first). The
  SBOMs are already produced (`sbom-sign`), so this is additive when the need is real.

## EU Cyber Resilience Act (CRA) — technical vs governance

**Technical evidence (largely covered):** SBOM (machine-readable), signed provenance, vuln scanning +
Dependabot, secure-by-design CI. These satisfy much of Annex I's engineering expectations.

**Governance / legal (NOT built — deferred, and may be out of scope):**
- **Vulnerability & incident reporting process** — the CRA's 24h early-warning / 72h notification / 14d
  final report to ENISA. This is a **documented runbook + an owner**, not code. ❌ not written.
- **CE marking + technical documentation + conformity** to Annex I. ❌ not produced.
- **SBOM stored *with each release*** — we attest the SBOM to the image + upload a CI artifact; attaching
  it to the **GitHub Release** is a small add on `release_created`.

> **Scope decision (record it):** CRA applies to **products with digital elements placed on the EU
> market**. If these repos are a **portfolio / self-hosted platform** (not sold/distributed as products in
> the EU), the **technical controls are worth doing for their own sake** (and as portfolio evidence), but
> the **CRA legal/conformity track is out of scope until a CRA-covered product ships** — treat it as an
> accepted-risk/deferred determination with a revisit trigger (first EU-market product), not a gap.

## Next supply-chain steps (if pursued)
1. Apply **strict PR-gate** to product/app repos (+ per-repo `required_status_checks`).
2. Attach the **SBOM to the GitHub Release** on `release_created`.
3. Stand up **Dependency-Track** when a shipped product needs post-release CVE monitoring.
4. Write the **CRA incident-reporting runbook** if/when placing a product on the EU market.
