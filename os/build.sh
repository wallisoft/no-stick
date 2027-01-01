#!/bin/bash
# Build the No-Stick OS image from nothing.   build.sh            a release image (no way in, no test tools)
#                                             build.sh --test     a test image (SSH for this machine's key, test tools)
# Work goes in $NSOS_DIR (default ~/tmp/nsos-release, or ~/tmp/nsos-test with --test). Takes about ten minutes.
set -e
REPO=$(cd "$(dirname "$0")" && pwd)
V=$(cat $REPO/VERSION)
if [ "$1" = "--test" ]; then export NSOS_DIR=${NSOS_DIR:-$HOME/tmp/nsos-test} NSOS_ISO=nostick-os-$V-test.iso; else export NSOS_DIR=${NSOS_DIR:-$HOME/tmp/nsos-release} NSOS_ISO=nostick-os-$V.iso; fi
mkdir -p $NSOS_DIR
$REPO/build-root.sh
$REPO/add-screen-and-splash.sh
$REPO/add-hardware.sh
$REPO/add-builder.sh
$REPO/add-wifi.sh
$REPO/add-repair.sh
$REPO/add-kato.sh
if [ "$1" = "--test" ]; then $REPO/add-test-access.sh; $REPO/add-test-tools.sh; fi
$REPO/build-image.sh
if [ "$1" != "--test" ]; then
    R=$NSOS_DIR/root
    for bad in root/.ssh/authorized_keys etc/nostick-test-build usr/bin/xdotool; do sudo test -e $R/$bad && { echo "RELEASE CHECK FAILED: $bad is in the image"; exit 1; }; done
    sudo chroot $R systemctl is-enabled ssh 2>/dev/null | grep -qx enabled && { echo "RELEASE CHECK FAILED: SSH starts by itself"; exit 1; }
    echo "release checks passed: no way in, no test tools, SSH off"
fi
sha256sum $NSOS_DIR/$NSOS_ISO | tee $NSOS_DIR/$NSOS_ISO.sha256
if [ "$1" != "--test" ]; then mkdir -p $REPO/../dist && cp $NSOS_DIR/$NSOS_ISO $REPO/../dist/nostick-os.iso && ( cd $REPO/../dist && sha256sum nostick-os.iso > nostick-os.iso.sha256 ); fi
echo BUILD-DONE
