# psDrive: PowerShell Drive solution

A small set of PowerShell scripts to list the drives on a Windows PC and make them read-only or writable. You can change a single drive, or all USB drives at once, to protect files from accidental changes or deletion. There is nothing to install.

For use with [Exterro FTK Imager](https://www.exterro.com/digital-forensics-software/ftk-imager).

## Setup

```powershell
mkdir C:\source
cd C:\source
git clone https://github.com/Simon-Charest/psDrive.git
cd C:\source\psDrive
```

## Upgrade PowerShell (optional)
```powershell
# Install
winget install --id Microsoft.PowerShell --source winget

# Upgrade
winget upgrade --id Microsoft.PowerShell

# Start
pwsh
```

## Run

```powershell
# Run this once, if Windows blocks any of the scripts
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned

# Requirement for Set-* and Restart-* scripts: PowerShell -> Run As Administrator (choose one)
Start-Process pwsh -Verb RunAs # PowerShell >= 6.0 (2018-01)
Start-Process powershell -Verb RunAs # Windows PowerShell [1.0 (2006) - 5.1 (2016)]

# In the new window
cd C:\source\psDrive\scripts

# List all drives, and whether they are read-only or writable (does not write to them)
.\Get-Drives.ps1

# For help on any script
Get-Help .\FOLDER\SCRIPT.ps1 -Full
```

### One drive at a time (`SingleDrive`)
Works on any drive, including internal ones.

```powershell
# Set a drive to read-only (except the Windows drive)
.\SingleDrive\Set-DriveReadOnly.ps1 DriveID

# Set a drive to writable
.\SingleDrive\Set-DriveWritable.ps1 DriveID

# Restart a drive remotely, similar to unplugging it and plugging it back in (except the Windows drive)
.\SingleDrive\Restart-Drive.ps1 DriveID
```

### All drives at once (`AllDrives`)
Applies to connected drives and future ones, except the Windows drive. Read-only drives are also taken offline, which FTK Imager can still read as a physical drive.

Future drives are covered when this PC has never seen them before. A drive seen before comes back as it was last time: check `Get-Drives.ps1` and run the script again if needed.

```powershell
# Set all drives to read-only
.\AllDrives\Set-AllDrivesReadOnly.ps1

# Set all drives to writable (also undoes Set-DriveReadOnly.ps1)
.\AllDrives\Set-AllDrivesWritable.ps1
```

### `SingleDrive` or `AllDrives`?
For drives connected now, `AllDrives` is mostly a loop: it runs the same Windows command as `SingleDrive` (`Set-Disk -IsReadOnly`) on every drive except the Windows drive. It also covers future drives, which `SingleDrive` does not.

| | `SingleDrive` | `AllDrives` |
|---|---|---|
| Lock or unlock connected drives (`Set-Disk -IsReadOnly`) | One drive | Every drive (the loop) |
| Take offline before locking | **No** | Yes |
| Bring back online when unlocking | **No** | Yes |
| Future USB sticks (registry: `StorageDevicePolicies`) | No | Yes |
| Future drives this PC has never seen (new disk policy) | No | Yes |
| Restart a drive | `Restart-Drive.ps1` | No |

**Warning:** `Set-DriveReadOnly.ps1` does not take the drive offline first, so Windows may still be writing to it when it gets locked, which can corrupt its file system. Close all files and programs using the drive before locking it.

---

## Linux (Ubuntu)

The scripts in `scripts/Linux` follow the 7 steps below. Give drives by name, such as `sda` (step 1 lists them), never a partition such as `sda1`. Run them with `sudo`, except step 1, which works either way. The first lines of each script explain its options.

Step 2 makes every USB drive read-only as soon as it is plugged in (enclosures, docks, sticks), and stops the desktop from mounting it. Run it once, before plugging in the drives: it survives restarts. The kernel then refuses every write to them (`blockdev --setro`), including mounting, which can replay a journal or clear a "dirty" flag.

This is a software write blocker. For evidence that may go to court, prefer a hardware write blocker on the source, and use this as a second layer.

### Setup (once)

```bash
cd ~/source/psDrive/scripts/Linux

# ewfacquire (E01 images) and tmux (keeps the acquisition running if SSH drops)
sudo apt install ewf-tools tmux
```

**First time only:** test the lock with a scratch drive you do not care about, never with evidence. After step 2, plug it in, then:

```bash
# Must FAIL with "Operation not permitted" or "read-only" (if it succeeds, it overwrites one sector)
sudo dd if=/dev/zero of=/dev/sdX bs=512 count=1 seek=2048 oflag=direct

# Must fail too (or fall back to read-only)
sudo mount /dev/sdX1 /mnt
```

### 1. List drives (and check the source)

Shows each drive (`sda`, `sdb`, ...) and its partitions with connection (`TRAN`: `usb`), size, model, serial, **STATUS** (`read-only` or `writable`) and mount point, and whether the USB lock is active. Changes nothing. Run it whenever you need a drive's name: before and after plugging in each drive, the new line is that drive.

```bash
# All drives
./1-list-drives.sh

# One drive, checked as the source: fails unless it and all its partitions are read-only
./1-list-drives.sh sda
```

### 2. Lock USB drives

```bash
# USB drives plugged in from now on are read-only and not mounted automatically.
# Drives already plugged in are not changed: unplug them and plug them back in (the script warns about them).
sudo ./2-lock-usb.sh
```

### 3. Plug in both drives, check the source and unlock the destination

Plug in the source first, find it with `./1-list-drives.sh` (sda below) and check it. Only checks: nothing here writes to the evidence.

```bash
./1-list-drives.sh sda
```

Then plug in the destination and find it the same way (sdb below). It arrives locked like any USB drive. The script shows it and asks you to type its name before unlocking it: check that it is NOT the source.

```bash
# Unlocks sdb, mounts its first partition on /mnt/dest, and creates /mnt/dest/case01
# (give sdb2 to mount another partition, and a second argument for another case folder)
sudo ./3-mount-destination.sh sdb case01
```

If the destination is an internal disk instead, skip `3-mount-destination.sh` and give `4-acquire.sh` and `5-verify.sh` a folder on it as the destination, such as `/mnt/storage`.

### 4. Acquire

Give the source drive, then the destination folder. Checks the source again (stops if it is not read-only), warns if the destination is not on a separate drive or may be too small, then creates `DESTINATION/case01/ev01.E01` (a single file, split into `.E02`, ... only on FAT32) and `ev01.log` (hashes and read errors). The description defaults to the drive's model, size and serial.

```bash
# Open and run the acquisition through a tmux session since it takes hours. A dropped SSH session would kill the process.
tmux new -s acquire

# List tmux sessions.
tmux ls

# Prints name of current tmux session.
tmux display-message -p '#S'

# Close a tmux session.
tmux kill-session -t acquire

# Source sda, destination /mnt/dest (step 3): creates /mnt/dest/case01/ev01.E01
sudo ./4-acquire.sh -C case01 -E EV01 -e "Your Name" sda /mnt/dest

# All options: -C case, -E evidence, -e examiner, -D description, -N notes

# To leave tmux with the acquisition still running: Ctrl+B, then D
# To come back: tmux attach -t acquire
```

### 5. Verify

Checks that the image matches the hashes stored inside it, and that the source did not change (its SHA-256 must match the one in `ev01.log`), then shows the case details stored in the image. Reads the whole source again: takes about as long as the acquisition.

```bash
# Same -C, -E, source and destination as step 4
sudo ./5-verify.sh -C case01 -E EV01 sda /mnt/dest
```

#### Example output

```text
Read: 931 GiB (1000204886016 bytes) in 24 minute(s) and 47 second(s) with 641 MiB/s (672632741 bytes/second).

MD5 hash stored in file:                0123456789abcdef0123456789abcdef
MD5 hash calculated over data:          0123456789abcdef0123456789abcdef
SHA256 hash stored in file:             N/A
SHA256 hash calculated over data:       0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef

ewfverify: SUCCESS
[  OK  ] The image matches its stored hashes.
Hashing /dev/sda ...
Source SHA-256: 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
[  OK  ] The source matches the SHA-256 in /mnt/dest/case01/ev01.log: it did not change.

ewfinfo 20140816

Acquiry information
        Case number:            case01
        Description:            KINGSTON SNV3S1000G 931.5G, serial 0123456789ABCDEF
        Examiner name:          Jane Doe
        Evidence number:        EV01
        Notes:                  USB, udev read-only rule active
        Acquisition date:       Tue Dec 15 13:59:50 2026
        System date:            Tue Dec 15 13:59:50 2026
        Operating system used:  Linux
        Software version used:  20140816
        Password:               N/A

EWF information
        File format:            EnCase 6
        Sectors per chunk:      64
        Error granularity:      64
        Compression method:     deflate
        Compression level:      good (fast) compression

Media information
        Media type:             fixed disk
        Is physical:            yes
        Bytes per sector:       512
        Number of sectors:      1953525168
        Media size:             931 GiB (1000204886016 bytes)

Digest hash information
        MD5:                    0123456789abcdef0123456789abcdef

[  OK  ] Verification passed.
```

### 6. Unmount the destination and unplug both drives

```bash
sudo ./6-unmount-destination.sh sdb
```

### 7. Unlock USB drives (optional)

Only if USB drives should behave normally again. Drives still plugged in stay as they are until unplugged.

```bash
sudo ./7-unlock-usb.sh
```

---

## Technologies
- [Windows PowerShell](https://learn.microsoft.com/powershell/)
- [Windows Storage module](https://learn.microsoft.com/powershell/module/storage/): `Get-Disk`, `Get-Partition`, `Get-Volume`, `Set-Disk`
- Windows Registry: `StorageDevicePolicies`
- Windows new disk policy (SAN policy): `Set-StorageSetting -NewDiskPolicy`

## Acknowledgements
- Simon Charest, Founder and CEO @ [SLCTI](https://www.slcti.ca/)
- [Microsoft](https://learn.microsoft.com/) for the PowerShell documentation
- [Claude Code](https://claude.com/claude-code) by Anthropic for help translating the project from Python to PowerShell
