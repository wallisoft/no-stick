<#
A fresh Windows 11 on demand: a new copy of a set-up Windows disk file, given its own line in No-Stick's menu.

    nostick-fresh.ps1 new NAME        copy the template to C:\NoStick\NAME.vhdx, add it to the boot menus
    nostick-fresh.ps1 remove NAME     take NAME out of the boot menus (its disk file is KEPT, for you to delete)
    nostick-fresh.ps1 list            the Windows disk files No-Stick's menu has lines for

The template is a Windows you have set up once and copied (-Template, default C:\NoStick\win11-template.vhdx).
Nothing is downloaded and no copy of Windows is supplied: this only copies a disk file that is already yours.
Every change is written to C:\NoStick\CHANGES.log before it is made. Answers are one line of JSON.
#>
param(
    [Parameter(Position = 0)][ValidateSet('new', 'remove', 'list')][string]$Mode = 'list',
    [Parameter(Position = 1)][string]$Name = '',
    [string]$Template = '',
    [string]$Title = ''
)
$ErrorActionPreference = 'Stop'
$Dir = Join-Path $env:SystemDrive 'NoStick'
if (-not $Template) { $Template = Join-Path $Dir 'win11-template.vhdx' }
$Helper = Join-Path $Dir 'nostick-win.ps1'
$Log = Join-Path $Dir 'CHANGES.log'

