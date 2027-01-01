<#
nostick-lib for Windows: answers the same questions, in the same format, as the No-Stick OS's nostick-lib,
so the one No-Stick app runs on Windows the way it runs in the live CD.

    nostick-lib.ps1 scan | lines | menu | conf | parts | firmware | changed
    nostick-lib.ps1 hide ID | show ID | default [ID] | timeout SECONDS | rename ID [TITLE] | move ID up|down
    nostick-lib.ps1 action add TITLE COMMANDS | action remove ID
    nostick-lib.ps1 next [ID] | write | original

It reads and writes the same files on the boot partition (\EFI\NoStick\nostick.cfg, menu.conf, grubenv, actions\).
Two things Windows cannot look inside are carried over from the menu that is already installed instead of being
re-examined: Linux disk files (.img) and which kind of live system an ISO is when its own contents are unreadable.
Needs an administrator window (the boot partition is not readable otherwise).
#>
param([Parameter(Position = 0)][string]$Cmd = '', [Parameter(Position = 1)][string]$A = '', [Parameter(Position = 2)][string]$B = '', [Parameter(Position = 3)][string]$C = '')
$ErrorActionPreference = 'Stop'
$Ascii = New-Object Text.ASCIIEncoding
function Out([string]$t) { [Console]::Out.Write($t + "`n") }
function Die([string]$t) { Out $t; exit 1 }

function Get-Esp {    # the boot partition that holds \EFI\NoStick, as a path that needs no drive letter
    foreach ($v in Get-CimInstance Win32_Volume -Filter "FileSystem='FAT32'") {
        if (Test-Path -LiteralPath ($v.DeviceID + 'EFI\NoStick')) { return $v.DeviceID }
    }
    ''
}
$script:Esp = Get-Esp
$NS = if ($script:Esp) { $script:Esp + 'EFI\NoStick' } else { '' }
function Need-Esp { if (-not $NS) { Die "No-Stick is not installed on this PC's boot partition." } }
function Read-Lf([string]$p) { if (Test-Path -LiteralPath $p) { ([IO.File]::ReadAllText($p) -replace "`r", '') } else { '' } }
function Write-Lf([string]$p, [string]$t) { [IO.File]::WriteAllText($p, $t, $Ascii) }

# ---- menu.conf
function Conf-Lines { @((Read-Lf "$NS\menu.conf") -split "`n" | Where-Object { $_ -ne '' }) }
function Conf([string]$k) { @(Conf-Lines | Where-Object { $_.StartsWith("$k=") } | ForEach-Object { $_.Substring($k.Length + 1) }) }

# ---- what an ISO is, without mounting it: its label and the names in its top folder (ISO 9660)
function Get-IsoKind([string]$path) {
    $r = @{ label = ''; names = @() }
    try {
        $fs = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
        try {
            $pvd = New-Object byte[] 2048
            $fs.Position = 16 * 2048; [void]$fs.Read($pvd, 0, 2048)
            if ([Text.Encoding]::ASCII.GetString($pvd, 1, 5) -ne 'CD001') { return $r }
            $r.label = [Text.Encoding]::ASCII.GetString($pvd, 40, 32).Trim()
            $lba = [BitConverter]::ToUInt32($pvd, 156 + 2); $len = [BitConverter]::ToUInt32($pvd, 156 + 10)
            if ($len -gt 65536) { $len = 65536 }
            $dir = New-Object byte[] $len
            $fs.Position = [int64]$lba * 2048; [void]$fs.Read($dir, 0, $len)
            $i = 0
            while ($i -lt $len) {
                $rl = $dir[$i]
                if ($rl -eq 0) { $i = ([math]::Floor($i / 2048) + 1) * 2048; continue }
                $nl = $dir[$i + 32]
                if ($nl -gt 1) { $r.names += ([Text.Encoding]::ASCII.GetString($dir, $i + 33, $nl) -replace ';1$', '' -replace '\.$', '').ToUpper() }
                $i += $rl
            }
        } finally { $fs.Close() }
    } catch { }
    $r
}

