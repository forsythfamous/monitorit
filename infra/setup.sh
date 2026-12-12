#!/usr/bin/env bash
# Collects the web app's logs and metrics in a Log Analytics workspace.
# Run it with: bash infra/setup.sh   (APP must be set: export APP=monitorit-yourname)
set -euo pipefail
# Windows Git Bash turns /subscriptions/... into a C:/ path; this stops it (no effect elsewhere)
export MSYS_NO_PATHCONV=1
RG=rg-monitorit
APP=${APP:?Run export APP=monitorit-yourname first}

# Put the workspace in the same region as your app's plan
# The plan reports its region as e.g. "Sweden Central": turn that into swedencentral
LOC=$(az appservice plan show -g $RG -n plan-monitorit --query location -o tsv | tr -d ' ' | tr '[:upper:]' '[:lower:]')
echo "Region: $LOC"
az monitor log-analytics workspace create -g $RG -n law-monitorit -l "$LOC"
WS=$(az monitor log-analytics workspace show -g $RG -n law-monitorit --query id -o tsv)
APP_ID=$(az webapp show -g $RG -n $APP --query id -o tsv)

az monitor diagnostic-settings create --name to-law --resource $APP_ID --workspace $WS \
  --logs '[{"category":"AppServiceHTTPLogs","enabled":true},{"category":"AppServiceConsoleLogs","enabled":true}]' \
  --metrics '[{"category":"AllMetrics","enabled":true}]'
