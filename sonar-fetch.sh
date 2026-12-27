#!/bin/bash
# Fetch SonarQube measures and open issues into measures.json / issues.json.
#
# Usage:
#   export SONAR_TOKEN=<token>
#   bash sonar-fetch.sh           # fetch from the latest processed analysis
#   bash sonar-fetch.sh --scan    # run tests with coverage and the docker scan first, wait for processing, then fetch
set -euo pipefail
cd "$(dirname "$0")"

PROPERTIES_FILE="sonar-project.properties"
REPORT_TASK_FILE=".scannerwork/report-task.txt"
POLL_INTERVAL_SECONDS=3
POLL_MAX_ATTEMPTS=60
ISSUES_PAGE_SIZE=500
# SonarQube rejects requests beyond the first 10,000 results.
ISSUES_MAX_PAGES=20
CURL_OPTIONS=(-fsS --connect-timeout 10 --max-time 60)
# 12.5.0.4351_8.5.0. To bump: docker buildx imagetools inspect sonarsource/sonar-scanner-cli:<tag>
SCANNER_IMAGE="sonarsource/sonar-scanner-cli@sha256:8bb84373f00346f9a579adb7ccb2999f8cd050ab7167fa9ae08a16069de03c84"
METRIC_KEYS="bugs,vulnerabilities,code_smells,coverage,duplicated_lines_density,ncloc"

if [ "$#" -gt 1 ] || { [ "$#" -eq 1 ] && [ "$1" != "--scan" ]; }; then
  echo "error: unknown arguments: $*. Usage: bash sonar-fetch.sh [--scan]" >&2
  exit 64
fi

if [ -z "${SONAR_TOKEN:-}" ]; then
  echo "error: SONAR_TOKEN is not set. Run: export SONAR_TOKEN=<token>" >&2
  exit 1
fi

if ! command -v jq > /dev/null; then
  echo "error: jq is not installed or not on PATH" >&2
  exit 1
fi

PROJECT_KEY=$(grep '^sonar\.projectKey=' "$PROPERTIES_FILE" | cut -d= -f2-)
SERVER_URL=$(grep '^sonar\.host\.url=' "$PROPERTIES_FILE" | cut -d= -f2-)

# A failed run must not leave earlier results that could be read as current.
rm -f measures.json issues.json ce-task.json

if [ "${1:-}" = "--scan" ]; then
  echo "[scan] running tests with coverage..."
  source .claude/hooks/java-env.sh
  ./gradlew --console=plain jacocoTestReport

  echo "[scan] running sonar-scanner-cli..."
  docker run --rm --network="host" -e SONAR_TOKEN -v "$(pwd):/usr/src" \
    "$SCANNER_IMAGE" -Dsonar.working.directory=/usr/src/.scannerwork

  CE_TASK_URL=$(grep '^ceTaskUrl=' "$REPORT_TASK_FILE" | cut -d= -f2-)
  STATUS=""
  for _ in $(seq 1 "$POLL_MAX_ATTEMPTS"); do
    HTTP_CODE=$(curl "${CURL_OPTIONS[@]}" -u "$SONAR_TOKEN:" "$CE_TASK_URL" \
      -o ce-task.json -w '%{http_code}') || true
    case "$HTTP_CODE" in
      200) STATUS=$(jq -r '.task.status' ce-task.json) ;;
      4??)
        echo "error: polling the analysis failed with HTTP $HTTP_CODE; check SONAR_TOKEN" >&2
        exit 1
        ;;
      *) STATUS="" ;;
    esac
    echo "[scan] CE task status: ${STATUS:-unknown}"
    case "$STATUS" in SUCCESS | FAILED | CANCELED) break ;; esac
    sleep "$POLL_INTERVAL_SECONDS"
  done
  if [ "$STATUS" != "SUCCESS" ]; then
    echo "error: analysis did not reach SUCCESS (last status: ${STATUS:-unknown})" >&2
    exit 1
  fi
fi

echo "[fetch] measures.json"
curl "${CURL_OPTIONS[@]}" -u "$SONAR_TOKEN:" \
  "$SERVER_URL/api/measures/component?component=$PROJECT_KEY&metricKeys=$METRIC_KEYS" \
  -o measures.json

echo "[fetch] issues.json"
PAGES_DIRECTORY=$(mktemp -d)
trap 'rm -rf "$PAGES_DIRECTORY"' EXIT
PAGE_FILES=()
for PAGE in $(seq 1 "$ISSUES_MAX_PAGES"); do
  PAGE_FILE="$PAGES_DIRECTORY/$PAGE.json"
  curl "${CURL_OPTIONS[@]}" -u "$SONAR_TOKEN:" \
    "$SERVER_URL/api/issues/search?components=$PROJECT_KEY&resolved=false&ps=$ISSUES_PAGE_SIZE&p=$PAGE" \
    -o "$PAGE_FILE"
  PAGE_FILES+=("$PAGE_FILE")
  TOTAL_ISSUES=$(jq '.total' "$PAGE_FILE")
  if [ "$((PAGE * ISSUES_PAGE_SIZE))" -ge "$TOTAL_ISSUES" ]; then break; fi
done

# sonar-check.sh reads .total and .issues.
jq -cs '.[0] + {issues: (map(.issues) | add), components: (map(.components // []) | add | unique_by(.key))}' \
  "${PAGE_FILES[@]}" > issues.json

echo "[done] open issues: $TOTAL_ISSUES"
ISSUES_LIMIT=$((ISSUES_MAX_PAGES * ISSUES_PAGE_SIZE))
if [ "$TOTAL_ISSUES" -gt "$ISSUES_LIMIT" ]; then
  echo "warning: issues.json holds only the first $ISSUES_LIMIT of $TOTAL_ISSUES issues" >&2
fi
