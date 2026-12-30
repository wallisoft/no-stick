<#
No-Stick for Windows: the helper that does the privileged work. Windows PowerShell 5.1 or later.
Every step uses tools that ship with Windows (diskpart, DISM, bcdedit, the Storage cmdlets). Nothing is
installed, no driver is added and no boot file is replaced: the only thing ever changed outside the
No-Stick folder is ONE entry in the boot menu, and "unhook" takes it out again.

  nostick-win.ps1 status  [-Vhd FILE]                 what is in the boot menu, and is this PC ready?
  nostick-win.ps1 newvhd  -Iso FILE -Vhd FILE [-SizeGB 64] [-Index 1] [-User NAME]
                                                      make a virtual disk and copy Windows onto it
  nostick-win.ps1 hook    -Vhd FILE [-Name TEXT] [-FirstRun]
                                                      DO:   add the disk to the boot menu (default unchanged;
                                                      with -FirstRun it is the default until its setup is done)
  nostick-win.ps1 unhook  -Vhd FILE                   UNDO: take it out of the boot menu again
  nostick-win.ps1 bootonce -Vhd FILE                  start it at the next restart only, then back to normal

Add -Elevate when starting it from an ordinary (non-administrator) window: it asks Windows for administrator
permission (the usual UAC prompt), runs itself again with it, and relays what that run says, line by line.

