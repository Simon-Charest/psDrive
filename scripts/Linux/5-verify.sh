#!/bin/bash
# Step 5: check the image against its stored hashes, and the source against the SHA-256 in the log.
# Reads the whole source drive again: takes about as long as the acquisition.
# Usage: sudo ./5-verify.sh [options] DRIVE
#   DRIVE        source drive, such as sda (see ./1-list-drives.sh)
#   -C CASE      case number (default: case01)
#   -E EVIDENCE  evidence number (default: EV01)
#   -t TARGET    image path, no extension (default: /mnt/dest/CASE/evidence, such as /mnt/dest/case01/ev01)
# Must be run (./script.sh), not sourced (. script.sh): sourcing would close your shell on the first error
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    echo "[FAILED] Run it as ./${BASH_SOURCE[0]##*/}, not with \". \"." >&2
    return 1
fi
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_root "$@"

case_number=case01
evidence=EV01
target=

while getopts "C:E:t:" opt; do
    case $opt in
        C) case_number=$OPTARG ;;
        E) evidence=$OPTARG ;;
        t) target=$OPTARG ;;
        *) die "Usage: sudo $0 [-C CASE] [-E EVIDENCE] [-t TARGET] DRIVE" ;;
    esac
done
shift $((OPTIND - 1))
[ $# -eq 1 ] || die "Usage: sudo $0 [options] DRIVE (such as sda)"

dev=$(resolve_disk "$1")
[ -n "$target" ] || target=$(default_target "$case_number" "$evidence")
[ -f "$target.E01" ] || die "$target.E01 not found: give the image path with -t."
bad=0

# The image matches the hashes stored inside it
if ewfverify -d sha256 "$target.E01"; then
    ok "The image matches its stored hashes."
else
    fail "The image does NOT match its stored hashes."
    bad=1
fi

# The source did not change: its SHA-256 must match the one in the log
logged=$(grep -i sha256 "$target.log" 2> /dev/null | grep -oiE '[0-9a-f]{64}' | head -n 1 || true)
echo "Hashing $dev ..."
actual=$(sha256sum "$dev" | awk '{ print $1 }')
echo "Source SHA-256: $actual"
if [ -z "$logged" ]; then
    warn "No SHA-256 found in $target.log: compare it by hand with the hash above."
elif [ "${logged,,}" = "$actual" ]; then
    ok "The source matches the SHA-256 in $target.log: it did not change."
else
    fail "The source does NOT match the SHA-256 in $target.log ($logged)."
    bad=1
fi

# Show the case details and hashes stored in the image
echo
ewfinfo "$target.E01"

[ "$bad" -eq 0 ] || die "Verification failed."
ok "Verification passed."
