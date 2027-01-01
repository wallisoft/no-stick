<#
No-Stick for Windows 11: puts No-Stick's own boot menu on this PC, safely.

    install-nostick.ps1 check       look only: says whether this PC is ready, changes nothing (the default)
    install-nostick.ps1 install     add the menu and try it ONCE at the next restart
    install-nostick.ps1 trial       try it once more at the next restart
    install-nostick.ps1 confirm     (runs by itself after the trial) make it first only if it really worked
    install-nostick.ps1 status      what is installed and what the PC starts first
    install-nostick.ps1 admin       restart this PC straight into No-Stick admin (the live CD), once
    install-nostick.ps1 os          download the No-Stick OS (the menu editor, about 870 MB) and add it to the menu
    install-nostick.ps1 uninstall   take the menu out again; your files in C:\NoStick are kept

How it stays safe:
  - Windows' own boot entry is never removed or edited.
  - The menu is tried once. The PC's normal start order is only changed after Windows has been
    started FROM the menu and come back up. If the menu never appears, the next restart is as before.
  - Every change is written to C:\NoStick\CHANGES.log before it is made, with how to undo it.
Only stock Windows commands are used (bcdedit, mountvol, Copy-Item, scheduled tasks).
#>
param(
    [Parameter(Position = 0)][ValidateSet('check', 'install', 'trial', 'confirm', 'status', 'admin', 'os', 'uninstall')][string]$Mode = 'check',
    [string]$From = ''      # os: where to fetch nostick-os.iso from (default: the latest release)
)
$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Dir  = Join-Path $env:SystemDrive 'NoStick'
$Log  = Join-Path $Dir 'CHANGES.log'
$IdFile = Join-Path $Dir 'nostick-menu-id.txt'
$Task = 'NoStick-Confirm'
$EspGuid = '{c12a7328-f81f-11d2-ba4b-00a0c93ec93b}'

