#!/bin/bash
# Build the Windows download: no-stick-windows.zip (the installer, No-Stick's loader and its theme).
# Needs grub-mkstandalone with the x86_64-efi modules (Debian/Ubuntu: grub-efi-amd64-bin grub-common) and zip.
set -e
HERE=$(cd "$(dirname "$0")" && pwd); OUT=${1:-$HERE/../dist}; W=$(mktemp -d)
mkdir -p "$OUT" "$W/no-stick-windows/theme"
OUT=$(cd "$OUT" && pwd)      # a folder given as "dist" means dist in the folder this was started from
( cd "$HERE/grub" && grub-mkstandalone -O x86_64-efi -o "$W/no-stick-windows/grubx64.efi" \
    --modules="part_gpt part_msdos fat ntfs search chain configfile loopback iso9660 linux normal echo reboot halt all_video gfxterm" \
    "boot/grub/grub.cfg=embed.cfg" )
cp "$HERE"/grub/theme/* "$W/no-stick-windows/theme/"
cp "$HERE/install-nostick.ps1" "$W/no-stick-windows/"
printf 'No-Stick for Windows 11 (preview)\r\n\r\nOpen PowerShell as administrator in this folder, then:\r\n\r\n    powershell -ExecutionPolicy Bypass -File .\\install-nostick.ps1 check\r\n    powershell -ExecutionPolicy Bypass -File .\\install-nostick.ps1 install\r\n\r\nHelp: https://no-stick.uk/help/windows.html\r\nThe loader is GNU GRUB (GPL v3). Its source: https://www.gnu.org/software/grub/\r\n' > "$W/no-stick-windows/README.txt"
rm -f "$OUT/no-stick-windows.zip"; ( cd "$W" && zip -q -r "$OUT/no-stick-windows.zip" no-stick-windows )
rm -rf "$W"; ls -la --block-size=K "$OUT/no-stick-windows.zip" | awk '{print $5,$9}'
