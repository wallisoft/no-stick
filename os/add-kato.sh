#!/bin/bash
# No-Stick OS: Kato running with no desktop (its input service), and the small window manager.
# Kato is off until the user gives it a name and passphrase from the gear; it starts by itself only if they
# asked for the settings to be remembered on the PC's boot partition.
set -e
N=${NSOS_DIR:-$HOME/tmp/nsos}; R=$N/root; REPO=$HOME/projects/no-stick/os
KATO=${KATO_TGZ:-$HOME/projects/kato/dist/kato-linux-x86_64.tar.gz}
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
sudo mount -t devpts devpts $R/dev/pts 2>/dev/null || true
trap 'sudo umount $R/dev/pts 2>/dev/null; for d in sys proc dev; do sudo umount $R/$d 2>/dev/null; done' EXIT
sudo cp /etc/resolv.conf $R/etc/resolv.conf
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends openbox 2>&1 | grep -E '^E:|newly installed' | tail -1
sudo mkdir -p $R/opt/nostick-admin
sudo install -m 644 $HOME/projects/no-stick/os/openbox.xml $R/opt/nostick-admin/openbox.xml
sudo rm -rf $R/opt/kato && sudo tar xzf "$KATO" -C $R/opt
sed "s|__KATO__|/opt/kato/kato.bin|" $R/opt/kato/kato-input.service | sudo tee $R/etc/systemd/system/kato-input.service >/dev/null
sudo mkdir -p $R/etc/kato
echo ADD-KATO-DONE
