# Shared settings and helpers, sourced by the other scripts: do not run it directly.

RULE=/etc/udev/rules.d/99-usb-readonly.rules
MNT=/mnt/dest

ok()   { echo "[  OK  ] $*"; }
warn() { echo "[ WARN ] $*" >&2; }
fail() { echo "[FAILED] $*" >&2; }
die()  { fail "$*"; exit 1; }

require_root() {
    [ "$(id -u)" -eq 0 ] || die "Run it with sudo: sudo $0 $*"
}

# Turn sda or /dev/sda into /dev/sda, and make sure it is a whole drive, not a partition
resolve_disk() {
    local name=${1#/dev/}
    [ -n "$name" ] || die "Missing drive name, such as sda (see ./1-list-drives.sh)."
    case $name in *[!a-z0-9]*) die "Invalid drive name: $1 (give sda, not a path)." ;; esac
    [ -b "/dev/$name" ] || die "/dev/$name not found (see ./1-list-drives.sh)."
    [ "$(lsblk -dno TYPE "/dev/$name")" = disk ] || die "/dev/$name is not a whole drive: give sda, not sda1."
    echo "/dev/$name"
}

# One lsblk column of the drive itself, without padding
disk_field() {
    lsblk -dno "$2" "$1" | sed 's/^ *//; s/ *$//'
}

# The drive's partitions, such as /dev/sda1 /dev/sda2
partitions() {
    lsblk -lnpo NAME,TYPE "$1" | awk '$2 == "part" { print $1 }'
}

# True if the drive (or anything on it, such as LVM) holds the running Linux
is_system_disk() {
    local root
    root=$(findmnt -no SOURCE / | sed 's/\[.*//')
    lsblk -lnpo NAME "$1" | grep -qxF "$root"
}

# True if anything on the drive is mounted
is_mounted() {
    lsblk -lno MOUNTPOINT "$1" | grep -q .
}

# Image path, without extension, from DESTINATION CASE EVIDENCE: /mnt/dest case01 EV01 -> /mnt/dest/case01/ev01
image_path() {
    echo "${1%/}/$2/$(echo "$3" | tr '[:upper:]' '[:lower:]')"
}

# Drives that are not empty (0 bytes, such as unused nbd devices or empty card readers), without RAM disks and loop devices
nonempty_disks() {
    lsblk -e 1,7 -dbnpo NAME,SIZE | awk '$2 > 0 { print $1 }'
}

# True if the drive or partition is read-only (works without sudo)
is_readonly() {
    [ "$(lsblk -dno RO "$1" | tr -d ' ')" = 1 ]
}

# Table of the given drives and their partitions, with a STATUS column: read-only or writable
drive_table() {
    local -a name=(NAME) tran=(TRAN) size=(SIZE) model=(MODEL) serial=(SERIAL) status=(STATUS) mount=(MOUNTPOINT)
    local line NAME TYPE TRAN RO SIZE MODEL SERIAL MOUNTPOINT i
    local wn=0 wt=0 ws=0 wm=0 wr=0 wu=0

    # -P prints KEY="value" pairs, with unsafe characters escaped, so eval only sets these variables
    while IFS= read -r line; do
        eval "$line"
        if [ "$TYPE" = disk ]; then name+=("$NAME"); else name+=("  $NAME"); fi
        tran+=("$TRAN") size+=("$SIZE") model+=("$MODEL") serial+=("$SERIAL") mount+=("$MOUNTPOINT")
        if [ "$RO" = 1 ]; then status+=(read-only); else status+=(writable); fi
    done < <(lsblk -e 1,7 -Po NAME,TYPE,TRAN,RO,SIZE,MODEL,SERIAL,MOUNTPOINT "$@")

    for i in "${!name[@]}"; do
        [ ${#name[i]}   -le $wn ] || wn=${#name[i]}
        [ ${#tran[i]}   -le $wt ] || wt=${#tran[i]}
        [ ${#size[i]}   -le $ws ] || ws=${#size[i]}
        [ ${#model[i]}  -le $wm ] || wm=${#model[i]}
        [ ${#serial[i]} -le $wr ] || wr=${#serial[i]}
        [ ${#status[i]} -le $wu ] || wu=${#status[i]}
    done
    for i in "${!name[@]}"; do
        printf "%-*s  %-*s  %*s  %-*s  %-*s  %-*s  %s\n" \
            $wn "${name[i]}" $wt "${tran[i]}" $ws "${size[i]}" $wm "${model[i]}" \
            $wr "${serial[i]}" $wu "${status[i]}" "${mount[i]}"
    done
}

# Check that the source drive and its partitions are read-only. Writes nothing. Exits if not safe.
check_source() {
    local dev=$1 bad=0 d

    drive_table "$dev"
    echo

    is_system_disk "$dev" && die "$dev holds the running Linux: it cannot be the source."
    [ -f "$RULE" ] || warn "The USB lock is not active (step 2: sudo ./2-lock-usb.sh)."
    [ "$(disk_field "$dev" TRAN)" = usb ] || warn "$dev is not a USB drive: the USB lock does not apply to it."

    for d in "$dev" $(partitions "$dev"); do
        if is_readonly "$d"; then
            ok "$d is read-only."
        else
            fail "$d is WRITABLE."
            bad=1
        fi
    done

    if is_mounted "$dev"; then
        warn "$dev is mounted: unmount it (sudo umount ...) before acquiring."
    fi

    [ "$bad" -eq 0 ] || die "$dev is NOT locked. Do not acquire it: unplug it, run step 2, and plug it back in."
    ok "$dev is locked: safe to acquire."
}
