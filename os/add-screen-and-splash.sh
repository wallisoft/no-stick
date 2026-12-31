#!/bin/bash
# No-Stick OS: a real pointer (small X server + kiosk window manager) and a quiet start-up screen with a progress bar
set -e
N=$HOME/tmp/nsos; R=$N/root
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
trap 'for d in sys proc dev; do sudo umount $R/$d 2>/dev/null; done' EXIT
sudo cp /etc/resolv.conf $R/etc/resolv.conf
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get update -q 2>&1 | tail -1
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
  xserver-xorg-core xserver-xorg-input-libinput xinit matchbox-window-manager \
  libxcb-cursor0 libxcb-icccm4 libxcb-image0 libxcb-keysyms1 libxcb-randr0 libxcb-render-util0 libxcb-shape0 libxcb-xkb1 \
  libxcb-xinerama0 libxcb-sync1 libxcb-xfixes0 libxcb-shm0 libxcb-render0 libxkbcommon-x11-0 libx11-xcb1 \
  plymouth plymouth-label 2>&1 | grep -E '^E:|upgraded,|Setting up plymouth ' | tail -3
sudo mkdir -p $R/usr/share/plymouth/themes/nostick $R/etc/X11/xorg.conf.d
sudo cp $N/ply/* $R/usr/share/plymouth/themes/nostick/
sudo chroot $R plymouth-set-default-theme nostick
sudo tee $R/etc/X11/xorg.conf.d/10-nostick.conf >/dev/null <<'X'
Section "Device"
    Identifier "screen"
    Driver "modesetting"
    Option "AccelMethod" "none"
EndSection
Section "ServerFlags"
    Option "BlankTime" "0"
    Option "StandbyTime" "0"
    Option "SuspendTime" "0"
    Option "OffTime" "0"
EndSection
X
sudo tee $R/opt/nostick-admin/session >/dev/null <<'S'
#!/bin/sh
matchbox-window-manager -use_titlebar no &
exec /opt/vml/vml /opt/nostick-admin/nostick-admin.vml
S
sudo chmod 755 $R/opt/nostick-admin/session
sudo sed -i 's|^Environment=QT_QPA_PLATFORM=linuxfb|Environment=QT_QPA_PLATFORM=xcb|; s|^ExecStart=.*|ExecStartPre=-/usr/bin/plymouth quit\nExecStart=/usr/bin/xinit /opt/nostick-admin/session -- :0 vt1 -nolisten tcp|' $R/etc/systemd/system/nostick-ui.service
grep -E 'QPA_PLATFORM|Exec' $R/etc/systemd/system/nostick-ui.service
echo STAGE3-DONE