function Answer($o, [int]$code = 0) { Write-Output ($o | ConvertTo-Json -Compress); exit $code }
function Stop-With([string]$t) { Answer @{ ok = $false; error = $t } 1 }
function Note([string]$t) { Add-Content -LiteralPath $Log -Value ((Get-Date -Format s) + '  [fresh Windows] ' + $t) -Encoding UTF8 }
function Mount-Esp {
    foreach ($l in 'S', 'T', 'U', 'V', 'W', 'Y', 'Z') {
        if (-not (Test-Path "${l}:\")) { mountvol "${l}:" /s | Out-Null; if (Test-Path "${l}:\EFI") { return "${l}:" } }
    }
    throw 'Could not open the boot partition (run this as administrator).'
}
function Get-EntryFor([string]$disk) {      # the boot entry whose device is this disk file
    $want = 'vhd=[' + $disk.Substring(0, 2) + ']' + $disk.Substring(2)
    $block = @()
    foreach ($l in (bcdedit /enum osloader /v) + '') {
        if ($l -eq '') {
            if ($block | Where-Object { $_ -match '^device\s' -and $_.ToLower().Contains($want.ToLower()) }) {
                foreach ($b in $block) { if ($b -match '\{[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}\}') { return $Matches[0] } }
            }
            $block = @()
        } else { $block += $l }
    }
    ''
}
function Read-Menu([string]$n) { [IO.File]::ReadAllText("$n\nostick.cfg") -replace "`r`n", "`n" }
function Write-Menu([string]$n, [string]$text) {
    Copy-Item "$n\nostick.cfg" ("$n\nostick.cfg.before-" + (Get-Date -Format 'yyyyMMdd-HHmmss')) -Force
    [IO.File]::WriteAllText("$n\nostick.cfg", $text, (New-Object Text.ASCIIEncoding))
}

if ($Mode -eq 'list') {
    $e = Mount-Esp
    try {
        $items = @(Get-ChildItem "$e\EFI\NoStick" -Directory -Filter 'win-*' -ea 0 | ForEach-Object {
            $info = @{}; if (Test-Path "$($_.FullName)\info") { Get-Content "$($_.FullName)\info" | ForEach-Object { $k, $v = $_ -split '=', 2; $info[$k] = $v } }
            @{ id = "win:$($_.Name)"; title = $info['title']; file = $info['file'] }
        })
    } finally { mountvol $e /d | Out-Null }
    Answer @{ ok = $true; windows = $items }
}

if ($Name -notmatch '^[a-z0-9][a-z0-9-]{0,20}$') { Stop-With 'The name must be short: small letters, digits and dashes only.' }
$disk = Join-Path $Dir "$Name.vhdx"
$folder = "win-$Name"
$id = "win:$folder"

if ($Mode -eq 'new') {
    $t0 = Get-Date
    if (-not (Test-Path $Template)) { Stop-With "The template disk was not found: $Template" }
    if (Test-Path $disk) { Stop-With "$disk is already there. Choose another name." }
    if (-not (Test-Path $Helper)) { Stop-With "$Helper is missing (No-Stick's Windows helper)." }
    $need = (Get-Item $Template).Length + 20GB
    $free = (Get-Volume -DriveLetter $Dir.Substring(0, 1)).SizeRemaining
    if ($free -lt $need) { Stop-With ("Not enough room: {0:N0} GB free, {1:N0} GB wanted." -f ($free / 1GB), ($need / 1GB)) }
    if (-not $Title) { $Title = "Windows 11 $Name" }
    $Title = $Title -replace '["|\\$`]', ''
    $e = Mount-Esp
    try {
        $n = "$e\EFI\NoStick"
        if (-not (Test-Path "$n\nostick.cfg")) { Stop-With "No-Stick's menu is not installed on this PC." }
        if (Test-Path "$n\$folder") { Stop-With "The boot partition already has a $folder folder." }
        Note "ABOUT TO: make a fresh Windows '$Name': copy $Template to $disk; add it to Windows' own boot menu (the helper's 'hook'); new folder \EFI\NoStick\$folder (a copy of the boot manager and boot settings naming only this Windows); one new line '$Title' in No-Stick's menu (the menu as it was is kept beside it as nostick.cfg.before-DATE). UNDO: nostick-fresh.ps1 remove $Name, then delete $disk yourself."
        Copy-Item $Template $disk
        $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $Helper hook -Vhd $disk -Name "No-Stick: $Title" 2>&1
        $entry = Get-EntryFor $disk
        if (-not $entry) { Remove-Item $disk -Force; Stop-With ("The disk could not be added to the boot menu, so the copy was removed again: " + (($out | Select-Object -Last 2) -join ' ')) }
        New-Item -ItemType Directory -Force "$n\$folder" | Out-Null
        Copy-Item "$e\EFI\Microsoft\Boot\bootmgfw.efi" "$n\$folder\bootmgfw.efi" -Force
        foreach ($loc in @('en-US', (Get-UICulture).Name) | Select-Object -Unique) {
            if (Test-Path "$e\EFI\Microsoft\Boot\$loc\bootmgfw.efi.mui") {
                New-Item -ItemType Directory -Force "$n\$folder\$loc" | Out-Null
                Copy-Item "$e\EFI\Microsoft\Boot\$loc\bootmgfw.efi.mui" "$n\$folder\$loc\" -Force
            }
        }
        bcdedit /export "$n\$folder\BCD" | Out-Null
        bcdedit /store "$n\$folder\BCD" /default $entry | Out-Null
        bcdedit /store "$n\$folder\BCD" /displayorder $entry | Out-Null
        bcdedit /store "$n\$folder\BCD" /timeout 0 | Out-Null
        try { bcdedit /store "$n\$folder\BCD" /deletevalue '{bootmgr}' bootsequence 2>$null | Out-Null } catch { }
        Get-ChildItem "$n\$folder" -Filter 'BCD.LOG*' -Force -ea 0 | Remove-Item -Force -ea 0
        [IO.File]::WriteAllText("$n\$folder\info", "title=$Title`nfile=/NoStick/$Name.vhdx`n")
        # the menu line, in the same words the No-Stick OS writes (its Rebuild finds the folder and writes the same)
        $line = "  menuentry `"$Title`" --id `"$id`" {`n    search --no-floppy --file --set=root /EFI/NoStick/$folder/bootmgfw.efi`n    chainloader /EFI/NoStick/$folder/bootmgfw.efi`n  }`n"
        $menu = Read-Menu $n
        $path = "sub:winvhd>$id"
        $at = $menu.IndexOf('submenu "Windows virtual disks  >" --id "sub:winvhd" {')
        if ($at -ge 0) {
            $close = $menu.IndexOf("`n}`n", $at)
            $menu = $menu.Substring(0, $close + 1) + $line + $menu.Substring($close + 1)
        } else {
            $block = "submenu `"Windows virtual disks  >`" --id `"sub:winvhd`" {`n" + $line + "}`n"
            $before = $menu.IndexOf('menuentry "No-Stick admin"'); if ($before -lt 0) { $before = $menu.IndexOf('menuentry "Restart"') }
            if ($before -ge 0) { $menu = $menu.Substring(0, $before) + $block + $menu.Substring($before) } else { $menu = $menu + $block }
        }
        Write-Menu $n $menu
    } finally { mountvol $e /d | Out-Null }
    Answer @{ ok = $true; id = $id; path = $path; title = $Title; disk = $disk; seconds = [int]((Get-Date) - $t0).TotalSeconds }
}

if ($Mode -eq 'remove') {
    $keep = Join-Path $Dir ("removed-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    Note "ABOUT TO: take the Windows '$Name' out of the boot menus: its entry in Windows' own menu (the helper's 'unhook'), its line in No-Stick's menu (the menu as it was is kept as nostick.cfg.before-DATE), and \EFI\NoStick\$folder MOVED to $keep. The disk file $disk is KEPT."
    if ((Test-Path $disk) -and (Test-Path $Helper)) { & powershell -NoProfile -ExecutionPolicy Bypass -File $Helper unhook -Vhd $disk 2>&1 | Out-Null }
    $e = Mount-Esp
    try {
        $n = "$e\EFI\NoStick"
        if (Test-Path "$n\$folder") {
            New-Item -ItemType Directory -Force $keep | Out-Null
            Copy-Item "$n\$folder" $keep -Recurse -Force
            Remove-Item "$n\$folder" -Recurse -Force
        }
        $menu = Read-Menu $n
        $start = $menu.IndexOf("  menuentry `"", 0)
        $mark = "--id `"$id`" {"
        $at = $menu.IndexOf($mark)
        if ($at -ge 0) {
            $from = $menu.LastIndexOf("`n", $at) + 1
            $to = $menu.IndexOf("`n  }`n", $at) + 5
            Write-Menu $n ($menu.Substring(0, $from) + $menu.Substring($to))
        }
    } finally { mountvol $e /d | Out-Null }
    Answer @{ ok = $true; removed = $id; disk_kept = (Test-Path $disk); disk = $disk }
}
