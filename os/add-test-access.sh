#!/bin/bash
# No-Stick OS TEST builds only: graphics firmware + a fallback screen driver, wired network, and an SSH way in for a9's key.
set -e
N=$HOME/tmp/nsos; R=$N/root
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
sudo mount -t devpts devpts $R/dev/pts 2>/dev/null || true
trap 'sudo umount $R/dev/pts 2>/dev/null; for d in sys proc dev; do sudo umount $R/$d 2>/dev/null; done' EXIT
sudo cp /etc/resolv.conf $R/etc/resolv.conf
echo "deb http://deb.debian.org/debian trixie main non-free-firmware" | sudo tee $R/etc/apt/sources.list >/dev/null
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get update -q 2>&1 | tail -1
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
  firmware-amd-graphics firmware-intel-graphics firmware-realtek xserver-xorg-video-fbdev \
  openssh-server systemd-resolved 2>&1 | grep -E '^E:|upgraded,' | tail -3
sudo mkdir -p $R/root/.ssh && sudo chmod 700 $R/root/.ssh
cat $HOME/.ssh/id_ed25519.pub 2>/dev/null || cat $HOME/.ssh/id_rsa.pub
( cat $HOME/.ssh/id_ed25519.pub 2>/dev/null || cat $HOME/.ssh/id_rsa.pub ) | sudo tee $R/root/.ssh/authorized_keys >/dev/null
sudo chmod 600 $R/root/.ssh/authorized_keys
sudo tee $R/etc/ssh/sshd_config.d/nostick-test.conf >/dev/null <<'S'
# TEST BUILD ONLY: key login for the build machine, nothing else
PermitRootLogin prohibit-password
PasswordAuthentication no
KbdInteractiveAuthentication no
S
sudo tee $R/etc/systemd/network/20-wired.network >/dev/null <<'S'
[Match]
Type=ether

[Network]
DHCP=yes
S
sudo chroot $R systemctl enable systemd-networkd ssh >/dev/null 2>&1
sudo rm -f $R/etc/X11/xorg.conf.d/10-nostick.conf
sudo tee $R/etc/X11/xorg.conf.d/10-nostick.conf >/dev/null <<'X'
Section "ServerFlags"
    Option "BlankTime" "0"
    Option "StandbyTime" "0"
    Option "SuspendTime" "0"
    Option "OffTime" "0"
EndSection
X
echo "TEST BUILD $(date -u +%FT%TZ) with an SSH way in for the build machine" | sudo tee $R/etc/nostick-test-build >/dev/null
echo STAGE4-DONE
