#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SECRETS_SCRIPT="${SCRIPT_DIR}/../../../scripts/secrets.sh"
SECRETS_TMPDIR=""
cleanup_secrets() {
    if [ -n "${SECRETS_TMPDIR}" ] && [ -d "${SECRETS_TMPDIR}" ]; then
        rm -rf "${SECRETS_TMPDIR}"
    fi
}
trap cleanup_secrets EXIT

export APPLE_BUNDLE_ID="${APPLE_BUNDLE_ID:-pl.sergiuszmalcew.strengthhud}"

if [ -z "${APPLE_PRIVATE_KEY:-}" ] && [ -z "${APPLE_PRIVATE_KEY_PATH:-}" ] && [ -x "$SECRETS_SCRIPT" ]; then
    export APPLE_KEY_ID="${APPLE_KEY_ID:-$("$SECRETS_SCRIPT" get APPLE_KEY_ID 2>/dev/null || echo XFFL8G5R5T)}"
    export APPLE_ISSUER_ID="${APPLE_ISSUER_ID:-$("$SECRETS_SCRIPT" get APPLE_ISSUER_ID 2>/dev/null || echo da827854-990e-48b1-b23c-e0afb4693929)}"
    SECRETS_TMPDIR="$(mktemp -d)"
    chmod 700 "$SECRETS_TMPDIR"
    P8_TMP="${SECRETS_TMPDIR}/AuthKey_${APPLE_KEY_ID}.p8"
    if "$SECRETS_SCRIPT" get-file "APPLE_PRIVATE_KEY_P8_B64" "$P8_TMP" 2>/dev/null; then
        export APPLE_PRIVATE_KEY_PATH="$P8_TMP"
    fi
fi

swift "${SCRIPT_DIR}/app_store_status.swift" "$@"
