<#
No-Stick on Windows: the small console behind the Start menu's "No-Stick" shortcut.
The No-Stick app (library, partitions, the boot menu editor, installing a system into a file) is No-Stick admin,
the live CD. This gets you into it. Download any ISO with your browser first: No-Stick admin finds it in Downloads.
#>
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$ins  = Join-Path $here 'install-nostick.ps1'
$me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$($MyInvocation.MyCommand.Path)`""
    exit
}
try { $Host.UI.RawUI.WindowTitle = 'No-Stick' } catch { }
function Run([string[]]$a) { Write-Host ''; & powershell -NoProfile -ExecutionPolicy Bypass -File $ins @a | Out-Host; Write-Host '' }
while ($true) {
    Write-Host 'No-Stick' -ForegroundColor Cyan
    Write-Host '  1  Restart into No-Stick admin (the app: library, partitions, boot menu, install a system into a file)'
    Write-Host '  2  Status: what is installed and what this PC starts first'
    Write-Host '  3  Fetch or refresh the No-Stick OS live CD (about 870 MB)'
    Write-Host '  4  Try the menu once at the next restart'
    Write-Host '  Q  Close'
    switch ((Read-Host 'Choose').Trim().ToUpper()) {
        '1' { if ((Read-Host 'This restarts the PC now. Save your work first. Go ahead? (y/n)') -match '^[yY]') { Run @('admin') } }
        '2' { Run @('status') }
        '3' { Run @('os') }
        '4' { Run @('trial') }
        'Q' { exit }
    }
}