function Say([string]$t) { Write-Output $t }
function Note([string]$t) {
    New-Item -ItemType Directory -Force $Dir | Out-Null
    Add-Content -LiteralPath $Log -Value ((Get-Date -Format s) + '  [installer] ' + $t) -Encoding UTF8
}
function Refuse([string]$t) { Say "REFUSED: $t"; Say 'Nothing has been changed.'; exit 1 }
function Test-Admin {
    $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Get-EspPartition {
    $boot = Get-Disk | Where-Object { $_.IsBoot } | Select-Object -First 1
    if (-not $boot) { return $null }
    Get-Partition -DiskNumber $boot.Number | Where-Object { $_.GptType -eq $EspGuid } | Select-Object -First 1
}
function Mount-Esp {
    foreach ($l in 'S', 'T', 'U', 'V', 'W', 'Y', 'Z') {
        if (-not (Test-Path "${l}:\")) { mountvol "${l}:" /s | Out-Null; if (Test-Path "${l}:\EFI") { return "${l}:" } }
    }
    throw 'Could not open the boot partition.'
}
function Dismount-Esp([string]$d) { if ($d) { mountvol $d /d | Out-Null } }
function Get-MenuId { if (Test-Path $IdFile) { (Get-Content $IdFile -TotalCount 1).Trim() } else { '' } }
function Get-FirstGuid([string[]]$lines) {
    foreach ($l in $lines) { if ($l -match '\{[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}\}') { return $Matches[0] } }
    ''
}
function Get-FwOrder {       # the firmware's start order, as a list of ids
    $out = bcdedit /enum '{fwbootmgr}'
    $ids = @(); $on = $false
    foreach ($l in $out) {
        if ($l -match '^displayorder') { $on = $true }
        elseif ($l -match '^\S') { $on = $false }
        if ($on -and $l -match '\{[^}]+\}') { $ids += $Matches[0] }
    }
    $ids
}

function Get-Readiness {     # what stops an install, and what the user should know
    $stop = @(); $warn = @()
    if (-not (Test-Admin)) { $stop += 'This needs an administrator PowerShell window (right-click, Run as administrator).' ; return @{ stop = $stop; warn = $warn } }
    if ($env:firmware_type -ne 'UEFI') { $stop += 'This PC starts in the old BIOS way, not UEFI. No-Stick needs UEFI.' }
    try { if (Confirm-SecureBootUEFI) { $stop += 'Secure Boot is on. No-Stick''s menu is not signed yet, so the PC would skip it. See https://no-stick.uk/help/secure-boot.html' } } catch { }
    try {
        $b = Get-BitLockerVolume -MountPoint $env:SystemDrive
        if ($b.ProtectionStatus -eq 'On') { $stop += "BitLocker is protecting $($env:SystemDrive). Starting Windows through another menu would make it ask for the recovery key every time. Not supported yet." }
    } catch { }
    $bootDisk = Get-Disk | Where-Object { $_.IsBoot } | Select-Object -First 1
    if ($bootDisk -and $bootDisk.BusType -match 'Virtual') { $stop += 'This Windows is itself running from a virtual disk file. Run the installer from the PC''s usual Windows.' }
    $esp = Get-EspPartition
    if (-not $esp) { $stop += 'No EFI boot partition was found on the startup disk.' }
    else {
        $free = [int](($esp | Get-Volume).SizeRemaining / 1MB)
        if ($free -lt 30) { $stop += "The boot partition has only $free MB free; No-Stick needs about 30 MB." }
    }
    foreach ($f in 'grubx64.efi', 'theme\theme.txt', 'theme\sans_24.pf2') {
        if (-not (Test-Path (Join-Path $Here $f))) { $stop += "The installer's own file '$f' is missing. Unzip the whole download and run it from there." }
    }
    try {
        $h = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ea Stop).HibernateEnabled
        if ($h -eq 1) { $warn += 'Hibernation or Fast Startup is on. That is fine for Windows and ISOs, but turn it off (powercfg /h off) before starting Linux from a disk file kept on the Windows drive.' }
    } catch { }
    @{ stop = $stop; warn = $warn }
}

function New-EnvBlock([string]$path) {   # an empty 1024-byte GRUB environment block
    $head = "# GRUB Environment Block`n"
    $bytes = [Text.Encoding]::ASCII.GetBytes($head + ('#' * (1024 - $head.Length)))
    [IO.File]::WriteAllBytes($path, $bytes)
}

function Get-StarterMenu([bool]$withOs) {
    $m = @'
# No-Stick menu (starter). The No-Stick app rewrites this from what is on the PC: Boot menu > Repair boot.
set timeout=8
set default="0"
set menu_color_normal=white/black
set menu_color_highlight=black/light-gray
insmod loadenv
if search --no-floppy --file --set=nsenv /EFI/NoStick/grubenv; then
  load_env -f ($nsenv)/EFI/NoStick/grubenv
  if [ -n "$next_entry" ]; then
    set default="$next_entry"
    set timeout=0
    set next_entry=
    save_env -f ($nsenv)/EFI/NoStick/grubenv next_entry
  fi
fi
if search --no-floppy --file --set=ns /EFI/NoStick/theme/theme.txt; then
  insmod efi_gop
  insmod gfxterm
  insmod gfxmenu
  insmod png
  if loadfont ($ns)/EFI/NoStick/theme/sans_24.pf2; then
    loadfont ($ns)/EFI/NoStick/theme/sans_16.pf2
    loadfont ($ns)/EFI/NoStick/theme/mono_16.pf2
    loadfont ($ns)/EFI/NoStick/theme/bold_44.pf2
    set gfxmode=auto
    set gfxterm_font="DejaVu Sans Mono Regular 16"
    if terminal_output gfxterm; then
      set theme=($ns)/EFI/NoStick/theme/theme.txt
      export theme
      export gfxmode
      export gfxterm_font
    fi
  fi
fi
insmod part_gpt
insmod part_msdos
insmod fat
insmod ntfs
insmod chain
insmod loopback
insmod iso9660

menuentry "Windows 11" --id "win:win-usual" {
  # proof for the installer's trial: this line was reached and chosen
  if [ -n "$nsenv" ]; then
    set reached=1
    save_env -f ($nsenv)/EFI/NoStick/grubenv reached
  fi
  search --no-floppy --file --set=root /EFI/NoStick/win-usual/bootmgfw.efi
  chainloader /EFI/NoStick/win-usual/bootmgfw.efi
}

'@
    if ($withOs) {
        $m += @'
menuentry "No-Stick admin" --id "iso:nostick-os" {
  set isofile=/NoStick/nostick-os.iso
  search --no-floppy --file --set=isodev $isofile
  loopback loop ($isodev)$isofile
  linux (loop)/live/vmlinuz boot=live nsiso=$isofile live-media=/dev/loop7 quiet splash loglevel=3 vt.global_cursor_default=0
  initrd (loop)/live/initrd.img
}

'@
    }
    $m += @'
menuentry "Restart" --id "act:restart" { reboot }
menuentry "Power off" --id "act:poweroff" { halt }
menuentry "Firmware settings (BIOS)" --id "act:firmware" { fwsetup }
'@
    $m -replace "`r`n", "`n"
}

function Get-OsEntry {
    (@'
menuentry "No-Stick admin" --id "iso:nostick-os" {
  set isofile=/NoStick/nostick-os.iso
  search --no-floppy --file --set=isodev $isofile
  loopback loop ($isodev)$isofile
  linux (loop)/live/vmlinuz boot=live nsiso=$isofile live-media=/dev/loop7 quiet splash loglevel=3 vt.global_cursor_default=0
  initrd (loop)/live/initrd.img
}

'@) -replace "`r`n", "`n"
}

function Get-EfiEntries([string]$e) {   # other systems already on this PC's boot partition (Ubuntu and friends)
    $out = @()
    foreach ($d in Get-ChildItem "$e\EFI" -Directory -ErrorAction SilentlyContinue) {
        if (@('NoStick', 'Boot', 'Microsoft') -contains $d.Name) { continue }
        $f = @('shimx64.efi', 'grubx64.efi') | Where-Object { Test-Path (Join-Path $d.FullName $_) } | Select-Object -First 1
        if (-not $f) { continue }
        $t = $d.Name.Substring(0, 1).ToUpper() + $d.Name.Substring(1)
        $p = "/EFI/$($d.Name)/$f"
        $out += [pscustomobject]@{ id = "efi:$($d.Name)"; title = $t
            text = "menuentry `"$t`" --id `"efi:$($d.Name)`" {`n  search --no-floppy --file --set=root $p`n  chainloader $p`n}`n`n" }
    }
    $out
}

function Add-MenuLines([string]$cfg, [string]$e, [bool]$withOs) {   # add what is missing, above the Restart line
    $add = ''; $script:Added = @()
    foreach ($x in Get-EfiEntries $e) { if (-not $cfg.Contains("`"$($x.id)`"")) { $add += $x.text; $script:Added += $x.title } }
    if ($withOs -and -not $cfg.Contains('/NoStick/nostick-os.iso')) { $add += Get-OsEntry; $script:Added += 'No-Stick admin' }
    if (-not $add) { return $cfg }
    $i = $cfg.IndexOf('menuentry "Restart"')
    if ($i -lt 0) { return ($cfg.TrimEnd("`n") + "`n`n" + $add) }
    $cfg.Substring(0, $i) + $add + $cfg.Substring($i)
}

function Do-Os {
    if (-not (Test-Admin)) { Refuse 'This needs an administrator PowerShell window.' }
    $url = if ($From) { $From } else { 'https://github.com/wallisoft/no-stick/releases/latest/download/nostick-os.iso' }
    New-Item -ItemType Directory -Force $Dir | Out-Null
    $iso = Join-Path $Dir 'nostick-os.iso'; $part = "$iso.part"
    $want = ''
    try { $want = (((New-Object Net.WebClient).DownloadString("$url.sha256")).Trim() -split '\s+')[0].ToLower() } catch { }
    if ($want -notmatch '^[0-9a-f]{64}$') { Refuse "Could not read the image's checksum from $url.sha256, so the download could not be checked." }
    if ((Test-Path $iso) -and (Get-FileHash $iso -Algorithm SHA256).Hash.ToLower() -eq $want) { Say "The No-Stick OS image is already in $Dir and matches its checksum." }
    else {
        $free = (Get-PSDrive ($env:SystemDrive.TrimEnd(':'))).Free
        if ($free -lt 1.5GB) { Refuse "Less than 1.5 GB free on $env:SystemDrive." }
        Say "Downloading the No-Stick OS image (about 870 MB) from $url"
        if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
            & curl.exe -L --fail --progress-bar -o $part $url
            if ($LASTEXITCODE -ne 0) { Remove-Item $part -Force -ErrorAction SilentlyContinue; Refuse "The download failed (curl ended with $LASTEXITCODE)." }
        } else { $ProgressPreference = 'SilentlyContinue'; Invoke-WebRequest $url -OutFile $part -UseBasicParsing }
        $got = (Get-FileHash $part -Algorithm SHA256).Hash.ToLower()
        if ($got -ne $want) { Remove-Item $part -Force; Refuse "The download does not match its checksum (wanted $want, got $got). It has been deleted." }
        Note "ABOUT TO: put the No-Stick OS image at $iso (sha256 $want). UNDO: delete that file."
        Move-Item $part $iso -Force
        Say 'Downloaded and checked.'
    }
    if (-not (Get-MenuId)) { Say "No-Stick's menu is not installed yet: 'install' will put the No-Stick OS on it."; return }
    $e = Mount-Esp
    try {
        $f = "$e\EFI\NoStick\nostick.cfg"
        $old = [IO.File]::ReadAllText($f)
        $new = Add-MenuLines $old $e $true
        if ($new -eq $old) { Say 'The menu already has these lines. Nothing more to do.' }
        else {
            $keep = "$f.before-" + (Get-Date -Format 'yyyyMMdd-HHmmss')
            Note "ABOUT TO: add menu lines ($($script:Added -join ', ')) to \EFI\NoStick\nostick.cfg on the boot partition; the menu as it was is kept beside it as $(Split-Path -Leaf $keep). UNDO: copy that file back over nostick.cfg."
            Copy-Item $f $keep -Force
            [IO.File]::WriteAllText($f, $new, (New-Object Text.ASCIIEncoding))
            Say ('Added to the menu: ' + ($script:Added -join ', '))
        }
    } finally { Dismount-Esp $e }
}

function Do-Admin {
    if (-not (Test-Admin)) { Refuse 'This needs an administrator PowerShell window.' }
    $id = Get-MenuId
    if (-not $id) { Refuse "No-Stick's menu is not installed here." }
    if (Get-ScheduledTask -TaskName $Task -ErrorAction SilentlyContinue) { Refuse 'The menu is still on trial. Restart, choose "Windows 11" in the menu, and try this again when Windows is back.' }
    $e = Mount-Esp
    try {
        $n = "$e\EFI\NoStick"
        # find the menu line that starts the live CD, by its id (inside a submenu the path is SUBMENU>LINE)
        $sub = ''; $last = ''; $lastIn = $false; $want = ''
        foreach ($l in [IO.File]::ReadAllLines("$n\nostick.cfg")) {
            if ($l -match '^submenu .*--id "([^"]+)"') { $sub = $Matches[1] }
            elseif ($l -match '^(\s*)menuentry .*--id "([^"]+)"') { $last = $Matches[2]; $lastIn = ($Matches[1].Length -gt 0) }
            elseif ($l -match '/NoStick/nostick-os\.iso' -and $last) { $want = $(if ($lastIn -and $sub) { "$sub>$last" } else { $last }); break }
        }
        if (-not $want) { Refuse 'The live CD is not on the menu yet. Add it with:  install-nostick.ps1 os' }
        $keep = @()
        if (Test-Path "$n\grubenv") { $keep = @([IO.File]::ReadAllLines("$n\grubenv") | Where-Object { $_ -and $_ -notmatch '^#' -and $_ -notmatch '^next_entry=' }) }
        $body = "# GRUB Environment Block`n" + (($keep + "next_entry=$want") -join "`n") + "`n"
        if ($body.Length -gt 1024) { Refuse 'The menu''s settings block is full.' }
        Note "ABOUT TO: ask the menu to start '$want' (No-Stick admin) once, then restart this PC. The menu clears the request as it uses it. UNDO: none needed; the next start after that is as usual."
        [IO.File]::WriteAllBytes("$n\grubenv", [Text.Encoding]::ASCII.GetBytes($body + ('#' * (1024 - $body.Length))))
    } finally { Dismount-Esp $e }
    if ((Get-FwOrder)[0] -ne $id) {
        Note "ABOUT TO: ask the firmware to start No-Stick $id ONCE at the next restart (it is not first in the start order). UNDO: bcdedit /deletevalue {fwbootmgr} bootsequence"
        bcdedit /set '{fwbootmgr}' bootsequence $id | Out-Null
    }
    Say 'Restarting into No-Stick admin in 5 seconds.'
    shutdown /r /t 5 | Out-Null
}

function Do-Check {
    $r = Get-Readiness
    if ($r.stop.Count) { Say 'This PC is not ready for No-Stick:'; $r.stop | ForEach-Object { Say "  - $_" } }
    else { Say 'This PC is ready for No-Stick.' }
    $r.warn | ForEach-Object { Say "  note: $_" }
    if (Test-Admin) {
        # what the PC starts today: the firmware's start order, by name
        $names = @()
        foreach ($id in Get-FwOrder) {
            $d = (bcdedit /enum $id 2>$null | Select-String '^description') -replace '^description\s+', ''
            if ($d) { $names += "$d" }
        }
        if ($names.Count) { Say ('This PC starts, in order: ' + ($names -join ', ')) }
    }
    if (Get-MenuId) { Say "No-Stick's menu is already installed here (see: status)." }
    Say 'Nothing has been changed.'
}

function Start-Trial([string]$id) {
    Note "ABOUT TO: ask the firmware to start No-Stick $id ONCE at the next restart (bcdedit /set {fwbootmgr} bootsequence). The lasting start order is not changed. UNDO: bcdedit /deletevalue '{fwbootmgr}' bootsequence"
    bcdedit /set '{fwbootmgr}' bootsequence $id | Out-Null
    $me = Join-Path $Dir 'install-nostick.ps1'
    $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$me`" confirm"
    $trg = New-ScheduledTaskTrigger -AtStartup
    Note "ABOUT TO: add a scheduled task '$Task' that runs once at the next start of Windows to see whether the trial worked, then removes itself. UNDO: Unregister-ScheduledTask $Task"
    Register-ScheduledTask -TaskName $Task -Action $act -Trigger $trg -User 'SYSTEM' -RunLevel Highest -Force | Out-Null
}

function Do-Install {
    $r = Get-Readiness
    if ($r.stop.Count) { Refuse ($r.stop -join "`n         ") }
    if (Get-MenuId) { Refuse "No-Stick's menu is already installed here. Use 'status', 'trial' or 'uninstall'." }
    $e = Mount-Esp
    try {
        if (Test-Path "$e\EFI\NoStick") { Refuse "There is already an \EFI\NoStick folder on the boot partition, but no record of an install in $Dir. Use 'uninstall' first; it keeps a copy." }
        New-Item -ItemType Directory -Force $Dir | Out-Null
        $bak = Join-Path $Dir 'bcd-before-nostick'
        if (-not (Test-Path $bak)) { bcdedit /export $bak | Out-Null }
        Note "ABOUT TO: add No-Stick's boot menu. New folder \EFI\NoStick on the boot partition (loader, theme, a starter menu, a copy of the Windows boot manager for a direct Windows line). Nothing existing is replaced. One new firmware entry 'No-Stick', placed LAST in the start order. Boot settings as they were are saved in $bak. UNDO: install-nostick.ps1 uninstall"
        $n = "$e\EFI\NoStick"
        New-Item -ItemType Directory -Force $n, "$n\theme", "$n\win-usual" | Out-Null
        Copy-Item (Join-Path $Here 'grubx64.efi') "$n\grubx64.efi" -Force
        Copy-Item (Join-Path $Here 'theme\*') "$n\theme\" -Force
        # a direct line to this Windows: its own copy of the boot manager, with boot settings that name only this Windows
        Copy-Item "$e\EFI\Microsoft\Boot\bootmgfw.efi" "$n\win-usual\bootmgfw.efi" -Force
        foreach ($loc in @('en-US', (Get-UICulture).Name) | Select-Object -Unique) {
            if (Test-Path "$e\EFI\Microsoft\Boot\$loc\bootmgfw.efi.mui") {
                New-Item -ItemType Directory -Force "$n\win-usual\$loc" | Out-Null
                Copy-Item "$e\EFI\Microsoft\Boot\$loc\bootmgfw.efi.mui" "$n\win-usual\$loc\" -Force
            }
        }
        $cur = Get-FirstGuid (bcdedit /enum '{current}' /v)
        if (-not $cur) { throw 'Could not read this Windows'' boot entry.' }
        bcdedit /export "$n\win-usual\BCD" | Out-Null
        bcdedit /store "$n\win-usual\BCD" /default $cur | Out-Null
        bcdedit /store "$n\win-usual\BCD" /displayorder $cur | Out-Null
        bcdedit /store "$n\win-usual\BCD" /timeout 0 | Out-Null
        try { bcdedit /store "$n\win-usual\BCD" /deletevalue '{bootmgr}' bootsequence 2>$null | Out-Null } catch { }
        Get-ChildItem "$n\win-usual" -Filter 'BCD.LOG*' -Force -ea 0 | Remove-Item -Force -ea 0
        [IO.File]::WriteAllText("$n\win-usual\info", "title=Windows 11`n")
        New-EnvBlock "$n\grubenv"
        $withOs = Test-Path (Join-Path $Dir 'nostick-os.iso')
        [IO.File]::WriteAllText("$n\nostick.cfg", (Add-MenuLines (Get-StarterMenu $false) $e $withOs), (New-Object Text.ASCIIEncoding))
        # the firmware entry: a copy of Windows' own, pointed at No-Stick's loader, kept at the END of the order
        $out = bcdedit /copy '{bootmgr}' /d 'No-Stick'
        $id = Get-FirstGuid $out
        if (-not $id) { throw "Could not add the firmware entry: $out" }
        bcdedit /set $id path '\EFI\NoStick\grubx64.efi' | Out-Null
        bcdedit /set '{fwbootmgr}' displayorder $id /addlast | Out-Null
        Set-Content -LiteralPath $IdFile -Value $id -Encoding ASCII
        Copy-Item $PSCommandPath (Join-Path $Dir 'install-nostick.ps1') -Force
        Start-Trial $id
        Say "No-Stick's menu is installed and will be tried ONCE at the next restart."
        Say ''
        Say 'Restart the PC. You should see the No-Stick menu: choose "Windows 11".'
        Say 'When Windows is back, No-Stick is made the first thing this PC shows.'
        Say 'If the menu does not appear, the PC simply starts Windows as before and nothing more is changed.'
        if (-not $withOs) { Say "To add the No-Stick OS (the menu editor) to the menu:  install-nostick.ps1 os" }
        $r.warn | ForEach-Object { Say "note: $_" }
    } finally { Dismount-Esp $e }
}

function Do-Trial {
    if (-not (Test-Admin)) { Refuse 'This needs an administrator PowerShell window.' }
    $id = Get-MenuId
    if (-not $id) { Refuse "No-Stick's menu is not installed here." }
    $e = Mount-Esp
    try { if (Test-Path "$e\EFI\NoStick\grubenv") { New-EnvBlock "$e\EFI\NoStick\grubenv" } } finally { Dismount-Esp $e }
    Start-Trial $id
    Say 'The No-Stick menu will be tried once at the next restart. Choose "Windows 11" in it.'
}

function Do-Confirm {
    $id = Get-MenuId
    if (-not $id) { return }
    $reached = $false
    $e = Mount-Esp
    try {
        $f = "$e\EFI\NoStick\grubenv"
        if (Test-Path $f) { $reached = ([IO.File]::ReadAllText($f) -match '(?m)^reached=1') }
    } finally { Dismount-Esp $e }
    try { bcdedit /deletevalue '{fwbootmgr}' bootsequence 2>$null | Out-Null } catch { }
    if ($reached) {
        Note "ABOUT TO: the trial worked (Windows was started from No-Stick's menu), so put No-Stick $id FIRST in the firmware's start order. UNDO: bcdedit /set '{fwbootmgr}' displayorder '{bootmgr}' /addfirst"
        bcdedit /set '{fwbootmgr}' displayorder $id /addfirst | Out-Null
        Set-Content -LiteralPath (Join-Path $Dir 'RESULT.txt') -Value ((Get-Date -Format s) + "  The trial worked. No-Stick's menu is now the first thing this PC shows.") -Encoding UTF8
    } else {
        Note "The trial did not reach Windows through No-Stick's menu. The start order has been left as it was. Run 'install-nostick.ps1 trial' to try again, or 'uninstall' to remove it."
        Set-Content -LiteralPath (Join-Path $Dir 'RESULT.txt') -Value ((Get-Date -Format s) + "  The trial did not work: Windows was not started from No-Stick's menu. Nothing else was changed. See https://no-stick.uk/help/secure-boot.html") -Encoding UTF8
    }
    try { Unregister-ScheduledTask -TaskName $Task -Confirm:$false -ea Stop } catch { }
}

function Do-Status {
    $id = Get-MenuId
    if (-not $id) { Say "No-Stick's menu is not installed on this PC."; return }
    Say "No-Stick firmware entry: $id"
    $order = Get-FwOrder
    $pos = [array]::IndexOf($order, $id)
    if ($pos -eq 0) { Say 'Start order: No-Stick is first.' } elseif ($pos -gt 0) { Say "Start order: No-Stick is number $($pos + 1) of $($order.Count); the PC starts something else first." } else { Say 'Start order: No-Stick is not in it.' }
    if (Get-ScheduledTask -TaskName $Task -ea 0) { Say 'A trial is waiting for the next restart.' }
    if (Test-Admin) {
        $e = Mount-Esp
        try {
            $n = "$e\EFI\NoStick"
            Say ("Loader: " + $(if (Test-Path "$n\grubx64.efi") { 'present' } else { 'MISSING' }) + "   menu: " + $(if (Test-Path "$n\nostick.cfg") { 'present' } else { 'MISSING' }))
            Get-ChildItem $n -Directory -Filter 'win-*' -ea 0 | ForEach-Object { Say "Windows line: $($_.Name)" }
        } finally { Dismount-Esp $e }
    }
    $res = Join-Path $Dir 'RESULT.txt'
    if (Test-Path $res) { Say ('Last trial: ' + (Get-Content $res -TotalCount 1)) }
}

function Do-Uninstall {
    if (-not (Test-Admin)) { Refuse 'This needs an administrator PowerShell window.' }
    $id = Get-MenuId
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $keep = Join-Path $Dir "removed-$stamp"
    Note "ABOUT TO: remove No-Stick's boot menu. Firmware entry $id taken out of the start order and deleted; \EFI\NoStick MOVED (not deleted) to $keep; Windows Boot Manager put first. Disk files in $Dir are kept."
    try { bcdedit /deletevalue '{fwbootmgr}' bootsequence 2>$null | Out-Null } catch { }
    bcdedit /set '{fwbootmgr}' displayorder '{bootmgr}' /addfirst | Out-Null
    if ($id) {
        try { bcdedit /set '{fwbootmgr}' displayorder $id /remove | Out-Null } catch { }
        try { bcdedit /delete $id | Out-Null } catch { Say "note: the firmware entry $id could not be deleted (it may already be gone)." }
    }
    $e = Mount-Esp
    try {
        if (Test-Path "$e\EFI\NoStick") {
            New-Item -ItemType Directory -Force $keep | Out-Null
            Copy-Item "$e\EFI\NoStick\*" $keep -Recurse -Force
            $a = (Get-ChildItem "$e\EFI\NoStick" -Recurse -File -Force | Measure-Object).Count
            $b = (Get-ChildItem $keep -Recurse -File -Force | Measure-Object).Count
            if ($b -ge $a) { Remove-Item "$e\EFI\NoStick" -Recurse -Force } else { Say "note: the copy in $keep looked incomplete ($b of $a files), so \EFI\NoStick has been left on the boot partition." }
        }
    } finally { Dismount-Esp $e }
    try { Unregister-ScheduledTask -TaskName $Task -Confirm:$false -ea Stop } catch { }
    if (Test-Path $IdFile) { Move-Item $IdFile (Join-Path $keep 'nostick-menu-id.txt') -Force -ea 0 }
    Say "No-Stick's menu has been removed. This PC starts Windows directly again."
    Say "What was on the boot partition is kept in $keep. Your disk files in $Dir are untouched."
}

switch ($Mode) {
    'check'     { Do-Check }
    'install'   { Do-Install }
    'trial'     { Do-Trial }
    'confirm'   { Do-Confirm }
    'status'    { Do-Status }
    'os'        { Do-Os }
    'admin'     { Do-Admin }
    'uninstall' { Do-Uninstall }
}