# ---- lines of the installed menu, by id: what Windows cannot work out again is carried over from here
function Get-Installed {
    $map = @{}; $id = ''; $title = ''
    foreach ($l in (Read-Lf "$NS\nostick.cfg") -split "`n") {
        if ($l -match '^\s*menuentry "([^"]*)" --id "([^"]+)"') { $title = $Matches[1]; $id = $Matches[2]; $map[$id] = @{ title = $title; body = @() } }
        elseif ($id -and $l -match '^\s*}') { $id = '' }
        elseif ($id) { $map[$id].body += $l.Trim() }
    }
    $map
}

function Scan {      # KIND|ID|TITLE|DRIVE|WHERE|STATE|EXTRA   (the same lines the OS's nostick-lib prints)
    $out = @()
    if ($NS) {
        foreach ($d in Get-ChildItem -LiteralPath $NS -Directory -Filter 'win-*' | Sort-Object Name) {
            if (-not (Test-Path -LiteralPath "$($d.FullName)\bootmgfw.efi")) { continue }
            $title = $d.Name; $file = ''
            $info = Read-Lf "$($d.FullName)\info"
            if ($info) {
                $t = @($info -split "`n" | Where-Object { $_ -match '^title=' } | ForEach-Object { $_.Substring(6) })[0]; if ($t) { $title = $t }
                $f = @($info -split "`n" | Where-Object { $_ -match '^file=' } | ForEach-Object { $_.Substring(5) })[0]; if ($f) { $file = $f }
            }
            $out += "win|win:$($d.Name)|$title|ESP|/EFI/NoStick/$($d.Name)/bootmgfw.efi|ready|$file"
        }
        $dirs = @(Get-ChildItem -LiteralPath ($script:Esp + 'EFI') -Directory | Where-Object { @('NoStick', 'BOOT', 'Microsoft') -notcontains $_.Name } | Sort-Object Name)
        foreach ($loader in 'shimx64.efi', 'grubx64.efi') {
            foreach ($d in $dirs) {
                if (-not (Test-Path -LiteralPath "$($d.FullName)\$loader")) { continue }
                if ($loader -eq 'grubx64.efi' -and (Test-Path -LiteralPath "$($d.FullName)\shimx64.efi")) { continue }
                $t = $d.Name.Substring(0, 1).ToUpper() + $d.Name.Substring(1)
                $out += "efi|efi:$($d.Name)|$t|ESP|/EFI/$($d.Name)/$loader|ready|"
            }
        }
        $out += 'act|act:restart|Restart|ESP||ready|builtin:reboot'
        $out += 'act|act:poweroff|Power off|ESP||ready|builtin:halt'
        $out += 'act|act:firmware|Firmware settings (BIOS)|ESP||ready|builtin:fwsetup'
        foreach ($a in Get-ChildItem -LiteralPath "$NS\actions" -Filter '*.cfg' -ErrorAction SilentlyContinue | Sort-Object Name) {
            $n = $a.BaseName; $first = @((Read-Lf $a.FullName) -split "`n")[0]
            $t = if ($first -match '^# *title: *(.*)$') { $Matches[1] } else { $n }
            $out += "act|act:$n|$t|ESP|/EFI/NoStick/actions/$n.cfg|ready|file"
        }
    }
    $inst = if ($NS) { Get-Installed } else { @{} }
    foreach ($v in Get-CimInstance Win32_Volume -Filter "FileSystem='NTFS' AND DriveType=3" | Where-Object { $_.DriveLetter } | Sort-Object DriveLetter) {
        $root = $v.DriveLetter + '\'
        $files = @()
        $files += @(Get-ChildItem -LiteralPath "$($root)NoStick" -Filter '*.iso' -File -ErrorAction SilentlyContinue | Sort-Object Name)
        foreach ($u in Get-ChildItem -LiteralPath "$($root)Users" -Directory -ErrorAction SilentlyContinue | Sort-Object Name) {
            $files += @(Get-ChildItem -LiteralPath "$($u.FullName)\Downloads" -Filter '*.iso' -File -ErrorAction SilentlyContinue | Sort-Object Name)
        }
        $files += @(Get-ChildItem -LiteralPath "$($root)NoStick" -Filter '*.img' -File -ErrorAction SilentlyContinue | Sort-Object Name)
        $files += @(Get-ChildItem -LiteralPath "$($root)NoStick" -Filter '*.vhdx' -File -ErrorAction SilentlyContinue | Sort-Object Name)
        foreach ($f in $files) {
            $b = $f.Name; $rel = $f.FullName.Substring(2) -replace '\\', '/'
            switch -Regex ($b) {
                '\.vhdx$' { $out += "vhdx|vhdx:$b|$($f.BaseName)|$($v.DriveLetter)|$rel|needs a line made in Windows|"; break }
                '\.iso$' {
                    $k = Get-IsoKind $f.FullName; $state = 'no recipe yet'; $fam = ''
                    if (($k.names -contains 'LIVE') -and $k.label -eq 'NOSTICKOS') { $fam = 'nostick'; $state = 'ready' }
                    elseif ($k.names -contains 'CASPER') { $fam = 'casper'; $state = 'ready' }
                    elseif ($k.names -contains 'LIVE') { $fam = 'debian-live'; $state = 'untested on this kind of drive' }
                    elseif ($k.names -contains 'IMAGES') { $fam = 'fedora'; $state = 'untested on this kind of drive' }
                    $t = $f.BaseName -replace '-desktop-amd64$', '' -replace '-amd64$', '' -replace '_', ' '
                    $out += "iso|iso:$b|$t|$($v.DriveLetter)|$rel|$state|$fam"; break
                }
                '\.img$' {
                    # a Linux disk file: Windows cannot read inside it, so its line is carried over from the installed menu
                    $state = 'not prepared'; $extra = ''; $t = $f.BaseName
                    $old = $inst["img:$b"]
                    if ($old) {
                        $lin = @($old.body | Where-Object { $_ -match '^linux \(vhd,([^)]+)\)/boot/vmlinuz root=UUID=(\S+) .*vhdhost=(\S+)' })[0]
                        if ($lin -and $lin -match '^linux \(vhd,([^)]+)\)/boot/vmlinuz root=UUID=(\S+) .*vhdhost=(\S+)') {
                            $extra = "$($Matches[1]);$($Matches[2]);$($Matches[3]);$($old.title)"; $state = 'ready'; $t = $old.title
                        }
                    }
                    $out += "img|img:$b|$t|$($v.DriveLetter)|$rel|$state|$extra"; break
                }
            }
        }
    }
    $out
}

