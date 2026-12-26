#!/usr/bin/env bash
set -euo pipefail

# ─────────────────────────────────────────────────────────────────────────────
# publish_testflight.sh — Headless Archive, Validate & Upload to TestFlight
#
# Usage:
#   ./scripts/publish_testflight.sh                  # Auto-bump build + upload to TestFlight
#   ./scripts/publish_testflight.sh --no-bump        # Upload current build without incrementing
#   ./scripts/publish_testflight.sh --validate-only  # Archive + export + Apple validate (no upload)
#   ./scripts/publish_testflight.sh --archive-only   # Build .xcarchive only
# ─────────────────────────────────────────────────────────────────────────────

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SCHEME="StrengthHudCompanion"
TEAM_ID="YX94DR995G"
BUNDLE_ID="pl.sergiuszmalcew.strengthhud"
INFO_PLIST="${PROJECT_DIR}/StrengthHudCompanion/Info.plist"
PROJECT_YML="${PROJECT_DIR}/project.yml"
ARCHIVE_PATH="${PROJECT_DIR}/build/${SCHEME}.xcarchive"
EXPORT_PATH="${PROJECT_DIR}/build/TestFlightExport"
EXPORT_OPTIONS_PLIST="${PROJECT_DIR}/build/ExportOptions.plist"
DERIVED_DATA="${PROJECT_DIR}/build/DerivedData"

ARCHIVE_ONLY=false
VALIDATE_ONLY=false
AUTO_BUMP=true

while [[ $# -gt 0 ]]; do
    case "$1" in
        --archive-only)  ARCHIVE_ONLY=true; shift ;;
        --validate-only) VALIDATE_ONLY=true; shift ;;
        --bump)          AUTO_BUMP=true; shift ;;
        --no-bump)       AUTO_BUMP=false; shift ;;
        *)               shift ;;
    esac
done

GREEN='\033[0;32m'
CYAN='\033[0;36m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${CYAN}===================================================${NC}"
echo -e "${CYAN}🚀 Strength HUD iOS Automated TestFlight Publisher${NC}"
echo -e "${CYAN}===================================================${NC}"

SECRETS_SCRIPT="${PROJECT_DIR}/../../scripts/secrets.sh"
SECRETS_TMPDIR=""
cleanup_secrets() {
    if [ -n "${SECRETS_TMPDIR}" ] && [ -d "${SECRETS_TMPDIR}" ]; then
        rm -rf "${SECRETS_TMPDIR}"
    fi
}
trap cleanup_secrets EXIT

if [ -x "$SECRETS_SCRIPT" ]; then
    APPLE_KEY_ID="${APPLE_KEY_ID:-$("$SECRETS_SCRIPT" get APPLE_KEY_ID 2>/dev/null || true)}"
    APPLE_ISSUER_ID="${APPLE_ISSUER_ID:-$("$SECRETS_SCRIPT" get APPLE_ISSUER_ID 2>/dev/null || true)}"
fi

KEY_ID="${APPLE_KEY_ID:-XFFL8G5R5T}"
ISSUER_ID="${APPLE_ISSUER_ID:-da827854-990e-48b1-b23c-e0afb4693929}"
KEY_PATH="${APPLE_PRIVATE_KEY_PATH:-}"

if [ -z "$KEY_PATH" ] && [ -x "$SECRETS_SCRIPT" ]; then
    SECRETS_TMPDIR="$(mktemp -d)"
    chmod 700 "$SECRETS_TMPDIR"
    KC_KEY_PATH="${SECRETS_TMPDIR}/AuthKey_${KEY_ID}.p8"
    if "$SECRETS_SCRIPT" get-file "APPLE_PRIVATE_KEY_P8_B64" "$KC_KEY_PATH" 2>/dev/null; then
        KEY_PATH="$KC_KEY_PATH"
        export API_PRIVATE_KEYS_DIR="$SECRETS_TMPDIR"
        export APPLE_PRIVATE_KEY_PATH="$KC_KEY_PATH"
        export APPLE_KEY_ID="$KEY_ID"
        export APPLE_ISSUER_ID="$ISSUER_ID"
    fi
fi

if [ -z "$KEY_PATH" ] || [ ! -f "$KEY_PATH" ]; then
    echo -e "${RED}✗ Error: App Store Connect AuthKey_${KEY_ID}.p8 not found in macOS Keychain.${NC}"
    exit 1
fi

echo -e "  ✓ Bundle ID:        ${BUNDLE_ID}"
echo -e "  ✓ Developer Team:   ${TEAM_ID}"
echo -e "  ✓ API Key ID:       ${KEY_ID}"

