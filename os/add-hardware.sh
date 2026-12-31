#!/bin/bash
# No-Stick OS: graphics firmware and a fallback screen driver, wired network, and an SSH server that stays OFF
# until the user turns it on from Settings (random password, gone at restart).
set -e
N=${NSOS_DIR:-$HOME/tmp/nsos}; R=$N/root; REPO=$(cd "$(dirname "$0")" && pwd)
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
sudo mount -t devpts devpts $R/dev/pts 2>/dev/null || true
trap 'sudo umount $R/dev/pts 2>/dev/null; for d in sys proc dev; do sudo umount $R/$d 2>/dev/null; done' EXIT
sudo cp /etc/resolv.conf $R/etc/resolv.conf
echo "deb http://deb.debian.org/debian trixie main non-free-firmware" | sudo tee $R/etc/apt/sources.list >/dev/null
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get update -q 2>&1 | tail -1
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
  firmware-amd-graphics firmware-intel-graphics firmware-realtek xserver-xorg-video-fbdev \
  openssh-server systemd-resolved efibootmgr 2>&1 | grep -E '^E:|upgraded,' | tail -3
sudo tee $R/etc/systemd/network/20-wired.network >/dev/null <<'S'
[Match]
Type=ether

[Network]
DHCP=yes
S
sudo chroot $R systemctl enable systemd-networkd >/dev/null 2>&1
sudo chroot $R systemctl disable ssh ssh.socket >/dev/null 2>&1 || true
sudo rm -f $R/etc/X11/xorg.conf.d/10-nostick.conf
sudo tee $R/etc/X11/xorg.conf.d/10-nostick.conf >/dev/null <<'X'
Section "ServerFlags"
    Option "BlankTime" "0"
    Option "StandbyTime" "0"
    Option "SuspendTime" "0"
    Option "OffTime" "0"
EndSection
X
echo ADD-HARDWARE-DONE
