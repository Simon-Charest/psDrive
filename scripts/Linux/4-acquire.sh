#!/bin/bash
# Step 4: acquire the source drive into an E01 image (ewfacquire), after checking it is read-only.
# Takes hours: over SSH, run it inside tmux (tmux new -s acquire) so a dropped connection does not kill it.
# Usage: sudo ./4-acquire.sh [options] SOURCE DESTINATION
#   SOURCE          source drive, such as sda (see ./1-list-drives.sh)
#   DESTINATION     folder that receives the image, such as /mnt/dest (step 3) or /mnt/storage:
#                   creates DESTINATION/CASE/evidence.E01 (.E02, ...) and .log, such as /mnt/dest/case01/ev01.E01
#   -C CASE         case number (default: case01)
#   -E EVIDENCE     evidence number (default: EV01)
#   -e EXAMINER     examiner (default: your user name)
#   -D DESCRIPTION  description (default: model, size and serial of the drive)
#   -N NOTES        notes (default: "USB, udev read-only rule active")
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

while getopts "C:E:e:D:N:" opt; do
    case $opt in
        C) case_number=$OPTARG ;;
        E) evidence=$OPTARG ;;
        e) examiner=$OPTARG ;;
        D) description=$OPTARG ;;
        N) notes=$OPTARG ;;
        *) die "Usage: sudo $0 [-C CASE] [-E EVIDENCE] [-e EXAMINER] [-D DESCRIPTION] [-N NOTES] SOURCE DESTINATION" ;;
    esac
done
shift $((OPTIND - 1))
[ $# -eq 2 ] || die "Usage: sudo $0 [options] SOURCE DESTINATION (such as sda /mnt/dest)"

command -v ewfacquire > /dev/null || die "ewfacquire not found: sudo apt install ewf-tools"
dev=$(resolve_disk "$1")
dest=$2
[ -d "$dest" ] || die "$dest is not a folder: give the destination folder, such as /mnt/dest (step 3) or /mnt/storage."
target=$(image_path "$dest" "$case_number" "$evidence")
[ -n "$description" ] || description="$(disk_field "$dev" MODEL) $(disk_field "$dev" SIZE), serial $(disk_field "$dev" SERIAL)"

check_source "$dev"
[ ! -e "$target.E01" ] || die "$target.E01 already exists: choose another -E or another destination."

# An unmounted destination (such as /mnt/dest before step 3) would silently fill the system disk
if [ "$(findmnt -no TARGET -T "$dest")" = / ]; then
    warn "$dest is on the system disk, not on a separate drive: is the destination mounted (step 3)?"
fi
needed=$(lsblk -bdno SIZE "$dev")
free=$(df --output=avail -B1 "$dest" | tail -n 1 | tr -d ' ')
if [ "$free" -lt "$needed" ]; then
    warn "$dest has $(numfmt --to=iec "$free") free for a $(numfmt --to=iec "$needed") drive: it may run out (compression helps only with empty or repetitive data)."
fi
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
echo "Next: sudo $(dirname "$0")/5-verify.sh -C $case_number -E $evidence ${dev#/dev/} $dest"
