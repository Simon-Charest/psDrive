#!/bin/bash
# Step 2: check that the source drive and its partitions are read-only. Writes nothing.
# Usage: sudo ./2-check-source.sh DRIVE
#   DRIVE  source drive, such as sda (see lsblk)
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_root "$@"
[ $# -eq 1 ] || die "Usage: sudo $0 DRIVE (such as sda)"

dev=$(resolve_disk "$1")
check_source "$dev"
