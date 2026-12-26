#!/usr/bin/env bash
# Fails when an APK can reach the network. Kan promises it cannot send anything anywhere.
# Usage: scripts/check-permissions.sh path/to/app.apk
set -euo pipefail
AAPT=$(ls "$ANDROID_HOME"/build-tools/*/aapt2 | sort -V | tail -1)
PERMS=$("$AAPT" dump permissions "$1")
echo "$PERMS"
grep -q "android.permission.CAMERA" <<< "$PERMS" || { echo "::error::Could not read the permissions"; exit 1; }
if grep -E "android.permission.(INTERNET|ACCESS_NETWORK_STATE|ACCESS_WIFI_STATE)" <<< "$PERMS"; then
  echo "::error::This build asks for network access. Remove it in AndroidManifest.xml."
  exit 1
fi
