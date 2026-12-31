#!/bin/bash
# TEST BUILDS ONLY: tools for driving and reading the screen from the build machine.
set -e
N=${NSOS_DIR:-$HOME/tmp/nsos}; R=$N/root; REPO=$(cd "$(dirname "$0")" && pwd)
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
sudo mount -t devpts devpts $R/dev/pts 2>/dev/null || true
trap 'sudo umount $R/dev/pts 2>/dev/null; for d in sys proc dev; do sudo umount $R/$d 2>/dev/null; done' EXIT
sudo cp /etc/resolv.conf $R/etc/resolv.conf
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends xdotool x11-apps 2>&1 | grep -E '^E:|newly installed' | tail -1
echo STAGE7-DONE
