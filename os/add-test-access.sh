#!/bin/bash
# No-Stick OS TEST BUILDS ONLY: an SSH way in for the build machine's key, switched on at start. Never in a release.
set -e
N=${NSOS_DIR:-$HOME/tmp/nsos}; R=$N/root; REPO=$(cd "$(dirname "$0")" && pwd)
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
sudo mount -t devpts devpts $R/dev/pts 2>/dev/null || true
trap 'sudo umount $R/dev/pts 2>/dev/null; for d in sys proc dev; do sudo umount $R/$d 2>/dev/null; done' EXIT
sudo cp /etc/resolv.conf $R/etc/resolv.conf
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
sudo chroot $R systemctl enable ssh >/dev/null 2>&1
echo "TEST BUILD $(date -u +%FT%TZ) with an SSH way in for the build machine" | sudo tee $R/etc/nostick-test-build >/dev/null
echo STAGE4-DONE
