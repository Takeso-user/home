#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SIM_NAME="${1:-iPhone 17}"

cd "$PROJECT_DIR"
if command -v xcodegen >/dev/null 2>&1; then
    xcodegen generate >/dev/null
fi

echo "🧪 Running iOS XCUITest suite on Simulator: ${SIM_NAME}..."
xcodebuild test \
    -project StrengthHudCompanion.xcodeproj \
    -scheme StrengthHudCompanion \
    -destination "platform=iOS Simulator,name=${SIM_NAME}" \
    -only-testing:StrengthHudCompanionUITests \
    CODE_SIGNING_ALLOWED=NO
