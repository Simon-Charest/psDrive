#!/bin/bash
# Step 5: check the image against its stored hashes, and the source against the SHA-256 in the log.
# Reads the whole source drive again: takes about as long as the acquisition.
# Usage: sudo ./5-verify.sh [options] SOURCE DESTINATION
#   SOURCE       source drive, such as sda (see ./1-list-drives.sh)
#   DESTINATION  folder given to 4-acquire.sh, such as /mnt/dest or /mnt/storage
#   -C CASE      case number (default: case01), same as step 4
#   -E EVIDENCE  evidence number (default: EV01), same as step 4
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

while getopts "C:E:" opt; do
    case $opt in
        C) case_number=$OPTARG ;;
        E) evidence=$OPTARG ;;
        *) die "Usage: sudo $0 [-C CASE] [-E EVIDENCE] SOURCE DESTINATION" ;;
    esac
done
shift $((OPTIND - 1))
[ $# -eq 2 ] || die "Usage: sudo $0 [options] SOURCE DESTINATION (such as sda /mnt/dest)"

dev=$(resolve_disk "$1")
target=$(image_path "$2" "$case_number" "$evidence")
if [ ! -f "$target.E01" ]; then
    fail "$target.E01 not found: give the same -C, -E and destination as step 4."
    found=$(find "$2" -maxdepth 3 -name '*.E01' 2> /dev/null | sort || true)
    if [ -n "$found" ]; then
        echo "Images found under $2 (DESTINATION/CASE/evidence.E01 = -C CASE -E EVIDENCE ... DESTINATION):"
        echo "$found" | sed 's/^/  /'
    fi
    exit 1
fi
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