Exit codes: 0 done, 1 refused (nothing changed), 2 failed part-way (the message says what to check).
#>
param(
    [Parameter(Position = 0)][ValidateSet('status', 'newvhd', 'hook', 'unhook', 'bootonce')][string]$Mode = 'status',
    [string]$Vhd = 'C:\NoStick\windows.vhdx',
    [string]$Iso = '',
    [string]$Name = '',
    [int]$SizeGB = 64,
    [int]$Index = 1,
    [string]$User = '',
    [switch]$FirstRun,
    [switch]$Elevate,
    [string]$Log = ''
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$NsDir = 'C:\NoStick'

# everything said goes through here: to the screen, or (when run elevated on someone's behalf) to the log they read
function Say([string]$t) { if ($Log) { Add-Content -LiteralPath $Log -Value $t -Encoding UTF8 } else { Write-Output $t } }
function Refuse([string]$t) { Say "REFUSED: $t"; Say 'Nothing has been changed.'; exit 1 }
function Fail([string]$t) { Say "FAILED: $t"; exit 2 }

function Test-Admin {
    $p = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# bcdedit's labels are translated on non-English Windows, so entries are read by shape, never by label:
# blocks are separated by blank lines, the first {guid} in a block is its identifier, and a native-boot
# disk shows up as  vhd=[C:]\path\file.vhdx  in the block.
function Get-BootEntries {
    $out = (& bcdedit.exe /enum osloader /v) -join "`n"
    $list = @()
    foreach ($block in ($out -split "(\r?\n){2,}")) {
        if ($block -notmatch '\{[0-9a-fA-F-]{36}\}') { continue }
        $id = $Matches[0]
        $file = ''
        if ($block -match 'vhd=\[([A-Za-z]:)\]([^,\r\n]+)') { $file = ($Matches[1] + $Matches[2]).Trim() }
        $list += [pscustomobject]@{ Id = $id; Vhd = $file }
    }
    $list
}
function Get-OurEntries([string]$file) {
    @(Get-BootEntries | Where-Object { $_.Vhd -and ($_.Vhd -ieq $file) })
}
function Get-BcdPath([string]$file) {
    # C:\NoStick\x.vhdx  ->  vhd=[C:]\NoStick\x.vhdx
    $full = [IO.Path]::GetFullPath($file)
    'vhd=[' + $full.Substring(0, 2) + ']' + $full.Substring(2)
}

# Things that make Windows unable (or unsafe) to start from a virtual disk kept on this drive.
function Get-Blockers([string]$file) {
    $why = @()
    $letter = ([IO.Path]::GetFullPath($file)).Substring(0, 1)
    try {
        $disk = Get-Partition -DriveLetter $letter | Get-Disk
        if ($disk.BusType -eq 'USB') { $why += "Drive ${letter}: is a USB drive. Windows cannot start from a virtual disk kept on USB; put it on an internal drive." }
    } catch { }
    try {
        $bl = Get-BitLockerVolume -MountPoint "${letter}:" -ErrorAction Stop
        if ($bl.VolumeStatus -ne 'FullyDecrypted') {
            $why += "Drive ${letter}: is BitLocker-encrypted. Microsoft does not support starting Windows from a virtual disk on an encrypted drive; keep the disk on an unencrypted volume."
        }
    } catch { }
    if (Test-Path $file) {
        try {
            $img = Get-DiskImage -ImagePath $file
            $grow = [math]::Max(0, $img.Size - $img.FileSize)
            $free = (Get-Volume -DriveLetter $letter).SizeRemaining
            if ($free -lt ($grow + 8GB)) {
                $why += ("Drive ${letter}: has {0:N0} GB free, but this disk grows to its full {1:N0} GB when it starts and Windows also needs room for a page file. Free up space first." -f ($free / 1GB), ($img.Size / 1GB))
            }
        } catch { }
    }
    $why
}
# Seen from inside a Windows that started from a virtual disk, bcdedit shows that entry as "locate=...", not
# "vhd=...", so the boot menu cannot tell us. The disk itself can: its bus type is "File Backed Virtual".
function Test-InVirtualDisk {
    try { [bool](Get-Disk | Where-Object { $_.IsBoot -and $_.BusType -eq 'File Backed Virtual' }) } catch { $false }
}
# The real id of the Windows that is running now ({current} means something else once another Windows is running).
function Get-CurrentId {
    if (((& bcdedit.exe /enum '{current}' /v) -join ' ') -match '\{[0-9a-fA-F-]{36}\}') { $Matches[0] } else { '' }
}
# First start without questions: a local account, no welcome screens, and one automatic sign-in.
function Write-AnswerFile([string]$root, [string]$user) {
    $ui = 'en-US'
    $intl = (& dism.exe "/Image:$root" /Get-Intl) -join "`n"
    if ($intl -match 'Default system UI language\s*:\s*([A-Za-z-]+)') { $ui = $Matches[1] }
    $here = (Get-Culture).Name
    $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
 <settings pass="oobeSystem">
  <component name="Microsoft-Windows-International-Core" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
   <InputLocale>$here</InputLocale><SystemLocale>$here</SystemLocale><UILanguage>$ui</UILanguage><UserLocale>$here</UserLocale>
  </component>
  <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
   <OOBE><HideEULAPage>true</HideEULAPage><HideOEMRegistrationScreen>true</HideOEMRegistrationScreen><HideOnlineAccountScreens>true</HideOnlineAccountScreens><HideWirelessSetupInOOBE>true</HideWirelessSetupInOOBE><ProtectYourPC>3</ProtectYourPC></OOBE>
   <UserAccounts><LocalAccounts><LocalAccount wcm:action="add"><Name>$user</Name><Group>Administrators</Group><Password><Value></Value><PlainText>true</PlainText></Password></LocalAccount></LocalAccounts></UserAccounts>
   <AutoLogon><Enabled>true</Enabled><LogonCount>1</LogonCount><Username>$user</Username><Password><Value></Value><PlainText>true</PlainText></Password></AutoLogon>
  </component>
 </settings>
</unattend>
"@
    New-Item -ItemType Directory "$root\Windows\Panther" -Force | Out-Null
    Set-Content -LiteralPath "$root\Windows\Panther\unattend.xml" -Value $xml -Encoding UTF8
}
# When its setup has finished, the new Windows hands the default start back to the Windows that made it.
function Write-HandBack([string]$root, [string]$homeId) {
    if (-not $homeId) { return }
    New-Item -ItemType Directory "$root\Windows\Setup\Scripts" -Force | Out-Null
    Set-Content -LiteralPath "$root\Windows\Setup\Scripts\SetupComplete.cmd" -Encoding ASCII -Value @(
        '@echo off', 'rem No-Stick: setup is finished, so the PC goes back to starting its usual Windows by default.',
        "bcdedit /default $homeId", 'del "%~f0"')
}

function Get-FastStartup {
    try { [int](Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -ErrorAction Stop).HiberbootEnabled -eq 1 } catch { $false }
}
function Save-BootBackup {
    New-Item -ItemType Directory $NsDir -Force | Out-Null
    $first = Join-Path $NsDir 'bcd-before-no-stick'
    if (-not (Test-Path $first)) { & bcdedit.exe /export $first | Out-Null; Say "Boot menu as it was before No-Stick saved to $first" }
    $prev = Join-Path $NsDir 'bcd-previous'
    Remove-Item $prev -Force -ErrorAction SilentlyContinue
    & bcdedit.exe /export $prev | Out-Null
    if (-not (Test-Path $prev)) { Refuse 'could not save a backup of the boot menu, so it was left alone.' }
}

if (-not (Test-Admin)) {
    if (-not $Elevate) { Refuse 'this needs an administrator PowerShell (or add -Elevate to be asked for permission).' }
    # ask for permission, run this same file again with it, and pass on what it says as it says it
    $relay = Join-Path (Split-Path -Parent $PSCommandPath) ('nostick-' + [guid]::NewGuid().ToString('N') + '.log')
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath), $Mode,
           '-Vhd', ('"{0}"' -f $Vhd), '-SizeGB', $SizeGB, '-Index', $Index, '-Log', ('"{0}"' -f $relay))
    if ($Iso)  { $a += '-Iso',  ('"{0}"' -f $Iso) }
    if ($Name) { $a += '-Name', ('"{0}"' -f $Name) }
    if ($User) { $a += '-User', ('"{0}"' -f $User) }
    if ($FirstRun) { $a += '-FirstRun' }
    try { $p = Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -PassThru -ArgumentList $a }
    catch { Refuse 'administrator permission was not given.' }
    $null = $p.Handle                                   # keeps the exit code readable once it has finished
    $seen = 0
    do {
        Start-Sleep -Milliseconds 400
        if (Test-Path $relay) {
            $lines = @(Get-Content -LiteralPath $relay -Encoding UTF8)
            if ($lines.Count -gt $seen) { $lines[$seen..($lines.Count - 1)]; $seen = $lines.Count }
        }
    } while (-not $p.HasExited)
    if (Test-Path $relay) {
        $lines = @(Get-Content -LiteralPath $relay -Encoding UTF8)
        if ($lines.Count -gt $seen) { $lines[$seen..($lines.Count - 1)] }
        Remove-Item -LiteralPath $relay -Force -ErrorAction SilentlyContinue
    }
    exit $p.ExitCode
}
$Vhd = [IO.Path]::GetFullPath($Vhd)
trap { Say "FAILED: $($_.Exception.Message)"; exit 2 }

