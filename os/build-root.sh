#!/bin/bash
# No-Stick OS, first image: a minimal Debian root with a kernel, live-boot and what the Visualised (Qt) runtime needs.
set -e
N=${NSOS_DIR:-$HOME/tmp/nsos}; mkdir -p $N; R=$N/root
sudo rm -rf "$R"
sudo debootstrap --variant=minbase \
  --include=systemd-sysv,udev,dbus,linux-image-amd64,live-boot,kbd,kmod,procps,iproute2,util-linux,parted,e2fsprogs,dosfstools,fonts-dejavu-core,libgl1,libegl1,libgbm1,libdrm2,libfontconfig1,libfreetype6,libxkbcommon0,libglib2.0-0t64,libdbus-1-3,libinput10,libmtdev1t64,libevdev2,libpng16-16t64,qemu-system-x86,qemu-utils \
  trixie "$R" http://deb.debian.org/debian
echo BUILD-ROOT-DONE; sudo du -sh "$R" | cut -f1
