#!/bin/bash
# Build the Windows setup program, dist/No-Stick-Setup.exe:   windows/build-setup.sh HOST
# HOST is a Windows PC reached by ssh that has Inno Setup 6 (winget install JRSoftware.InnoSetup); Bob passes it.
# Here (Linux): No-Stick's loader and theme are built, the app's files and the Visualised runtime for Windows are
# gathered. There: Inno Setup packs them. The result is brought back. Nothing is installed on HOST.
set -e
HOST=${1:?usage: windows/build-setup.sh HOST   (a Windows PC with Inno Setup, reached by ssh)}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
V=$(sed -n 's/^Version=//p' "$REPO/no-stick.vml" | head -1)
W=$(mktemp -d); S=$W/stage; mkdir -p "$S" "$REPO/dist"
echo "==> No-Stick $V: the loader and theme"
"$HERE/build-payload.sh" "$W" >/dev/null
( cd "$W" && unzip -q no-stick-windows.zip && mv no-stick-windows "$S/payload" && rm -f "$S/payload/README.txt" )
echo "==> The app"
mkdir -p "$S/payload/app/recipes"
cp "$REPO"/no-stick.vml "$REPO"/download.vml "$REPO"/settings.vml "$REPO"/no-stick.png "$S/payload/app/"
cp "$REPO"/recipes/*.recipe "$S/payload/app/recipes/"
cp "$HERE"/nostick-lib.ps1 "$HERE"/setup-step.ps1 "$HERE"/no-stick.ico "$HERE"/No-Stick.cmd "$S/payload/"
echo "==> The Visualised runtime for Windows"
C=${XDG_CACHE_HOME:-$HOME/.cache}/no-stick; mkdir -p "$C"
TAG=$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/wallisoft/vml-releases/releases/latest | sed 's#.*/##')
[ -f "$C/vml-windows-x64-$TAG.zip" ] || curl -fsSL -o "$C/vml-windows-x64-$TAG.zip" https://github.com/wallisoft/vml-releases/releases/download/$TAG/vml-windows-x64.zip
( cd "$S/payload" && unzip -q "$C/vml-windows-x64-$TAG.zip" && [ -f vml/vml.exe ] ) || { echo "The runtime did not unpack as vml/vml.exe"; exit 1; }
echo "    runtime $TAG"
cp "$HERE"/no-stick.iss "$HERE"/setup-before.txt "$HERE"/no-stick.ico "$S/"
( cd "$S" && zip -q -r "$W/stage.zip" . )
echo "==> Packing on $HOST with Inno Setup"
cat > "$W/pack.ps1" <<PS
\$ErrorActionPreference = 'Stop'
\$w = "\$env:USERPROFILE\\nostick-setup-build"
if (Test-Path \$w) { Remove-Item \$w -Recurse -Force }
Expand-Archive "\$env:USERPROFILE\\nostick-setup-stage.zip" \$w -Force
\$iscc = @("\${env:ProgramFiles(x86)}\\Inno Setup 6\\ISCC.exe", "\$env:ProgramFiles\\Inno Setup 6\\ISCC.exe", "\$env:LOCALAPPDATA\\Programs\\Inno Setup 6\\ISCC.exe") | Where-Object { Test-Path \$_ } | Select-Object -First 1
if (-not \$iscc) { Write-Output 'NO-ISCC'; exit 3 }
& \$iscc /Q "/DAppVersion=$V" "/DPayload=\$w\\payload" "\$w\\no-stick.iss"
if (\$LASTEXITCODE -ne 0) { exit \$LASTEXITCODE }
Write-Output ("made " + (Get-Item "\$w\\Output\\No-Stick-Setup.exe").Length)
PS
scp -q "$W/stage.zip" "$HOST:nostick-setup-stage.zip"
scp -q "$W/pack.ps1" "$HOST:nostick-setup-pack.ps1"
OUT=$(ssh "$HOST" "powershell -NoProfile -ExecutionPolicy Bypass -File nostick-setup-pack.ps1" 2>&1 | tr -d '\r') || { echo "$OUT" | tail -8; echo "FAILED on $HOST"; case "$OUT" in *NO-ISCC*) echo "Inno Setup 6 is not on $HOST:  winget install JRSoftware.InnoSetup";; esac; exit 1; }
echo "    $OUT" | tail -1
scp -q "$HOST:nostick-setup-build/Output/No-Stick-Setup.exe" "$REPO/dist/No-Stick-Setup.exe"
ssh "$HOST" "powershell -NoProfile -Command \"Remove-Item \$env:USERPROFILE\\nostick-setup-build, \$env:USERPROFILE\\nostick-setup-stage.zip, \$env:USERPROFILE\\nostick-setup-pack.ps1 -Recurse -Force\"" >/dev/null 2>&1 || true
rm -rf "$W"
ls -la --block-size=M "$REPO/dist/No-Stick-Setup.exe" | awk '{print "==> done: dist/No-Stick-Setup.exe", $5}'
