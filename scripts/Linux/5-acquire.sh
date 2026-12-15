#!/bin/bash
# Step 5: acquire the source drive into an E01 image (ewfacquire), after checking it is read-only.
# Takes hours: over SSH, run it inside tmux (tmux new -s acquire) so a dropped connection does not kill it.
# Usage: sudo ./5-acquire.sh [options] DRIVE
#   DRIVE           source drive, such as sda (see ./1-list-drives.sh)
#   -C CASE         case number (default: case01)
#   -E EVIDENCE     evidence number (default: EV01)
#   -e EXAMINER     examiner (default: your user name)
#   -D DESCRIPTION  description (default: model, size and serial of the drive)
#   -N NOTES        notes (default: "USB, udev read-only rule active")
#   -t TARGET       image path, no extension (default: /mnt/dest/CASE/evidence, such as /mnt/dest/case01/ev01)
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
examiner=${SUDO_USER:-$USER}
description=
notes="USB, udev read-only rule active"
target=

while getopts "C:E:e:D:N:t:" opt; do
    case $opt in
        C) case_number=$OPTARG ;;
        E) evidence=$OPTARG ;;
        e) examiner=$OPTARG ;;
        D) description=$OPTARG ;;
        N) notes=$OPTARG ;;
        t) target=$OPTARG ;;
        *) die "Usage: sudo $0 [-C CASE] [-E EVIDENCE] [-e EXAMINER] [-D DESCRIPTION] [-N NOTES] [-t TARGET] DRIVE" ;;
    esac
done
shift $((OPTIND - 1))
[ $# -eq 1 ] || die "Usage: sudo $0 [options] DRIVE (such as sda)"

command -v ewfacquire > /dev/null || die "ewfacquire not found: sudo apt install ewf-tools"
dev=$(resolve_disk "$1")
[ -n "$target" ] || target=$(default_target "$case_number" "$evidence")
[ -n "$description" ] || description="$(disk_field "$dev" MODEL) $(disk_field "$dev" SIZE), serial $(disk_field "$dev" SERIAL)"

check_source "$dev"
[ ! -e "$target.E01" ] || die "$target.E01 already exists: choose another -E or -t."
mkdir -p "$(dirname "$target")"

args=(
    -u                    # unattended: no prompts
    -t "$target"          # output path, no extension (.E01, .E02, ...)
    -C "$case_number"     # case number
    -E "$evidence"        # evidence number
    -e "$examiner"        # examiner
    -D "$description"     # description
    -N "$notes"           # notes
    -f encase6            # E01 version (FTK Imager reads it)
    -c deflate:fast       # compression: good speed/size balance
    -d sha256             # add SHA-256 (MD5 is always computed)
    -m fixed              # media type: fixed disk
    -M physical           # whole physical disk, not a partition
    -S 4GiB               # size of each .E0x segment
    -l "$target.log"      # log: hashes and read errors
    "$dev"                # source drive
)
ewfacquire "${args[@]}"

ok "Image: $target.E01, log: $target.log"
echo "Next: sudo $(dirname "$0")/6-verify.sh -t $target ${dev#/dev/}"
