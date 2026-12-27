#!/usr/bin/env bash
# Zero-dependency automated regression test runner for ClearTask.
# Compiles Sources/TelemetryMath.swift + Tests/run_tests.swift and runs assertions.

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TMP_BIN="$(mktemp "${TMPDIR:-/tmp}/cleartask_tests.XXXXXX")"
trap 'rm -f "$TMP_BIN"' EXIT

swiftc -swift-version 5 \
    "$PROJECT_DIR/Sources/TelemetryMath.swift" \
    "$PROJECT_DIR/Sources/IntelligenceEngine.swift" \
    "$PROJECT_DIR/Sources/DiagnosticsEngine.swift" \
    "$PROJECT_DIR/Sources/DashboardConfig.swift" \
    "$PROJECT_DIR/Sources/InsightsEngine.swift" \
    "$PROJECT_DIR/Sources/TrendPersistence.swift" \
    "$PROJECT_DIR/Sources/ProcessSafety.swift" \
    "$PROJECT_DIR/Sources/StorageInsights.swift" \
    "$PROJECT_DIR/Sources/ThemeMath.swift" \
    "$PROJECT_DIR/Tests/run_tests.swift" \
    -o "$TMP_BIN"

"$TMP_BIN"
