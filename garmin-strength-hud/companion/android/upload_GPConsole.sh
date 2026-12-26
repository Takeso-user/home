#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# upload_GPConsole.sh — Build, Sign & Publish Strength HUD Android to Google Play
#
# Usage:
#   ./upload_GPConsole.sh                      # Auto-bump versionCode/patch + build + upload to internal
#   ./upload_GPConsole.sh --status             # Check live Google Play Console tracks & releases
#   ./upload_GPConsole.sh --track=alpha        # Upload to alpha / beta / production
#   ./upload_GPConsole.sh --no-bump            # Publish current version without bumping
#   ./upload_GPConsole.sh --build-only         # Build signed AAB + APK locally without uploading
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if [ -z "${ANDROID_HOME:-}" ] && [ -d "$HOME/Library/Android/sdk" ]; then
    export ANDROID_HOME="$HOME/Library/Android/sdk"
fi

MODE="publish"
TRACK="internal"
AUTO_BUMP=true

for arg in "$@"; do
    case "$arg" in
        --status|status)  MODE="status" ;;
        --build-only)     MODE="build-only"; AUTO_BUMP=false ;;
        --track=*)        TRACK="${arg#*=}" ;;
        --no-bump)        AUTO_BUMP=false ;;
        --bump)           AUTO_BUMP=true ;;
        -h|--help)
            echo "Usage: ./upload_GPConsole.sh [--status|--build-only] [--track=internal|alpha|beta|production] [--no-bump]"
            exit 0
            ;;
    esac
done

SECRETS_SCRIPT="${SCRIPT_DIR}/../../scripts/secrets.sh"
SECRETS_TMPDIR=""
cleanup_secrets() {
    if [ -n "${SECRETS_TMPDIR}" ] && [ -d "${SECRETS_TMPDIR}" ]; then
        rm -rf "${SECRETS_TMPDIR}"
    fi
}
trap cleanup_secrets EXIT

if [ -x "$SECRETS_SCRIPT" ]; then
    SECRETS_TMPDIR="$(mktemp -d)"
    chmod 700 "$SECRETS_TMPDIR"

    if [ -z "${GOOGLE_PLAY_JSON_PATH:-}" ]; then
        if "$SECRETS_SCRIPT" get-file "GOOGLE_PLAY_SERVICE_ACCOUNT_B64" "${SECRETS_TMPDIR}/play-service-account.json" 2>/dev/null; then
            export GOOGLE_PLAY_JSON_PATH="${SECRETS_TMPDIR}/play-service-account.json"
        fi
    fi

    if [ "$MODE" != "status" ] && [ -z "${ANDROID_KEYSTORE_PATH:-}" ]; then
        if "$SECRETS_SCRIPT" get-file "ANDROID_UPLOAD_KEYSTORE_B64" "${SECRETS_TMPDIR}/upload-keystore.jks" 2>/dev/null; then
            export ANDROID_KEYSTORE_PATH="${SECRETS_TMPDIR}/upload-keystore.jks"
            export ANDROID_KEYSTORE_PASSWORD="$("$SECRETS_SCRIPT" get ANDROID_KEYSTORE_PASSWORD 2>/dev/null || true)"
            export ANDROID_KEY_ALIAS="$("$SECRETS_SCRIPT" get ANDROID_KEY_ALIAS 2>/dev/null || true)"
            export ANDROID_KEY_PASSWORD="$("$SECRETS_SCRIPT" get ANDROID_KEY_PASSWORD 2>/dev/null || true)"
        fi
    fi
fi

if [ "$MODE" = "status" ]; then
    node "${SCRIPT_DIR}/scripts/play_api.mjs" --status
    exit 0
fi

# Auto-bump versionCode and patch versionName in app/build.gradle.kts
if [ "$AUTO_BUMP" = true ]; then
    python3 - "${SCRIPT_DIR}/app/build.gradle.kts" <<'PY'
import re, sys
p = sys.argv[1]
txt = open(p, "r", encoding="utf-8").read()
m_code = re.search(r"versionCode\s*=\s*(\d+)", txt)
m_name = re.search(r'versionName\s*=\s*"(\d+)\.(\d+)\.(\d+)"', txt)
if m_code and m_name:
    new_code = int(m_code.group(1)) + 1
    new_name = f"{m_name.group(1)}.{m_name.group(2)}.{int(m_name.group(3)) + 1}"
    txt = re.sub(r"versionCode\s*=\s*\d+", f"versionCode = {new_code}", txt, count=1)
    txt = re.sub(r'versionName\s*=\s*"\d+\.\d+\.\d+"', f'versionName = "{new_name}"', txt, count=1)
    open(p, "w", encoding="utf-8").write(txt)
    print(f"▶ Auto-bumped Android version → {new_name} (versionCode={new_code})")
PY
fi

echo "▶ Building signed release AAB + APK..."
./gradlew testDebugUnitTest bundleRelease assembleRelease

AAB_FILE="${SCRIPT_DIR}/app/build/outputs/bundle/release/app-release.aab"
if [ ! -f "$AAB_FILE" ]; then
    echo "✗ Missing AAB: $AAB_FILE"
    exit 1
fi
echo "✓ Built signed AAB: $AAB_FILE ($(du -h "$AAB_FILE" | awk '{print $1}'))"

if [ "$MODE" = "build-only" ]; then
    exit 0
fi

node "${SCRIPT_DIR}/scripts/play_api.mjs" --upload "$AAB_FILE" --track "$TRACK"
node "${SCRIPT_DIR}/scripts/play_api.mjs" --status || true
