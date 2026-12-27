#!/bin/bash
set -euo pipefail
IFS=$'\n\t'

cd "$(dirname "$0")"
source .claude/hooks/java-env.sh

echo "=== Verification Loop ==="

echo ""
echo "[1/4] Code formatting & style (ktlint)..."
ktlint "src/**/*.kt" "*.kts"

echo ""
echo "[2/4] Compilation, warnings as errors (gradlew testClasses)..."
./gradlew --console=plain testClasses

echo ""
echo "[3/4] Tests (gradlew test)..."
./gradlew --console=plain test

echo ""
echo "[4/4] SonarQube findings of the last scan (sonar-check.sh)..."
bash sonar-check.sh

echo ""
echo "✓ All checks passed!"
