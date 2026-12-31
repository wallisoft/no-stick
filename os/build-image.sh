#!/bin/bash
# No-Stick OS: add the Visualised runtime and the No-Stick app, start it full-screen, pack a test ISO
set -e
N=${NSOS_DIR:-$HOME/tmp/nsos}; R=$N/root; REPO=$(cd "$(dirname "$0")" && pwd)
sudo mkdir -p $R/opt $R/root/.vml/apps/no-stick
sudo rsync -a --delete $HOME/.local/opt/vml/ $R/opt/vml/
sudo rsync -a --exclude .git --exclude site --exclude windows --exclude os --exclude docs --exclude dist --exclude .github $REPO/../ $R/root/.vml/apps/no-stick/
sudo mkdir -p $R/opt/nostick-admin && sudo cp $REPO/nostick-admin.vml $R/opt/nostick-admin/
sudo install -m 755 $REPO/nostick-lib $R/usr/local/bin/nostick-lib
sudo install -m 755 $REPO/session $R/opt/nostick-admin/session
sudo install -m 644 $REPO/openbox.xml $R/opt/nostick-admin/openbox.xml
echo nostick | sudo tee $R/etc/hostname >/dev/null
# what this image is: the OS has its own version, separate from the app's (which can update itself on top)
OSV=$(cat $REPO/VERSION)
APPV=$(sed -n 's/^Version=//p' $REPO/../no-stick.vml | head -1)
printf 'NOSTICK_OS_VERSION=%s\nNOSTICK_APP_VERSION=%s\nBUILT=%s\n' "$OSV" "$APPV" "$(date -u +%FT%TZ)" | sudo tee $R/etc/nostick-os-release >/dev/null
sudo tee $R/etc/systemd/system/nostick-ui.service >/dev/null <<'UNIT'
[Unit]
Description=No-Stick (full screen)
After=systemd-udev-settle.service local-fs.target
Conflicts=getty@tty1.service

[Service]
Environment=HOME=/root
Environment=XDG_RUNTIME_DIR=/run/nostick-ui
Environment=QT_QPA_PLATFORM=xcb
Environment=QT_QPA_FONTDIR=/usr/share/fonts/truetype/dejavu
RuntimeDirectory=nostick-ui
WorkingDirectory=/root
ExecStartPre=-/usr/bin/plymouth quit
ExecStart=/usr/bin/xinit /opt/nostick-admin/session -- :0 vt1 -nolisten tcp
Restart=on-failure
RestartSec=3
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
UNIT
sudo tee $R/etc/systemd/system/nostick-debug.service >/dev/null <<'UNIT'
[Unit]
Description=No-Stick test report to the serial port
ConditionKernelCommandLine=nsdebug
After=nostick-ui.service

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'sleep 20; { echo NSDEBUG-BEGIN; ls /dev/fb0 /dev/dri 2>&1; systemctl is-active nostick-ui; journalctl -u nostick-ui --no-pager -n 25 | grep -vE 'XKEYBOARD|xkbcomp|^$'; lsblk -rno NAME,TYPE,FSTYPE,SIZE; echo NSDEBUG-END; } > /dev/ttyS0 2>&1'

[Install]
WantedBy=multi-user.target
UNIT
sudo chroot $R systemctl enable nostick-ui.service nostick-debug.service >/dev/null 2>&1
sudo chroot $R systemctl mask getty@tty1.service >/dev/null 2>&1
sudo install -m 755 $REPO/nsiso-hook $R/etc/initramfs-tools/scripts/init-premount/nostick-iso
grep -q "^loop$" $R/etc/initramfs-tools/modules || echo loop | sudo tee -a $R/etc/initramfs-tools/modules >/dev/null
grep -q "^ntfs3$" $R/etc/initramfs-tools/modules || echo ntfs3 | sudo tee -a $R/etc/initramfs-tools/modules >/dev/null
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
sudo chroot $R update-initramfs -u 2>&1 | tail -1
for d in dev proc sys; do sudo umount $R/$d; done
sudo chroot $R apt-get clean
rm -rf $N/iso && mkdir -p $N/iso/live
sudo cp $R/boot/vmlinuz-* $N/vmlinuz; sudo cp $R/boot/initrd.img-* $N/initrd.img; sudo chown $USER $N/vmlinuz $N/initrd.img
cp $N/vmlinuz $N/iso/live/vmlinuz; cp $N/initrd.img $N/iso/live/initrd.img
echo "No-Stick OS $OSV" > $N/iso/nostick-os      # how the app's recipes know this ISO
sudo mksquashfs $R $N/iso/live/filesystem.squashfs -comp zstd -Xcompression-level 15 -noappend -e boot/initrd.img-* >/dev/null
xorriso -as mkisofs -quiet -V NOSTICKOS -o $N/${NSOS_ISO:-nostick-os-test.iso} $N/iso 2>&1 | tail -1
ls -la --block-size=M $N/${NSOS_ISO:-nostick-os-test.iso} $N/iso/live/filesystem.squashfs | awk '{print $5,$9}'
echo STAGE2-DONE