# Auto-bump CFBundleVersion
if [ "$AUTO_BUMP" = true ]; then
    CURRENT_BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "${INFO_PLIST}" 2>/dev/null || echo "1")
    NEW_BUILD=$((CURRENT_BUILD + 1))
    echo -e "${CYAN}▶ Auto-bumping build number: ${CURRENT_BUILD} → ${NEW_BUILD}${NC}"
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${NEW_BUILD}" "${INFO_PLIST}"
    sed -i '' -e "s/CFBundleVersion: .*/CFBundleVersion: \"${NEW_BUILD}\"/" "${PROJECT_YML}"
    if command -v xcodegen >/dev/null 2>&1; then
        (cd "${PROJECT_DIR}" && xcodegen generate >/dev/null)
    fi
fi

CURRENT_VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "${INFO_PLIST}" 2>/dev/null || echo "2.1.3")
CURRENT_BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "${INFO_PLIST}" 2>/dev/null || echo "4")
echo -e "  ✓ App Version:      ${CURRENT_VERSION} (Build ${CURRENT_BUILD})"

mkdir -p "${PROJECT_DIR}/build"
rm -rf "${ARCHIVE_PATH}" "${EXPORT_PATH}"

echo -e "\n${CYAN}▶ Step 1: Building Release Archive...${NC}"
xcodebuild archive \
    -project "${PROJECT_DIR}/${SCHEME}.xcodeproj" \
    -scheme "${SCHEME}" \
    -destination "generic/platform=iOS" \
    -configuration Release \
    -archivePath "${ARCHIVE_PATH}" \
    -derivedDataPath "${DERIVED_DATA}" \
    -allowProvisioningUpdates \
    -authenticationKeyPath "${KEY_PATH}" \
    -authenticationKeyID "${KEY_ID}" \
    -authenticationKeyIssuerID "${ISSUER_ID}" \
    DEVELOPMENT_TEAM="${TEAM_ID}" \
    CODE_SIGN_STYLE=Automatic

echo -e "${GREEN}✓ Archive created:${NC} ${ARCHIVE_PATH}"

if [ "$ARCHIVE_ONLY" = true ]; then
    open "${ARCHIVE_PATH}" || true
    exit 0
fi

echo -e "\n${CYAN}▶ Step 2: Exporting signed IPA for App Store Connect...${NC}"
cat > "${EXPORT_OPTIONS_PLIST}" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>app-store-connect</string>
	<key>destination</key>
	<string>export</string>
	<key>signingStyle</key>
	<string>automatic</string>
	<key>teamID</key>
	<string>${TEAM_ID}</string>
	<key>manageAppVersionAndBuildNumber</key>
	<true/>
	<key>uploadSymbols</key>
	<true/>
</dict>
</plist>
EOF

xcodebuild -exportArchive \
    -archivePath "${ARCHIVE_PATH}" \
    -exportOptionsPlist "${EXPORT_OPTIONS_PLIST}" \
    -exportPath "${EXPORT_PATH}" \
    -allowProvisioningUpdates \
    -authenticationKeyPath "${KEY_PATH}" \
    -authenticationKeyID "${KEY_ID}" \
    -authenticationKeyIssuerID "${ISSUER_ID}"

IPA_FILE="${EXPORT_PATH}/${SCHEME}.ipa"
if [ ! -f "${IPA_FILE}" ]; then
    echo -e "${RED}✗ Export failed: ${IPA_FILE} not found.${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Exported signed IPA:${NC} ${IPA_FILE}"

echo -e "\n${CYAN}▶ Step 3: Validating IPA with Apple...${NC}"
xcrun altool --validate-app \
    -f "${IPA_FILE}" \
    -t ios \
    --api-key "${KEY_ID}" \
    --api-issuer "${ISSUER_ID}"
echo -e "${GREEN}✓ Package validated by Apple!${NC}"

if [ "$VALIDATE_ONLY" = true ]; then
    exit 0
fi

echo -e "\n${CYAN}▶ Step 4: Uploading to TestFlight...${NC}"
xcrun altool --upload-app \
    -f "${IPA_FILE}" \
    -t ios \
    --api-key "${KEY_ID}" \
    --api-issuer "${ISSUER_ID}" \
    --show-progress

echo -e "\n${GREEN}🎉 Successfully uploaded Strength HUD ${CURRENT_VERSION} (Build ${CURRENT_BUILD}) to TestFlight!${NC}"

if [ -x "${PROJECT_DIR}/scripts/status.sh" ]; then
    echo -e "\n${CYAN}▶ Checking updated App Store Connect status...${NC}"
    "${PROJECT_DIR}/scripts/status.sh" || true
fi