function Ordered([string[]]$lines) {   # the user's titles and the user's order
    $ord = @{}; $tit = @{}; $n = 0
    foreach ($l in Conf-Lines) {
        if ($l.StartsWith('order=')) { $n++; $ord[$l.Substring(6)] = $n }
        elseif ($l.StartsWith('title=')) { $x = $l.Substring(6); $i = $x.IndexOf('|'); if ($i -gt 0) { $tit[$x.Substring(0, $i)] = $x.Substring($i + 1) } }
    }
    $rows = @(); $nr = 0
    foreach ($l in $lines) {
        $nr++; $f = $l -split '\|', 7
        if ($tit.ContainsKey($f[1])) { $f[2] = $tit[$f[1]] }
        $rows += [pscustomobject]@{ r = $(if ($ord.ContainsKey($f[1])) { $ord[$f[1]] } else { 100000 + $nr }); nr = $nr; line = ($f -join '|') }
    }
    @($rows | Sort-Object r, nr | ForEach-Object { $_.line })
}
function Items { @(Ordered (Scan) | ForEach-Object { $f = $_ -split '\|', 7; [pscustomobject]@{ kind = $f[0]; id = $f[1]; title = $f[2]; dev = $f[3]; where = $f[4]; state = $f[5]; extra = $f[6] } }) }

