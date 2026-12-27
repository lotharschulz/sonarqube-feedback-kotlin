#!/bin/bash
# Fail when the last SonarQube fetch has open issues (issues.json) or misses a
# quality limit (measures.json).
#
# Exit codes: 0 all good, or not fetched yet; 1 findings or an unreadable file
set -euo pipefail
cd "$(dirname "$0")"

ISSUES_FILE="issues.json"
MEASURES_FILE="measures.json"
# stop-verify.sh shows the agent only the last 150 lines.
MAX_LISTED_ISSUES=50
MIN_COVERAGE=90
MAX_DUPLICATION=3
MAX_FINDINGS=0

FAILED=0

check_issues() {
  local total
  if [ ! -f "$ISSUES_FILE" ]; then
    echo "no $ISSUES_FILE, skipped"
    return
  fi
  if ! total=$(jq -e '.total | numbers' "$ISSUES_FILE"); then
    echo "error: $ISSUES_FILE is unreadable. Fetch it again: bash sonar-fetch.sh"
    FAILED=1
    return
  fi
  if [ "$total" -eq 0 ]; then
    echo "no open issues"
    return
  fi
  jq -r --argjson max "$MAX_LISTED_ISSUES" '.issues[:$max][]
    | "\(.component | sub("^[^:]*:"; "")):\(.line // 1): \(.message) (\(.rule))"' "$ISSUES_FILE"
  echo "$total open issues (at most $MAX_LISTED_ISSUES listed)"
  FAILED=1
}

check_measures() {
  local violations
  if [ ! -f "$MEASURES_FILE" ]; then
    echo "no $MEASURES_FILE, skipped"
    return
  fi
  if ! violations=$(jq -rn --argjson coverage "$MIN_COVERAGE" --argjson duplication "$MAX_DUPLICATION" \
    --argjson findings "$MAX_FINDINGS" '
      input
      | (.component.measures | map({(.metric): (.value | tonumber)}) | add // {}) as $actual
      | def at_least($metric; $limit):
          $actual[$metric] as $value
          | if $value == null then "\($metric): no value reported, required at least \($limit)"
            elif $value < $limit then "\($metric): \($value), required at least \($limit)"
            else empty end;
        def at_most($metric; $limit):
          $actual[$metric] as $value
          | if $value == null then "\($metric): no value reported, allowed at most \($limit)"
            elif $value > $limit then "\($metric): \($value), allowed at most \($limit)"
            else empty end;
        at_least("coverage"; $coverage),
        at_most("duplicated_lines_density"; $duplication),
        at_most("bugs", "vulnerabilities", "code_smells"; $findings)
    ' "$MEASURES_FILE"); then
    echo "error: $MEASURES_FILE is unreadable. Fetch it again: bash sonar-fetch.sh"
    FAILED=1
    return
  fi
  if [ -z "$violations" ]; then
    echo "all measures within limits"
    return
  fi
  echo "$violations"
  FAILED=1
}

check_issues
check_measures

if [ "$FAILED" -ne 0 ]; then
  echo "Results are from the last scan. Fix the code or add tests, then refresh them: bash sonar-fetch.sh --scan"
  echo "Do not edit or delete the result files or change the limits. If the scan cannot run, tell the user."
  exit 1
fi
