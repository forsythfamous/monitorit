#!/usr/bin/env bash
# Emails you when the app returns more than 5 server errors (HTTP 500) in 5 minutes.
# Run it with: bash infra/alert.sh   (APP and EMAIL must be set)
set -euo pipefail
# Windows Git Bash turns /subscriptions/... into a C:/ path; this stops it (no effect elsewhere)
export MSYS_NO_PATHCONV=1
RG=rg-monitorit
APP=${APP:?Run export APP=monitorit-yourname first}
EMAIL=${EMAIL:?Run export EMAIL=you@example.com first}
APP_ID=$(az webapp show -g $RG -n $APP --query id -o tsv)

az monitor action-group create --name ag-monitorit --resource-group $RG --short-name monitorit --action email me $EMAIL

az monitor metrics alert create -g $RG -n http-5xx --scopes $APP_ID \
  --condition "total Http5xx > 5" --window-size 5m --evaluation-frequency 1m \
  --action ag-monitorit --description "More than 5 server errors in 5 minutes"
