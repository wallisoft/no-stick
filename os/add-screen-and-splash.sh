#!/bin/bash
# No-Stick OS: a real pointer (small X server + kiosk window manager) and a quiet start-up screen with a progress bar
set -e
N=${NSOS_DIR:-$HOME/tmp/nsos}; R=$N/root; REPO=$(cd "$(dirname "$0")" && pwd)
for d in dev proc sys; do sudo mount --bind /$d $R/$d; done
trap 'for d in sys proc dev; do sudo umount $R/$d 2>/dev/null; done' EXIT
sudo cp /etc/resolv.conf $R/etc/resolv.conf
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get update -q 2>&1 | tail -1
sudo chroot $R env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
  xserver-xorg-core xserver-xorg-input-libinput xinit x11-xserver-utils xterm grub-common \
  libxcb-cursor0 libxcb-icccm4 libxcb-image0 libxcb-keysyms1 libxcb-randr0 libxcb-render-util0 libxcb-shape0 libxcb-xkb1 \
  libxcb-xinerama0 libxcb-sync1 libxcb-xfixes0 libxcb-shm0 libxcb-render0 libxkbcommon-x11-0 libx11-xcb1 \
  plymouth plymouth-label 2>&1 | grep -E '^E:|upgraded,|Setting up plymouth ' | tail -3
sudo mkdir -p $R/usr/share/plymouth/themes/nostick $R/etc/X11/xorg.conf.d
sudo cp $REPO/plymouth/* $R/usr/share/plymouth/themes/nostick/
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
sudo mkdir -p $R/opt/nostick-admin
sudo install -m 755 $REPO/session $R/opt/nostick-admin/session
sudo chmod 755 $R/opt/nostick-admin/session
# Laptops: a tap on the touchpad is a click (off by default under X, which left a laptop with a pointer that moved and nothing else)
sudo mkdir -p $R/etc/X11/xorg.conf.d
sudo tee $R/etc/X11/xorg.conf.d/40-touchpad.conf >/dev/null <<'X'
Section "InputClass"
    Identifier "No-Stick touchpad"
    MatchIsTouchpad "on"
    Driver "libinput"
    Option "Tapping" "on"
    Option "TappingDrag" "on"
EndSection
X
echo STAGE3-DONE
