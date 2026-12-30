#!/bin/bash
# a8: home -> test Windows -> home, with nobody at the keyboard. Stops at the first step that does not arrive.
L=./roundtrip.log; say(){ echo "$(date +%T) $*" | tee -a $L; }
S="ssh -o BatchMode=yes -o ConnectTimeout=4"
waitfor(){ local h=$1 t=0; sleep 20; while [ $t -lt 300 ]; do if o=$($S $h hostname 2>/dev/null); then say "$h answered after about $((t+20))s: $(echo $o | tr -d '\r')"; return 0; fi; sleep 5; t=$((t+9)); done; say "$h did NOT answer within 5 minutes. Stopping here."; return 1; }
say "=== round trip starts"
say "1. leaving the test Windows: $($S a8vhd 'powershell -NoProfile -ExecutionPolicy Bypass -File go-home.ps1' 2>&1 | tr -d '\r' | tr '\n' ' ')"
waitfor a8 || exit 1
say "   home check: $($S a8 "powershell -NoProfile -Command \"(Get-CimInstance Win32_OperatingSystem).Caption; 'bootsequence left: ' + [bool]((bcdedit /enum '{bootmgr}') -match 'bootsequence')\"" 2>&1 | tr -d '\r' | tr '\n' ' ')"
say "2. visiting: $($S a8 'powershell -NoProfile -ExecutionPolicy Bypass -File visit.ps1' 2>&1 | tr -d '\r' | tr '\n' ' ')"
waitfor a8vhd || exit 1
say "   in the test Windows: $($S a8vhd "(Get-CimInstance Win32_OperatingSystem).Caption; 'Gmen ' + (Get-Item \$env:LOCALAPPDATA\Programs\Gmen\Gmen.exe).VersionInfo.ProductVersion; 'boot disk: ' + (Get-Disk | Where-Object IsBoot).BusType" 2>&1 | tr -d '\r' | tr '\n' ' ')"
say "3. going home again: $($S a8vhd 'powershell -NoProfile -ExecutionPolicy Bypass -File go-home.ps1' 2>&1 | tr -d '\r' | tr '\n' ' ')"
waitfor a8 || exit 1
say "   home check: $($S a8 "powershell -NoProfile -Command \"(Get-CimInstance Win32_OperatingSystem).Caption; 'one-shots left: ' + [bool](((bcdedit /enum '{bootmgr}') + (bcdedit /enum '{fwbootmgr}')) -match 'bootsequence'); (Get-DiskImage C:\NoStick\win11-eval.vhdx).Attached\"" 2>&1 | tr -d '\r' | tr '\n' ' ')"
say "=== round trip done"
