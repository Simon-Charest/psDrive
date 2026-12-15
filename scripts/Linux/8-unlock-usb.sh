#!/bin/bash
# Step 8 (optional): USB drives plugged in from now on behave normally again (writable, mounted automatically).
# Drives still plugged in stay as they are until unplugged.
# Usage: sudo ./8-unlock-usb.sh
# Must be run (./script.sh), not sourced (. script.sh): sourcing would close your shell on the first error
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    echo "[FAILED] Run it as ./${BASH_SOURCE[0]##*/}, not with \". \"." >&2
    return 1
fi
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_root "$@"

rm -f "$RULE"
udevadm control --reload-rules
ok "USB drives plugged in from now on are writable and mounted automatically."