function Group-Of($it) {
    if ($it.kind -eq 'efi' -or ($it.kind -eq 'win' -and $it.extra -eq '')) { 'top' } elseif ($it.kind -eq 'win') { 'winvhd' }
    elseif ($it.kind -eq 'img') { 'img' } elseif ($it.kind -eq 'iso' -and $it.extra -ne 'nostick') { 'iso' }
    elseif ($it.kind -eq 'iso') { 'admin' } elseif ($it.kind -eq 'act') { 'act' } else { 'none' }
}
function Menu-Path($items, [string]$id) {
    $it = @($items | Where-Object { $_.id -eq $id })[0]; if (-not $it) { return '' }
    switch (Group-Of $it) { 'winvhd' { "sub:winvhd>$id" } 'img' { "sub:img>$id" } 'iso' { "sub:iso>$id" } default { $id } }
}

function Entry($it, [string]$ind, [string]$title) {   # one menu line, exactly as the OS writes it
    $id = $it.id; $w = $it.where
    switch ($it.kind) {
        'act' {
            if ($it.extra -like 'builtin:*') { return "${ind}menuentry `"$title`" --id `"$id`" { $($it.extra.Substring(8)) }" }
            if ($it.extra -eq 'file') {
                $body = @((Read-Lf "$NS\actions\$($id.Substring(4)).cfg") -split "`n")
                if ($body.Count -and $body[0] -match '^# *title:') { $body = @($body | Select-Object -Skip 1) }
                while ($body.Count -and $body[-1] -eq '') { $body = @($body | Select-Object -SkipLast 1) }
                $l = @("${ind}menuentry `"$title`" --id `"$id`" {"); $l += @($body | ForEach-Object { "$ind  $_" }); $l += "$ind}"
                return ($l -join "`n")
            }
            return ''
        }
        { $_ -in 'win', 'efi' } { return (@("${ind}menuentry `"$title`" --id `"$id`" {", "$ind  search --no-floppy --file --set=root $w", "$ind  chainloader $w", "$ind}") -join "`n") }
        'iso' {
            if ($it.extra -eq 'casper') { $k = '(loop)/casper/vmlinuz boot=casper iso-scan/filename=$isofile quiet splash ---'; $i = '(loop)/casper/initrd' }
            elseif ($it.extra -eq 'nostick') { $k = '(loop)/live/vmlinuz boot=live nsiso=$isofile live-media=/dev/loop7 quiet splash loglevel=3 vt.global_cursor_default=0'; $i = '(loop)/live/initrd.img' }
            else { return '' }
            return (@("${ind}menuentry `"$title`" --id `"$id`" {", "$ind  set isofile=$w", "$ind  search --no-floppy --file --set=isodev `$isofile", "$ind  loopback loop (`$isodev)`$isofile", "$ind  linux $k", "$ind  initrd $i", "$ind}") -join "`n")
        }
        'img' {
            $e = $it.extra -split ';'
            return (@("${ind}menuentry `"$title`" --id `"$id`" {", "$ind  insmod ext2", "$ind  set vf=$w", "$ind  search --no-floppy --file --set=vhdhost `$vf", "$ind  loopback vhd (`$vhdhost)`$vf",
                    "$ind  linux (vhd,$($e[0]))/boot/vmlinuz root=UUID=$($e[1]) ro noresume vhdhost=$($e[2]) vhdfile=`$vf", "$ind  initrd (vhd,$($e[0]))/boot/initrd.img", "$ind}") -join "`n")
        }
    }
    ''
}

$Head = @'
# No-Stick menu. Written by nostick-lib from what is on this PC; edit menu.conf beside it, not this file.
set timeout=@T@
set default="@D@"
set menu_color_normal=white/black
set menu_color_highlight=black/light-gray
# "start this at the next restart": a one-time choice left by the app, used once and then cleared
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

'@ -replace "`r", ''

function Menu {
    $items = Items; $hide = Conf 'hide'
    $t = @(Conf 'timeout')[0]; if (-not $t) { $t = '8' }
    $d = @(Conf 'default')[0]; if ($d) { $d = Menu-Path $items $d }; if (-not $d) { $d = '0' }
    $out = ($Head.Replace('@T@', $t).Replace('@D@', $d)) + "`n"
    foreach ($g in @(@('top', '', ''), @('winvhd', 'Windows virtual disks', 'sub:winvhd'), @('img', 'Linux virtual disks', 'sub:img'), @('iso', 'ISOs', 'sub:iso'), @('admin', '', ''), @('act', '', ''))) {
        $ind = if ($g[1]) { '  ' } else { '' }
        $body = @()
        foreach ($it in $items) {
            if ((Group-Of $it) -ne $g[0] -or $it.state -ne 'ready' -or ($hide -contains $it.id)) { continue }
            $e = Entry $it $ind $(if ($g[0] -eq 'admin') { 'No-Stick admin' } else { $it.title })
            if ($e) { $body += $e }
        }
        if (-not $body.Count) { continue }
        if ($g[1]) { $out += "submenu `"$($g[1])  >`" --id `"$($g[2])`" {`n" + ($body -join "`n") + "`n}`n" } else { $out += ($body -join "`n") + "`n" }
    }
    $out
}

function Lines {
    $items = Items; $hide = Conf 'hide'; $d = @(Conf 'default')[0]
    function Emit($g, $lvl) {
        $r = @()
        foreach ($it in $items) {
            if ((Group-Of $it) -ne $g -or $it.state -ne 'ready') { continue }
            $f = ''; if ($hide -contains $it.id) { $f = 'hidden' }; if ($it.id -eq $d) { $f = "$f default" }; if ($it.kind -eq 'act' -and $it.extra -eq 'file') { $f = "$f custom" }
            $r += "$lvl|$($it.id)|$(if ($g -eq 'admin') { 'No-Stick admin' } else { $it.title })|$f"
        }
        $r
    }
    $o = @(); $o += Emit 'top' 0
    foreach ($s in @(@('winvhd', 'Windows virtual disks'), @('img', 'Linux virtual disks'), @('iso', 'ISOs'))) {
        $c = @(Emit $s[0] 1); if ($c.Count) { $o += "0|sub:$($s[0])|$($s[1])  >|submenu"; $o += $c }
    }
    $o += Emit 'admin' 0; $o += Emit 'act' 0
    $o
}

function Set-Conf([string]$what, [string]$v, [string]$v2) {
    Need-Esp
    $l = @(Conf-Lines)
    switch ($what) {
        'hide'    { if ($l -notcontains "hide=$v") { $l += "hide=$v" } }
        'show'    { $l = @($l | Where-Object { $_ -ne "hide=$v" }) }
        'default' { $l = @($l | Where-Object { -not $_.StartsWith('default=') }); if ($v) { $l += "default=$v" } }
        'timeout' { $l = @($l | Where-Object { -not $_.StartsWith('timeout=') }); $l += "timeout=$v" }
        'title'   { $t = $v2 -replace '["|\\$`]', ''; $l = @($l | Where-Object { -not $_.Contains("title=$v|") }); if ($t) { $l += "title=$v|$t" } }
    }
    $text = if ($l.Count) { ($l -join "`n") + "`n" } else { '' }
    Write-Lf "$NS\menu.conf" $text
    [Console]::Out.Write($text)
}

function Env-Block([string]$next) {
    $keep = @()
    if (Test-Path -LiteralPath "$NS\grubenv") { $keep = @((Read-Lf "$NS\grubenv") -split "`n" | Where-Object { $_ -and -not $_.StartsWith('#') -and -not $_.StartsWith('next_entry=') }) }
    if ($next) { $keep += "next_entry=$next" }
    $body = "# GRUB Environment Block`n" + $(if ($keep.Count) { ($keep -join "`n") + "`n" } else { '' })
    if ($body.Length -gt 1024) { Die "The menu's settings block is full." }
    [IO.File]::WriteAllBytes("$NS\grubenv", $Ascii.GetBytes($body + ('#' * (1024 - $body.Length))))
}

function Human([double]$b) {
    if ($b -le 0) { return '' }
    foreach ($u in 'T', 'G', 'M', 'K') { $d = switch ($u) { 'T' { 1TB } 'G' { 1GB } 'M' { 1MB } 'K' { 1KB } }; if ($b -ge $d) { $x = $b / $d; return $(if ($x -ge 10) { '{0:0}{1}' -f $x, $u } else { '{0:0.#}{1}' -f $x, $u }) } }
    "$b"
}

function Parts {     # NAME|SIZE|FORMAT|LABEL|WHAT IS ON IT|USED|FREE|MENU ID
    $items = if ($NS) { Items } else { @() }
    $winId = @($items | Where-Object { $_.kind -eq 'win' -and $_.extra -eq '' } | ForEach-Object { $_.id })[0]
    $sys = $env:SystemDrive
    foreach ($p in Get-Partition | Sort-Object DiskNumber, PartitionNumber) {
        $v = $null; try { $v = $p | Get-Volume -ErrorAction Stop } catch { }
        $name = "disk$($p.DiskNumber)p$($p.PartitionNumber)"; if ($p.DriveLetter) { $name += " ($($p.DriveLetter):)" }
        $fs = if ($v -and $v.FileSystem) { $v.FileSystem.ToLower() } else { 'none' }
        if ($fs -eq 'fat32') { $fs = 'vfat' }
        $label = if ($v) { "$($v.FileSystemLabel)" } else { '' }
        $what = ''; $mid = ''; $used = ''; $free = ''
        if ($v -and $v.Size -gt 0) { $used = Human ($v.Size - $v.SizeRemaining); $free = Human $v.SizeRemaining }
        if ($p.GptType -eq '{c12a7328-f81f-11d2-ba4b-00a0c93ec93b}') { $what = 'Boot partition' }
        elseif ($p.GptType -eq '{e3c9e316-0b5c-4db8-817d-f92df00215ae}') { $what = 'Reserved by Windows'; $fs = 'none' }
        elseif ($p.GptType -eq '{0fc63daf-8483-4772-8e79-3d69d8477de4}') { $what = 'Linux'; if ($fs -eq 'none') { $fs = 'linux' } }
        elseif ($p.GptType -eq '{0657fd6d-a4ab-43c4-84e5-0933c84b4f4f}') { $what = 'Linux swap'; $fs = 'swap' }
        elseif ($p.GptType -eq '{de94bba4-06d1-4d40-a16a-bfd50179d6ac}') { $what = 'Windows recovery' }
        if ($p.DriveLetter) {
            $r = "$($p.DriveLetter):\"
            if (Test-Path -LiteralPath "$($r)Windows\System32") { $what = 'Windows'; if ("$($p.DriveLetter):" -eq $sys) { $mid = "$winId" } }
            if (Test-Path -LiteralPath "$($r)NoStick") { $what = $(if ($what) { "$what, " } else { '' }) + 'No-Stick library' }
        }
        Out "$name|$(Human $p.Size)|$fs|$label|$what|$used|$free|$mid"
    }
}

function Firmware {  # the systems in the firmware's start order, first to last
    $out = bcdedit /enum '{fwbootmgr}'; $ids = @(); $on = $false
    foreach ($l in $out) {
        if ($l -match '^displayorder') { $on = $true } elseif ($l -match '^\S') { $on = $false }
        if ($on -and $l -match '\{[^}]+\}') { $ids += $Matches[0] }
    }
    foreach ($id in $ids) {
        $e = bcdedit /enum $id 2>$null
        $d = ($e | Select-String '^description') -replace '^description\s+', ''
        $hasPath = [bool]($e | Select-String '^path\s')
        if ($d -and $hasPath) { Out "$d" }
    }
}

switch ($Cmd) {
    'scan'     { Ordered (Scan) | ForEach-Object { Out $_ } }
    'menu'     { Need-Esp; [Console]::Out.Write((Menu)) }
    'lines'    { Need-Esp; Lines | ForEach-Object { Out $_ } }
    'conf'     { if ($NS) { [Console]::Out.Write((Read-Lf "$NS\menu.conf")) } }
    'parts'    { Parts }
    'firmware' { Firmware }
    'changed'  { if ($NS -and ((Menu) -ne (Read-Lf "$NS\nostick.cfg"))) { Out 'yes' } }
    { $_ -in 'hide', 'show', 'default', 'timeout' } { Set-Conf $Cmd $A '' }
    'rename'   { Set-Conf 'title' $A $B }
    'next' {
        Need-Esp; $path = ''
        if ($A) { $path = Menu-Path (Items) $A; if (-not $path) { Die 'That item was not found.' } }
        if ((Read-Lf "$NS\nostick.cfg") -notmatch 'next_entry') { Die 'The boot menu on this PC is an older one. Use Install boot menu first.' }
        Env-Block $path
        if ($path) { Out "At the next restart this PC starts: $path" } else { Out 'One-time choice cancelled.' }
    }
    'write' {
        Need-Esp; $new = Menu
        if ($new -notmatch '(?m)^(menuentry|submenu)') { Die 'Nothing to put in the menu; left as it was.' }
        if ((($new -split '\{').Count) -ne (($new -split '\}').Count)) { Die 'The new menu did not come out whole, so the one on this PC was left as it was.' }
        Copy-Item -LiteralPath "$NS\nostick.cfg" -Destination ("$NS\nostick.cfg.before-" + (Get-Date -Format 'yyyyMMdd-HHmmss')) -Force
        Get-ChildItem -LiteralPath $NS -Filter 'nostick.cfg.before-*' | Sort-Object LastWriteTime -Descending | Select-Object -Skip 5 | Remove-Item -Force
        if (-not (Test-Path -LiteralPath "$NS\grubenv")) { Env-Block '' }
        Write-Lf "$NS\nostick.cfg" $new
        Out "Menu written ($(([regex]::Matches($new, 'menuentry')).Count) lines). The previous one is kept beside it."
    }
    'move' {
        Need-Esp; $items = Items
        $me = @($items | Where-Object { $_.id -eq $A })[0]; if (-not $me) { Die 'That item was not found.' }
        $key = Group-Of $me
        $ids = @($items | Where-Object { (Group-Of $_) -eq $key } | ForEach-Object { $_.id })
        $new = @($ids); $p = [array]::IndexOf($new, $A); $q = if ($B -eq 'up') { $p - 1 } else { $p + 1 }
        if ($q -ge 0 -and $q -lt $new.Count) { $t = $new[$p]; $new[$p] = $new[$q]; $new[$q] = $t }
        $l = @(Conf-Lines | Where-Object { $x = $_; -not ($ids | Where-Object { $x -eq "order=$_" }) })
        $l += @($new | ForEach-Object { "order=$_" })
        Write-Lf "$NS\menu.conf" (($l -join "`n") + "`n")
    }
    'action' {
        Need-Esp
        if ($A -eq 'add') {
            $t = ($B -replace '["|\\$`]', ''); if ($t.Length -gt 60) { $t = $t.Substring(0, 60) }
            if (-not $t -or -not $C) { Die 'An action needs a name and at least one command.' }
            $n = (($t.ToLower() -replace '[^a-z0-9]', '-') -replace '-+', '-').Trim('-'); if (-not $n) { $n = 'action' }
            if ((($C -split '\{').Count) -ne (($C -split '\}').Count)) { Die 'The boot menu would not understand that command, so nothing was added.' }
            New-Item -ItemType Directory -Force "$NS\actions" | Out-Null
            Write-Lf "$NS\actions\$n.cfg" ("# title: $t`n" + ($C -replace "`r", '') + "`n")
            Out "Added: $t"
        } elseif ($A -eq 'remove') {
            $n = $B -replace '^act:', ''
            if (@('restart', 'poweroff', 'firmware', '') -contains $n) { Die 'That one is built in. Hide it instead.' }
            Remove-Item -LiteralPath "$NS\actions\$n.cfg" -Force -ErrorAction SilentlyContinue; Out 'Removed.'
        }
    }
    'original' {
        bcdedit /set '{fwbootmgr}' displayorder '{bootmgr}' /addfirst | Out-Null
        if ($LASTEXITCODE -ne 0) { Die 'The firmware refused the change.' }
        Out "Done. This PC starts Windows directly again. No-Stick is still in the firmware's own boot list and its files are untouched."
    }
    { $_ -in 'app', 'kato', 'os' } { exit 0 }     # the live CD's own settings: nothing to answer on Windows
    default { Out 'usage: nostick-lib scan | lines | menu | write | conf | parts | firmware | changed | hide ID | show ID | default [ID] | timeout SECONDS | rename ID [TITLE] | next [ID]'; exit 2 }
}
