#!/bin/bash
# No-Stick OS: the tools that let it build a system into a file on the PC's own drive.
# QEMU runs a distro's own installer in a window (it only ever sees the new disk file); qemu-utils handles disk files.
set -e
N=${NSOS_DIR:-$HOME/tmp/nsos}; R=$N/root
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
trap 'for d in sys proc dev; do sudo umount $R/$d 2>/dev/null; done' EXIT
sudo cp /etc/resolv.conf $R/etc/resolv.conf
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
  qemu-system-x86 qemu-system-gui qemu-utils seabios 2>&1 | grep -E '^E:|upgraded,' | tail -3
sudo chroot $R apt-get clean
sudo chroot $R sh -c 'command -v qemu-system-x86_64 >/dev/null' || { echo "QEMU did not install"; exit 1; }
echo STAGE-BUILDER-DONE
