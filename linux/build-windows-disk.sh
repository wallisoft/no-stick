#!/bin/bash
# EXPERIMENT (not yet proven): build a Windows 11 disk file on Linux, with Linux tools only.
#     sudo build-windows-disk.sh WINDOWS.iso OUT.vhdx [SIZE_GB=64] [IMAGE_INDEX=1] [USER=]
# It reads the ISO you downloaded from Microsoft; nothing of Microsoft's is supplied by No-Stick.
#   1. a new disk image with one NTFS partition (the same layout No-Stick's Windows helper makes)
#   2. Windows copied onto it from the ISO's install image (wimlib, the Linux equivalent of DISM's apply)
#   3. optionally a first-run answer file, so setup needs nobody at the keyboard
#   4. converted to VHDX, the format Windows' own boot manager starts natively
#   5. Windows' boot manager copied out of the same install image, into OUT.boot/ beside the disk
# Needs: wimlib-imagex (wimtools), ntfs-3g, sgdisk (gdisk), qemu-img (qemu-utils), losetup.
set -euo pipefail
ISO=${1:?the Windows ISO}; OUT=${2:?where to write the .vhdx}; SIZE=${3:-64}; IDX=${4:-1}; USERNAME=${5:-}
[ "$(id -u)" = 0 ] || { echo "Run this with sudo."; exit 1; }
for t in wimlib-imagex mkfs.ntfs ntfs-3g sgdisk qemu-img losetup; do command -v $t >/dev/null || { echo "Missing: $t"; exit 1; }; done
[ -f "$ISO" ] || { echo "No such ISO: $ISO"; exit 1; }
[ ! -e "$OUT" ] || { echo "$OUT is already there."; exit 1; }
W=$(mktemp -d); RAW=$W/disk.raw; LOOP=""
cleanup() {
    mountpoint -q "$W/win" && umount "$W/win" || true
    [ -n "$LOOP" ] && losetup -d "$LOOP" 2>/dev/null || true
    mountpoint -q "$W/iso" && umount "$W/iso" || true
    rm -rf "$W"
}
trap cleanup EXIT
mkdir -p "$W/iso" "$W/win"
mount -o loop,ro "$ISO" "$W/iso"
WIM=""; for f in "$W/iso/sources/install.wim" "$W/iso/sources/install.esd"; do if [ -z "$WIM" ] && [ -f "$f" ]; then WIM=$f; fi; done
[ -n "$WIM" ] || { echo "This ISO has no sources/install.wim or install.esd: is it a Windows ISO?"; exit 1; }
echo "Editions in this ISO:"; wimlib-imagex info "$WIM" | awk -F': *' '/^Index/{i=$2} /^Name/{print "  " i ": " $2}' || true
echo "Using number $IDX. Making a ${SIZE} GB disk..."
truncate -s "${SIZE}G" "$RAW"
sgdisk -Z "$RAW" >/dev/null 2>&1 || true
sgdisk -n 1:1MiB:+16MiB -t 1:0C01 -c 1:"Microsoft reserved partition" -n 2:0:0 -t 2:0700 -c 2:"Basic data partition" "$RAW" >/dev/null
LOOP=$(losetup -fP --show "$RAW")
# tell NTFS where its partition starts (Windows reads this from the boot sector)
START=$(sgdisk -i 2 "$RAW" | awk '/First sector/{print $3}')
mkfs.ntfs -f -q -L NoStick -p "$START" -H 255 -S 63 "${LOOP}p2"
echo "Copying Windows onto it (several minutes)..."
wimlib-imagex apply "$WIM" "$IDX" "${LOOP}p2" 2>&1 | tail -2
echo "Taking Windows' boot manager out of the same image..."
mkdir -p "$OUT.boot"
wimlib-imagex extract "$WIM" "$IDX" /Windows/Boot/EFI/bootmgfw.efi --dest-dir="$OUT.boot" --no-acls >/dev/null
wimlib-imagex extract "$WIM" "$IDX" /Windows/Boot/EFI/en-US/bootmgfw.efi.mui --dest-dir="$OUT.boot/en-US" --no-acls >/dev/null 2>&1 || true
if [ -n "$USERNAME" ]; then
    ntfs-3g "${LOOP}p2" "$W/win"
    mkdir -p "$W/win/Windows/Panther"
    cat > "$W/win/Windows/Panther/unattend.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
 <settings pass="oobeSystem">
  <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
   <OOBE><HideEULAPage>true</HideEULAPage><HideOEMRegistrationScreen>true</HideOEMRegistrationScreen><HideOnlineAccountScreens>true</HideOnlineAccountScreens><HideWirelessSetupInOOBE>true</HideWirelessSetupInOOBE><ProtectYourPC>3</ProtectYourPC></OOBE>
   <UserAccounts><LocalAccounts><LocalAccount wcm:action="add"><Name>$USERNAME</Name><Group>Administrators</Group><Password><Value></Value><PlainText>true</PlainText></Password></LocalAccount></LocalAccounts></UserAccounts>
   <AutoLogon><Enabled>true</Enabled><LogonCount>1</LogonCount><Username>$USERNAME</Username><Password><Value></Value><PlainText>true</PlainText></Password></AutoLogon>
  </component>
 </settings>
</unattend>
XML
    umount "$W/win"
fi
losetup -d "$LOOP"; LOOP=""
echo "Writing the VHDX..."
qemu-img convert -f raw -O vhdx -o subformat=dynamic "$RAW" "$OUT"
[ -n "${SUDO_USER:-}" ] && chown -R "$SUDO_USER": "$OUT" "$OUT.boot"
ls -la --block-size=G "$OUT" | awk '{print $5, $9}'
echo "Done. The disk: $OUT   Its boot manager: $OUT.boot/"
