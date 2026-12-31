# Dependency policy — typosquat, slopsquat & dependency-confusion defenses

The golden path's answer to malicious/nonexistent packages (typosquatting, AI-suggested
"slopsquatting", dependency confusion). Mostly policy + existing controls; one template file.

## The controls (what we rely on)

| Risk | Defense (golden path) |
|---|---|
| **Known-vulnerable dependency** | Dependabot **alerts + security-update PRs** (enable on adoption) + Trivy fs scan in CI |
| **Outdated / drifting deps** | Dependabot **version PRs** (`.github/dependabot.yml`) + **committed lockfiles** |
| **Tampered / unsigned package** | **lockfiles with integrity hashes**; for npm, `npm audit signatures` + `save-exact` (`.npmrc` template) |
| **Typosquat / slopsquat** (AI suggests a wrong/nonexistent name) | **human review of every added dependency** against the real registry; lockfile diff in PRs; never add a package an AI suggested without confirming it exists + is the intended maintainer |
| **Dependency confusion** (public pkg shadows an internal name) | **scope internal packages** + pin the scope to its registry in `.npmrc` (`@scope:registry=…`). We currently publish **no private packages** → low exposure; the template documents the pattern for when we do |

## Rules

1. **Commit the lockfile** (`package-lock.json` / `poetry.lock` / `go.sum` / `Cargo.lock`) — always.
2. **Adding a dependency is a reviewed change** — the PR shows the lockfile diff; confirm the package
   name, that it exists on the registry, and the maintainer/popularity before merging. Treat
   AI-suggested packages as **unverified** until checked.
3. **npm repos:** copy `templates/.npmrc` (`save-exact`, explicit registry); run `npm audit signatures` in CI.
4. **No internal name reuse on public registries** — if we ever ship private packages, use a **scope**
   and pin it (`@kanmegne:registry=…`) so a public typosquat can't resolve first.
5. **Dependabot alerts + security updates ON** (the adopt helper enables them via API).

## Not built (deferred, need-first)
- A private package registry (none today → dependency-confusion exposure is low).
- Continuous SBOM→CVE monitoring of *shipped* releases (Dependency-Track) — see `supply-chain.md`.
