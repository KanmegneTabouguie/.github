# Contributing

> Default contribution guide for all **KanmegneTabouguie** repositories (propagated from `.github`).
> A repo may override it with its own `CONTRIBUTING.md`.

## Workflow — trunk-based

- **`main` is the only deploy branch.** Keep it releasable at all times.
- Work on short-lived `feat/…` · `fix/…` · `docs/…` · `chore/…` branches; **delete on merge**.
- Prefer small, reviewable changes over large batches.

## Commits

- **Conventional Commits** — `feat:`, `fix:`, `docs:`, `chore:`, `refactor:`, `test:`, `ci:`
  (drives `release-please` versioning). Use `feat!:`/`BREAKING CHANGE:` for majors.
- Sign commits where the repo enforces it (GPG); keep messages explanatory (the *why*, not just the *what*).

## Before you push — run the local gate

```bash
pre-commit install        # once per clone
pre-commit run --all-files # format · lint · yaml · large-files · gitleaks (secret scan)
```

- **Never commit secrets.** Secrets live only in SOPS-encrypted `.env.*.sops` (age); the live `.env`
  is gitignored. `gitleaks` will block a plaintext key.

## Pull requests

- Link the issue (`Closes #NN`), describe the change + how it was verified.
- CI must be green (lint → unit → build → image/secret scan). Changes to auth/secrets/network/public
  surface get extra scrutiny.

## Pace GitHub automation — do NOT burst

Avoid rapid bursts of `push` / `pr create` / `pr merge` across many repos in minutes — it can trip
GitHub's abuse detection. Space actions out; prefer one deliberate action over a scripted sweep.
