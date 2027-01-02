#!/bin/bash
# Make the Linux download: dist/no-stick.tar.gz and dist/install.sh (what the release publishes).
set -e
cd "$(dirname "$0")"
V=$(sed -n 's/^Version=//p' no-stick.vml | head -1)
S=$(mktemp -d); mkdir -p "$S/no-stick/recipes" dist
cp no-stick.vml download.vml settings.vml no-stick.png LICENSE "$S/no-stick/"
cp recipes/*.recipe recipes/README.md "$S/no-stick/recipes/"
mkdir -p "$S/no-stick/theme" && cp windows/grub/theme/* "$S/no-stick/theme/"     # the boot menu's look
echo "$V" > "$S/no-stick/VERSION"
tar czf dist/no-stick.tar.gz -C "$S" no-stick
cp install.sh dist/install.sh
rm -rf "$S"
echo "No-Stick $V: $(tar tzf dist/no-stick.tar.gz | wc -l) files in dist/no-stick.tar.gz"
