# Adoption tiers — scale the golden path to the code

Not every repo needs the full product pipeline. A quarterly script and a live service carry different
risk, so adopt at the right tier. **Secrets + reproducibility are non-negotiable at both** — the heavy
analysis (SAST/DAST/Scorecard/releases) is only worth it for product/app code.

## Which tier?

| Repo kind | Tier | Why |
|---|---|---|
| Product / app / service (deployed, user-facing, or shipped) | **FULL** | real blast radius → full shift-left + shift-right |
| Internal CLI, data script, notebook, infra template, prototype, occasional utility | **MINIMAL** | main risks are *leaked secrets* + *won't-run-in-6-months* — not a hosted attack surface |
| Dormant / archived | **MINIMAL** (or ruleset-only) | cheap protection; scale up if it wakes into a product |

> "Temporary" code becomes permanent. When a MINIMAL repo graduates to a product, re-run `adopt.sh`
> (no `--minimal`) to pull in the full set.

## What each tier applies

| Control | MINIMAL | FULL |
|---|---|---|
| Secret scanning (gitleaks pre-commit + `.gitleaks.toml`) | ✅ | ✅ |
| `.gitignore` / SOPS (no hardcoded secrets) | ✅ | ✅ |
| Dependency pinning (committed lockfile) | ✅ recommended | ✅ + Dependabot version PRs |
| Dependabot **alerts** + security updates | ✅ | ✅ |
| Branch ruleset (block force-push/deletion) | ✅ baseline | ✅ (+ strict PR-gate option) |
| `CODEOWNERS` / `SECURITY.md` | ✅ | ✅ |
| README (runtime version + how to run) | ✅ | ✅ |
| CI security backbone (gitleaks + Trivy) | ⚪ optional/light | ✅ |
| SAST (CodeQL) | ⏭️ skip | ✅ |
| DAST (ZAP) | ⏭️ skip | ✅ web repos |
| OpenSSF Scorecard | ⏭️ skip | ✅ |
| Releases (release-please) + SBOM + signing + SLSA | ⏭️ skip | ✅ (image/release repos) |

## Commands

```bash
# occasional / non-prod:
scripts/adopt.sh --minimal ~/path/to/script-repo

# product / app:
scripts/adopt.sh ~/path/to/product-repo
```

## Minimum viable setup (the MINIMAL floor — matches the 3 low-effort habits)
1. **`.env` + `.gitignore` / SOPS** — never hardcode tokens/passwords.
2. **`pre-commit install`** — the gitleaks hook stops a key before it leaves your laptop (2-min setup).
3. **A short `README`** — exact runtime version + setup/run commands, so the code still works next quarter.

Everything above is **free/OSS**. MINIMAL is deliberately light — prevent the *silent* risks (leaked
keys, supply-chain exec on `install`, unreproducible scripts) without product-grade bureaucracy.
