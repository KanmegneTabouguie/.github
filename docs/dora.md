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

## Chosen path — OTLP → Mimir (no GitHub datasource, no PAT)

Reuses the **OTLP push token the platform already has** — no `grafana-github-datasource` plugin, no
GitHub PAT. The only Grafana API token needed is for the one-time **dashboard import** (the same
`GRAFANA_TOKEN` service-account token used by `grafana-alerts/apply.sh`).

```
deploy.yml  ──(on finish)──►  dora-emit.yml (reusable)  ──OTLP──►  Grafana Cloud → Mimir
                              emits delta counters/gauges           dora_deployments_total{repo,env,result}
                              via GRAFANA_CLOUD_OTLP_TOKEN           dora_lead_time_seconds{repo,env}
                                                                            │
                           dashboards/dora.json (PromQL on grafanacloud-prom) ◄── import via apply.sh (GRAFANA_TOKEN)
```

### The pieces (built)

- **`.github/workflows/dora-emit.yml`** — reusable; called at the end of a deploy with `result` + `sha`,
  emits `dora_deployments_total` (delta counter) + `dora_lead_time_seconds` (commit→deploy) over OTLP.
- **`dashboards/dora.json`** — 4 DORA panels (frequency / lead time / change-failure-rate / result split)
  + per-repo table, PromQL on the Mimir datasource (`grafanacloud-prom`).
- **`shared-infra/deploy/grafana-dora/apply.sh`** — imports the dashboard via the Grafana API.

### Wire it into a deploy (per repo)

Add a trailing job to the repo's `deploy.yml` + the two OTLP secrets (`GRAFANA_CLOUD_OTLP_ENDPOINT`,
`GRAFANA_CLOUD_OTLP_TOKEN`):

```yaml
  dora:
    needs: [deploy]
    if: always()
    uses: KanmegneTabouguie/.github/.github/workflows/dora-emit.yml@main
    with: { result: ${{ needs.deploy.result }}, sha: ${{ github.sha }} }
    secrets:
      otlp-endpoint: ${{ secrets.GRAFANA_CLOUD_OTLP_ENDPOINT }}
      otlp-token:    ${{ secrets.GRAFANA_CLOUD_OTLP_TOKEN }}
```

### Import the dashboard (one command, no UI)

```bash
GRAFANA_URL=https://kanmegnea.grafana.net GRAFANA_TOKEN=glsa_… \
  bash shared-infra/deploy/grafana-dora/apply.sh
```

> **Cost:** a handful of low-cardinality series on the **free** Grafana Cloud tier (watch the 10k cap).

## Status

**Built (OTLP→Mimir).** Remaining = (1) **import the dashboard** — needs your `GRAFANA_TOKEN` (run
`apply.sh`); (2) **wire `dora-emit` into each deploying repo** + its OTLP secrets so data flows. Data
accrues forward (no backfill). The GitHub-datasource variant stays documented as the alt if history is
needed later.
