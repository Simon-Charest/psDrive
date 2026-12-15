#!/bin/bash
# Step 8 (optional): USB drives plugged in from now on behave normally again (writable, mounted automatically).
# Drives still plugged in stay as they are until unplugged.
# Usage: sudo ./8-unlock-usb.sh
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_root "$@"

rm -f "$RULE"
udevadm control --reload-rules
ok "USB drives plugged in from now on are writable and mounted automatically."
