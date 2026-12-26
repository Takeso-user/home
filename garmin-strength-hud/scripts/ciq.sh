#!/usr/bin/env zsh
set -euo pipefail

APP_DIR="/Users/sergiuszmalcew/projects/home/garmin-strength-hud"
CIQ_ROOT="$HOME/Library/Application Support/Garmin/ConnectIQ"

resolve_sdk_bin() {
  if [[ -f "$CIQ_ROOT/current-sdk.cfg" ]]; then
    local cfg_dir
    cfg_dir="$(tr -d '\r\n' < "$CIQ_ROOT/current-sdk.cfg")"
    cfg_dir="${cfg_dir%/}"
    if [[ -x "$cfg_dir/bin/monkeyc" ]]; then
      echo "$cfg_dir/bin"
      return 0
    fi
  fi
  local latest
  latest="$(ls -d "$CIQ_ROOT/Sdks"/connectiq-sdk-mac-* 2>/dev/null | sort | tail -n 1 || true)"
  if [[ -n "$latest" && -x "$latest/bin/monkeyc" ]]; then
    echo "$latest/bin"
    return 0
  fi
  echo "ERROR: Garmin Connect IQ SDK not found in $CIQ_ROOT/Sdks" >&2
  exit 1
}

ensure_simulator() {
  local sdk_bin="$1"
  if ! pgrep -f "ConnectIQ.app/Contents/MacOS/simulator" >/dev/null 2>&1; then
    echo "Launching Garmin Connect IQ Simulator..."
    "$sdk_bin/connectiq" >/dev/null 2>&1 &
    sleep 3
  fi
}

CMD="${1:-run}"
DEVICE="${2:-fenix7x}"

cd "$APP_DIR"
mkdir -p bin

case "$CMD" in
  verify)
    echo "=== Verifying Resources & i18n ==="
    python3 scripts/verify_resources.py
    ;;
  build)
    SDK_BIN="$(resolve_sdk_bin)"
    echo "=== Building Debug .prg for $DEVICE ==="
    "$SDK_BIN/monkeyc" -d "$DEVICE" -f monkey.jungle -o "bin/StrengthHUD-${DEVICE}.prg" -y developer_key.der -l 3 -w
    ls -lh "bin/StrengthHUD-${DEVICE}.prg"
    ;;
  release)
    SDK_BIN="$(resolve_sdk_bin)"
    echo "=== Building Release .prg for $DEVICE ==="
    "$SDK_BIN/monkeyc" -d "$DEVICE" -f monkey.jungle -o "bin/StrengthHUD-${DEVICE}-release.prg" -y developer_key.der -l 3 -r -w
    ls -lh "bin/StrengthHUD-${DEVICE}-release.prg"
    ;;
  package)
    SDK_BIN="$(resolve_sdk_bin)"
    echo "=== Packaging Multi-Device Store .iq (All Devices) ==="
    "$SDK_BIN/monkeyc" -e -f monkey.jungle -o bin/StrengthHUD.iq -y developer_key.der -l 3 -r -w
    ls -lh bin/StrengthHUD.iq
    ;;
  run)
    SDK_BIN="$(resolve_sdk_bin)"
    echo "=== Building & Running on Simulator ($DEVICE) ==="
    "$SDK_BIN/monkeyc" -d "$DEVICE" -f monkey.jungle -o "bin/StrengthHUD-${DEVICE}.prg" -y developer_key.der -l 3 -w
    ensure_simulator "$SDK_BIN"
    "$SDK_BIN/monkeydo" "bin/StrengthHUD-${DEVICE}.prg" "$DEVICE"
    ;;
  test)
    SDK_BIN="$(resolve_sdk_bin)"
    echo "=== Building & Running Unit Tests ($DEVICE) ==="
    "$SDK_BIN/monkeyc" -d "$DEVICE" -f monkey.jungle -o "bin/StrengthHUD-tests-${DEVICE}.prg" -y developer_key.der -l 3 -t -w
    ensure_simulator "$SDK_BIN"
    "$SDK_BIN/monkeydo" "bin/StrengthHUD-tests-${DEVICE}.prg" "$DEVICE" -t
    ;;
  *)
    echo "Usage: $0 {run|build|release|package|test|verify} [device]" >&2
    exit 1
    ;;
esac
