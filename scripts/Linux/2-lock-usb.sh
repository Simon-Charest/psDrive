#!/bin/bash
# Step 2: make USB drives read-only as soon as they are plugged in, and not mounted automatically.
# Survives restarts. Drives already plugged in are not changed: unplug them and plug them back in.
# Usage: sudo ./2-lock-usb.sh
# Must be run (./script.sh), not sourced (. script.sh): sourcing would close your shell on the first error
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    echo "[FAILED] Run it as ./${BASH_SOURCE[0]##*/}, not with \". \"." >&2
    return 1
fi
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_root "$@"

echo 'ACTION=="add", SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", SUBSYSTEMS=="usb", ENV{UDISKS_AUTO}="0", RUN+="/usr/sbin/blockdev --setro /dev/%k"' > "$RULE"
udevadm control --reload-rules
ok "USB drives plugged in from now on are read-only and not mounted automatically."

for d in $(lsblk -dnpo NAME,TRAN | awk '$2 == "usb" { print $1 }'); do
    [ "$(blockdev --getro "$d")" = 1 ] || warn "$d is already plugged in and still writable: unplug it and plug it back in."
done