switch ($Mode) {

'status' {
    $os = Get-CimInstance Win32_OperatingSystem
    Say ("PC: {0}, build {1}" -f $os.Caption, $os.BuildNumber)
    $all = @(Get-BootEntries)
    $vhds = @($all | Where-Object { $_.Vhd })
    Say ("Boot menu: {0} entr{1}, {2} of them a virtual disk" -f $all.Count, $(if ($all.Count -eq 1) { 'y' } else { 'ies' }), $vhds.Count)
    foreach ($e in $vhds) { Say ("  {0}  {1}{2}" -f $e.Id, $e.Vhd, $(if (Test-Path $e.Vhd) { '' } else { '   (FILE MISSING)' })) }
    if (Test-Path $Vhd) {
        $img = Get-DiskImage -ImagePath $Vhd
        Say ("Disk: {0}  ({1:N1} GB used of {2:N0} GB, {3}, {4})" -f $Vhd, ($img.FileSize / 1GB), ($img.Size / 1GB),
            $(if ($img.Attached) { 'attached' } else { 'not attached' }),
            $(if (@(Get-OurEntries $Vhd).Count) { 'IN the boot menu' } else { 'not in the boot menu' }))
    } else { Say "Disk: $Vhd does not exist yet" }
    $b = @(Get-Blockers $Vhd)
    if ($b.Count) { $b | ForEach-Object { Say "Blocker: $_" } } else { Say 'Ready: nothing on this PC stands in the way.' }
    if (Get-FastStartup) { Say 'Note: Fast Startup is on. Always use Restart (not Shut down) when switching between the two Windows.' }
    exit 0
}

'newvhd' {
    if (-not $Iso -or -not (Test-Path $Iso)) { Refuse "the ISO was not found: $Iso" }
    if (Test-Path $Vhd) { Refuse "$Vhd already exists." }
    $b = @(Get-Blockers $Vhd); if ($b.Count) { Refuse ($b -join ' ') }
    $letter = (68..90 | ForEach-Object { [char]$_ } | Where-Object { -not (Get-Volume -DriveLetter $_ -ErrorAction SilentlyContinue) -and -not (Test-Path "${_}:\") } | Select-Object -Last 1)
    if (-not $letter) { Refuse 'no spare drive letter to work with.' }
    New-Item -ItemType Directory (Split-Path $Vhd) -Force | Out-Null
    Say "Creating $Vhd ($SizeGB GB, grows as it fills)..."
    $script = Join-Path $env:TEMP 'nostick-diskpart.txt'
    Set-Content $script -Encoding ASCII -Value @(
        "create vdisk file=`"$Vhd`" maximum=$($SizeGB * 1024) type=expandable", 'attach vdisk', 'convert gpt',
        'create partition primary', 'format quick fs=ntfs label="NoStick"', "assign letter=$letter")
    & diskpart.exe /s $script | Out-Null
    Remove-Item $script -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path "${letter}:\")) { Remove-Item $Vhd -Force -ErrorAction SilentlyContinue; Fail 'the new disk did not come up. It has been removed again.' }
    try {
        Say 'Copying Windows onto it (a few minutes)...'
        $m = Mount-DiskImage $Iso -PassThru
        $src = ($m | Get-Volume).DriveLetter
        $wim = Get-ChildItem "${src}:\sources\install.*" | Where-Object { $_.Extension -in '.wim', '.esd' } | Select-Object -First 1
        if (-not $wim) { throw 'this ISO has no Windows image in it (sources\install.wim).' }
        Expand-WindowsImage -ImagePath $wim.FullName -Index $Index -ApplyPath "${letter}:\" | Out-Null
    } catch {
        Dismount-DiskImage $Iso -ErrorAction SilentlyContinue | Out-Null
        Dismount-DiskImage $Vhd -ErrorAction SilentlyContinue | Out-Null
        Remove-Item $Vhd -Force -ErrorAction SilentlyContinue
        Fail "$($_.Exception.Message) The half-made disk has been removed."
    }
    Dismount-DiskImage $Iso | Out-Null
    Write-HandBack "${letter}:" (Get-CurrentId)
    if ($User) { Write-AnswerFile "${letter}:" $User; Say "First start will make the account '$User' (no password) and skip the welcome screens." }
    $ok = Test-Path "${letter}:\Windows\System32\winload.efi"
    Dismount-DiskImage $Vhd | Out-Null
    if (-not $ok) { Fail 'Windows was copied but its boot loader is missing. The disk has been left for inspection.' }
    Say "Done. Windows is on $Vhd. It is not in the boot menu yet."
    Say 'Reminder: a second copy of Windows needs its own licence from Microsoft. No-Stick supplies neither Windows nor a key.'
    exit 0
}

'hook' {
    if (-not (Test-Path $Vhd)) { Refuse "the disk was not found: $Vhd" }
    if (@(Get-OurEntries $Vhd).Count) { Say 'Already in the boot menu. Nothing to do.'; exit 0 }
    $b = @(Get-Blockers $Vhd); if ($b.Count) { Refuse ($b -join ' ') }
    if (-not $Name) { $Name = 'No-Stick: ' + [IO.Path]::GetFileNameWithoutExtension($Vhd) }
    $before = @(Get-BootEntries).Count
    Save-BootBackup
    # copy this PC's own, working entry and point the copy at the virtual disk: the Microsoft-documented way
    $res = (& bcdedit.exe /copy '{current}' /d $Name) -join ' '
    if ($res -notmatch '\{[0-9a-fA-F-]{36}\}') { Fail "the boot menu would not take a new entry: $res" }
    $id = $Matches[0]
    $dev = Get-BcdPath $Vhd
    try {
        & bcdedit.exe /set $id device $dev | Out-Null;   if ($LASTEXITCODE) { throw 'device' }
        & bcdedit.exe /set $id osdevice $dev | Out-Null; if ($LASTEXITCODE) { throw 'osdevice' }
        & bcdedit.exe /set $id detecthal on | Out-Null
        & bcdedit.exe /deletevalue $id resumeobject 2>$null | Out-Null      # it must never resume the other Windows' sleep image
        & bcdedit.exe /displayorder $id /addlast | Out-Null
    } catch {
        & bcdedit.exe /delete $id /cleanup | Out-Null
        Fail 'the new entry could not be pointed at the disk, so it was taken out again. The boot menu is as it was.'
    }
    $mine = @(Get-OurEntries $Vhd)
    if ($mine.Count -ne 1 -or @(Get-BootEntries).Count -ne ($before + 1)) {
        & bcdedit.exe /delete $id /cleanup | Out-Null
        Fail 'the boot menu did not read back as expected, so the entry was taken out again.'
    }
    if ($FirstRun) {
        # while it sets itself up it restarts more than once, so it has to be what the PC starts by default;
        # the script put inside it by newvhd hands the default back when setup has finished
        $homeId = Get-CurrentId
        Set-Content (Join-Path $NsDir 'default-before-first-run.txt') $homeId -Encoding ASCII
        & bcdedit.exe /default $id | Out-Null
        Say "Added to the boot menu as '$Name' ($id) and made the default while it sets itself up."
        Say "It hands the default back to your usual Windows when setup is finished. To do that by hand: bcdedit /default $homeId"
        exit 0
    }
    Say "Added to the boot menu as '$Name' ($id). Your usual Windows is still the default."
    Say 'To try it: restart and pick it from the menu, or use  bootonce  to start it at the next restart only.'
    if (Get-FastStartup) { Say 'Fast Startup is on: use Restart, not Shut down, when switching between the two.' }
    exit 0
}

'unhook' {
    $mine = @(Get-OurEntries $Vhd)
    if (-not $mine.Count) { Say 'Not in the boot menu. Nothing to do.'; exit 0 }
    if (Test-InVirtualDisk) { Refuse 'this Windows is itself running from a virtual disk. Restart into your usual Windows first.' }
    $cur = ((& bcdedit.exe /enum '{current}' /v) -join ' ')
    foreach ($e in $mine) { if ($cur -match [regex]::Escape($e.Id)) { Refuse 'you are running from this disk right now. Restart into your usual Windows first.' } }
    $before = @(Get-BootEntries).Count
    Save-BootBackup
    foreach ($e in $mine) { & bcdedit.exe /delete $e.Id /cleanup | Out-Null }
    & bcdedit.exe /deletevalue '{bootmgr}' bootsequence 2>$null | Out-Null   # a pending "start it once" would point at nothing
    if (@(Get-OurEntries $Vhd).Count -or @(Get-BootEntries).Count -ne ($before - $mine.Count)) {
        Fail "the boot menu did not read back as expected. The menu as it was is in $NsDir\bcd-previous (restore with: bcdedit /import)."
    }
    Say "Removed from the boot menu. The disk itself ($Vhd) is untouched."
    exit 0
}

'bootonce' {
    $mine = @(Get-OurEntries $Vhd)
    if (-not $mine.Count) { Refuse 'this disk is not in the boot menu yet. Add it first (hook).' }
    & bcdedit.exe /bootsequence $mine[0].Id | Out-Null
    if ($LASTEXITCODE) { Fail 'the one-time start could not be set.' }
    Say 'Set. The NEXT restart starts from this disk, once. After that the PC goes back to your usual Windows by itself.'
    Say 'Use Restart (not Shut down) to go there.'
    exit 0
}
}
