# MonitorIt: See What Your App Is Doing

A tiny Node.js web app on Azure App Service, wired into Azure Monitor:
HTTP and console logs go to a Log Analytics workspace, KQL queries answer
"how many requests, how many errors, which pages are slow", and a metric
alert sends an email when the app throws server errors.

```
 curl / traffic.sh ──► App Service (Linux, B1, Node 22)
                           │  diagnostic setting "to-law"
                           ├─► AppServiceHTTPLogs ─┐
                           ├─► AppServiceConsoleLogs ─► Log Analytics (law-monitorit) ◄── queries/*.kql
                           └─► AllMetrics ─────────┘
                           │
                           └─ Http5xx metric ─► alert http-5xx (>5 in 5 min) ─► action group ─► email
```

## What is in the repo

| Path | What it does |
|---|---|
| `app/index.js` | Web app with three routes: `/` (200), `/missing` (404), `/error` (500 + `ERROR` console line) |
| `infra/setup.sh` | Creates workspace `law-monitorit` in the plan's region and the diagnostic setting sending HTTP logs, console logs and metrics to it |
| `infra/alert.sh` | Creates action group `ag-monitorit` (email) and metric alert `http-5xx` |
| `traffic.sh` | Sends 60 requests (20 × each route) to generate data |
| `queries/requests-errors.kql` | Requests and errors per 15 minutes |
| `queries/slowest-pages.kql` | p95 response time and hits per page |
| `dashboards/app-health.json` | Azure Workbook "MonitorIt app health" (exported JSON): requests/errors timechart, status-code pie, slowest pages, console ERROR lines |
| `docs/results-2026-12-12.md` | Real output from the lab run, and the gotchas hit |
| `docs/screenshots/` | Portal cross-check (Observability Agent) |

## Run it

Needs Azure CLI (logged in), Node.js and `zip`.

```bash
export APP=monitorit-<your-github-user>
export APP_URL=https://$APP.azurewebsites.net

# 1. App
az group create -n rg-monitorit -l northeurope
az appservice plan create -n plan-monitorit -g rg-monitorit -l swedencentral --is-linux --sku B1
az webapp create -n $APP -g rg-monitorit -p plan-monitorit --runtime NODE:22-lts
(cd app && zip -j ~/monitorit-app.zip index.js package.json)
az webapp deploy -g rg-monitorit -n $APP --src-path ~/monitorit-app.zip --type zip

# 2. Logs and metrics to Log Analytics
az provider register --namespace Microsoft.Insights   # once per subscription
bash infra/setup.sh

# 3. Alert (email)
export EMAIL=you@example.com
bash infra/alert.sh

# 4. Traffic, wait ~10 minutes, then query
bash traffic.sh
az extension add --name log-analytics
WS_ID=$(az monitor log-analytics workspace show -g rg-monitorit -n law-monitorit --query customerId -o tsv)
az monitor log-analytics query -w $WS_ID --analytics-query @queries/requests-errors.kql -o table
az monitor log-analytics query -w $WS_ID --analytics-query @queries/slowest-pages.kql -o table
```

## Dashboard

`dashboards/app-health.json` is the Azure Workbook **MonitorIt app health**, deployed in `rg-monitorit` and exported from Azure.
It has four tiles, all over the last 24 hours: requests and errors per 15 minutes, requests by status code, slowest pages (p95) and `ERROR` lines in the console logs.

To import it: Portal → Monitor → Workbooks → New → Advanced editor (`</>`) → Gallery Template → paste the file, replace `<subscription-id>` with your own, Apply, Save.

## Results

From the run on 12 December 2026 (120 requests, full output in [docs/results-2026-12-12.md](docs/results-2026-12-12.md)):

| Check | Result |
|---|---|
| Requests / errors in the 15-min bin | 120 / 80 (40 × 404 + 40 × 500) |
| p95 latency | `/error` 11 ms, `/` 10 ms, `/missing` 2 ms |
| `ERROR` lines in console logs | 40, one per 500 |
| Alert `http-5xx` | Fired 10:21 UTC (Sev 2), email sent via `ag-monitorit`, auto-resolved after errors stopped |

### Cross-check in the portal

The same numbers from the Log Analytics **Observability Agent** (portal, workspace `law-monitorit` → Logs → Agent):

![Agent counts 40 HTTP 500 responses](docs/screenshots/agent-500-count.png)

![Agent breakdown: 40 each of 200, 404 and 500 by path](docs/screenshots/agent-status-by-path.png)

The agent is AI-generated output; the KQL queries in `queries/` are the source of truth, and both agree.

## Lessons

- **Register the resource provider first.** A new subscription returns
  `Please register the subscription ... with Microsoft.Insights` when creating a diagnostic setting.
  Re-logging does nothing; `az provider register --namespace Microsoft.Insights` fixes it.
- **Logs are not instant.** Diagnostic logs land in Log Analytics after about 5–15 minutes;
  an empty query result right after sending traffic is normal.
- **Metrics vs logs.** The alert uses the `Http5xx` platform metric (fast, cheap, auto-resolves);
  the KQL queries use logs (detailed, per request, for investigation).
- **Scripts are re-runnable.** `infra/setup.sh` updates the existing workspace and setting instead of failing.

## Cost and clean-up

B1 plan ≈ US$13/month; Log Analytics charges per GB ingested (this lab ingests almost nothing).
Delete everything when done:

```bash
az group delete -n rg-monitorit --yes --no-wait
```
