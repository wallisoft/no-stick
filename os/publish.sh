#!/bin/bash
# Add the built No-Stick OS image to the latest GitHub release, as nostick-os.iso (with its checksum).
# It never replaces a file that is already there: make a new release, or a new name, for a new image.
set -e
cd "$(dirname "$0")/.."
[ -f dist/nostick-os.iso ] || { echo "Build the image first (os/build.sh): dist/nostick-os.iso is not there."; exit 1; }
TAG=$(gh release view -R wallisoft/no-stick --json tagName -q .tagName)
if gh release view "$TAG" -R wallisoft/no-stick --json assets -q '.assets[].name' | grep -qx nostick-os.iso; then
    echo "Release $TAG already has nostick-os.iso. Nothing was uploaded."; exit 1
fi
gh release upload "$TAG" dist/nostick-os.iso dist/nostick-os.iso.sha256 -R wallisoft/no-stick
echo "Added to release $TAG: nostick-os.iso (No-Stick OS $(cat os/VERSION))"
