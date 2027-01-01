#!/bin/bash
# No-Stick OS: the repair tools behind the Partitions tab's buttons (disk health, repair, rescue files, passwords).
set -e
N=${NSOS_DIR:-$HOME/tmp/nsos}; R=$N/root
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
sudo mount -t devpts devpts $R/dev/pts 2>/dev/null || true
trap 'sudo umount $R/dev/pts 2>/dev/null; for d in sys proc dev; do sudo umount $R/$d 2>/dev/null; done' EXIT
sudo cp /etc/resolv.conf $R/etc/resolv.conf
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
  smartmontools ntfs-3g chntpw rsync dosfstools exfatprogs 2>&1 | grep -E '^E:|upgraded,' | tail -3
sudo chroot $R apt-get clean
sudo chroot $R systemctl disable smartmontools smartd >/dev/null 2>&1 || true
sudo chroot $R sh -c 'command -v smartctl >/dev/null && command -v chntpw >/dev/null && command -v ntfsfix >/dev/null && command -v rsync >/dev/null' || { echo "Repair tools did not install"; exit 1; }
echo STAGE-REPAIR-DONE
