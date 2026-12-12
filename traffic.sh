#!/usr/bin/env bash
# Visits the app 20 times: the home page, a page that does not exist (404) and the broken page (500).
URL=${APP_URL:?Run export APP_URL=https://your-app.azurewebsites.net first}
for i in $(seq 1 20); do
  curl -s -o /dev/null $URL/
  curl -s -o /dev/null $URL/missing
  curl -s -o /dev/null $URL/error
done
echo "Sent 60 requests to $URL"
