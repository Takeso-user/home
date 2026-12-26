#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# scripts/secrets.sh — macOS Keychain Secret Vault for Strength HUD
#
# Checks service `pl.sergiuszmalcew.strengthhud` first, then falls back to the
# shared developer vault `pl.sergiuszmalcew.biblereader` so Apple / Google Play
# developer keys work immediately without duplicating secrets.
#
# Usage:
#   ./scripts/secrets.sh status
#   ./scripts/secrets.sh get <KEY>
#   ./scripts/secrets.sh get-file <KEY> <DEST>
#   ./scripts/secrets.sh set <KEY> <VALUE>
#   ./scripts/secrets.sh set-file <KEY> <SRC>
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

PRIMARY_SERVICE="pl.sergiuszmalcew.strengthhud"
FALLBACK_SERVICE="pl.sergiuszmalcew.biblereader"

ALL_KEYS=(
    "APPLE_KEY_ID"
    "APPLE_ISSUER_ID"
    "APPLE_PRIVATE_KEY_P8_B64"
    "ANDROID_KEYSTORE_PASSWORD"
    "ANDROID_KEY_ALIAS"
    "ANDROID_KEY_PASSWORD"
    "ANDROID_UPLOAD_KEYSTORE_B64"
    "GOOGLE_PLAY_SERVICE_ACCOUNT_B64"
)

keychain_get_from() {
    local svc="$1"
    local key="$2"
    security find-generic-password -s "$svc" -a "$key" -w 2>/dev/null || true
}

keychain_get() {
    local key="$1"
    local val
    val="$(keychain_get_from "$PRIMARY_SERVICE" "$key")"
    if [ -n "$val" ]; then
        printf '%s' "$val"
        return 0
    fi
    val="$(keychain_get_from "$FALLBACK_SERVICE" "$key")"
    if [ -n "$val" ]; then
        printf '%s' "$val"
        return 0
    fi
    return 1
}

keychain_source() {
    local key="$1"
    if security find-generic-password -s "$PRIMARY_SERVICE" -a "$key" >/dev/null 2>&1; then
        echo "$PRIMARY_SERVICE"
        return 0
    fi
    if security find-generic-password -s "$FALLBACK_SERVICE" -a "$key" >/dev/null 2>&1; then
        echo "$FALLBACK_SERVICE (shared)"
        return 0
    fi
    return 1
}

CMD="${1:-status}"
case "$CMD" in
    status)
        echo "macOS Keychain Secret Vault (Strength HUD)"
        echo "  Primary:  $PRIMARY_SERVICE"
        echo "  Fallback: $FALLBACK_SERVICE"
        echo ""
        for k in "${ALL_KEYS[@]}"; do
            if src="$(keychain_source "$k")"; then
                printf "  ✓ %-34s [%s]\n" "$k" "$src"
            else
                printf "  ✗ %-34s [MISSING]\n" "$k"
            fi
        done
        ;;
    get)
        KEY="${2:?Usage: secrets.sh get <KEY>}"
        keychain_get "$KEY"
        ;;
    get-file)
        KEY="${2:?Usage: secrets.sh get-file <KEY> <DEST>}"
        DEST="${3:?Usage: secrets.sh get-file <KEY> <DEST>}"
        B64="$(keychain_get "$KEY")"
        if [ -z "$B64" ]; then
            echo "✗ Secret $KEY not found in Keychain" >&2
            exit 1
        fi
        mkdir -p "$(dirname "$DEST")"
        printf '%s' "$B64" | base64 -d > "$DEST"
        chmod 600 "$DEST"
        ;;
    set)
        KEY="${2:?Usage: secrets.sh set <KEY> <VALUE>}"
        VAL="${3:?Usage: secrets.sh set <KEY> <VALUE>}"
        security add-generic-password -U -s "$PRIMARY_SERVICE" -a "$KEY" -w "$VAL" >/dev/null
        echo "✓ Stored $KEY in $PRIMARY_SERVICE"
        ;;
    set-file)
        KEY="${2:?Usage: secrets.sh set-file <KEY> <SRC>}"
        SRC="${3:?Usage: secrets.sh set-file <KEY> <SRC>}"
        B64="$(base64 < "$SRC" | tr -d '\r\n')"
        security add-generic-password -U -s "$PRIMARY_SERVICE" -a "$KEY" -w "$B64" >/dev/null
        echo "✓ Stored file $SRC as $KEY in $PRIMARY_SERVICE"
        ;;
    *)
        echo "Usage: $0 {status|get|get-file|set|set-file}" >&2
        exit 1
        ;;
esac
