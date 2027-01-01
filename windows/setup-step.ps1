<#
Run by the No-Stick setup program after it has copied the files. It does what the two commands do by hand:
    install-nostick.ps1 os        (only if "Download nostick-os.iso live CD" was ticked)
    install-nostick.ps1 install
Ends with 0 = the menu is installed and will be tried once at the next restart, 2 = the menu was already here,
1 = this PC was refused (the reason is on screen and in C:\NoStick\setup.log); nothing about how it starts was changed.
#>
param([switch]$Os, [string]$From = '')
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$ins  = Join-Path $here 'install-nostick.ps1'
$dir  = Join-Path $env:SystemDrive 'NoStick'
try { $Host.UI.RawUI.WindowTitle = 'No-Stick setup' } catch { }
New-Item -ItemType Directory -Force $dir | Out-Null
try { Start-Transcript -Path (Join-Path $dir 'setup.log') -Append | Out-Null } catch { }
function Step([string[]]$a) { & powershell -NoProfile -ExecutionPolicy Bypass -File $ins @a | Out-Host; $LASTEXITCODE }
$had = Test-Path (Join-Path $dir 'nostick-menu-id.txt')
$rc = 0
if ($Os) {
    Write-Host ''; Write-Host 'Fetching the No-Stick OS live CD (nostick-os.iso, about 700 MB). This can take a few minutes.'
    $a = @('os'); if ($From) { $a += @('-From', $From) }
    if ((Step $a) -ne 0) { Write-Host 'The live CD was not added. You can add it later:  install-nostick.ps1 os' }
}
if ($had) { Write-Host ''; Write-Host "No-Stick's menu is already on this PC. Its files are up to date."; $rc = 2 }
else {
    Write-Host ''
    if ((Step @('install')) -ne 0) { $rc = 1 }
}
try { Stop-Transcript | Out-Null } catch { }
if ($rc -eq 1) { Write-Host ''; Read-Host 'Press Enter to close this window' | Out-Null }
else { Start-Sleep -Seconds 4 }
exit $rc
