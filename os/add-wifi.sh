#!/bin/bash
# No-Stick OS: Wi-Fi. iwd joins networks and sets the address up itself; firmware for the common laptop adapters.
# (Wired networking is already there: add-hardware.sh.) The gear window has "Join a network...".
set -e
N=${NSOS_DIR:-$HOME/tmp/nsos}; R=$N/root
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
sudo mount -t devpts devpts $R/dev/pts 2>/dev/null || true
trap 'sudo umount $R/dev/pts 2>/dev/null; for d in sys proc dev; do sudo umount $R/$d 2>/dev/null; done' EXIT
sudo cp /etc/resolv.conf $R/etc/resolv.conf
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
  curl ca-certificates iwd iw wireless-regdb firmware-iwlwifi firmware-mediatek firmware-atheros firmware-brcm80211 2>&1 | grep -E '^E:|upgraded,' | tail -3
sudo chroot $R apt-get clean
sudo mkdir -p $R/etc/iwd
sudo tee $R/etc/iwd/main.conf >/dev/null <<'S'
[General]
EnableNetworkConfiguration=true

[Network]
NameResolvingService=systemd
S
sudo chroot $R systemctl enable iwd systemd-resolved >/dev/null 2>&1
sudo chroot $R sh -c 'command -v iwctl >/dev/null && command -v iw >/dev/null' || { echo "Wi-Fi tools did not install"; exit 1; }
echo STAGE-WIFI-DONE
