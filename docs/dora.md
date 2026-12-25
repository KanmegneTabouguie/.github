# DORA metrics — design & dashboard (Grafana Cloud)

The four keys, derived from data the golden path already produces (GitHub Actions + deployments),
surfaced in **Grafana Cloud** (the same managed stack the platform already uses for telemetry).

## The four metrics → where the data comes from

| Metric | Definition | Source signal (already emitted) |
|---|---|---|
| **Deployment frequency** | how often you ship to prod | successful **`Deploy (prod)`** workflow runs on `main` (per repo) |
| **Lead time for changes** | commit → running in prod | `deploy.finished_at − commit.authored_at` (commit SHA = the deployed ref) |
| **Change failure rate** | % of deploys that fail / roll back | failed `Deploy (prod)` runs **+** the auto-rollback path in `remote-deploy.sh` (exit≠0) ÷ total |
| **Mean time to recovery (MTTR)** | time from a failed deploy to the next healthy one | gap between a failed `Deploy (prod)` and the following success |

Every value is already observable — the health-gated `deploy.yml` + `remote-deploy.sh` emit success/
failure/rollback, and the commit SHA is the deployed ref (lead time needs no extra instrumentation).

## Two ways to get it into Grafana (pick per need)

**A. Query GitHub directly (recommended first — zero new pipeline).**
Install the **`grafana-github-datasource`** plugin in Grafana Cloud + a read-only fine-grained PAT
(Actions: read, Deployments: read). Panels query `Workflows` / `Workflow runs` / `Deployments` and
compute the 4 keys with transformations. No code in the repos. Start here.

**B. Push events as OTLP (sovereign, when A isn't enough).**
Add a tiny step at the end of `deploy.yml` that emits an OTLP metric
(`dora.deployment{repo,env,result}` + `dora.lead_time_seconds`) to the existing
`GRAFANA_CLOUD_OTLP_ENDPOINT` — reuses the shared collector; no GitHub datasource needed. More control,
but needs the OTLP creds as a repo secret + a small emit script. Build only if A's GitHub rate limits or
granularity become a problem (need-first).

## Prerequisites (option A)

1. Grafana Cloud → **Connections → Add plugin → GitHub** (`grafana-github-datasource`).
2. Create the datasource with a fine-grained PAT (org/user: Actions read, Deployments read, Contents read).
3. Import `dashboards/dora.json` (scaffold below), point its `${github}` datasource variable at the plugin.

## The dashboard

A starter scaffold lives at **`dashboards/dora.json`** — 4 stat/time-series panels (one per key) plus a
per-repo breakdown table. It's a *skeleton*: wire the queries to your GitHub datasource and adjust the repo
filter. Keep it in Grafana Cloud alongside the existing telemetry dashboards.

> **Cost note:** both options ride the **free** Grafana Cloud tier (same as app telemetry). Option A adds
> no series; option B adds a handful of low-cardinality metrics. Watch the 10k-series cap as usual.

## Status

**Designed + scaffolded (this is the blueprint).** The live dashboard = install the datasource (A) + import
the JSON — a one-time Grafana setup, not a code change. The OTLP emit (B) is the deferred upgrade.
