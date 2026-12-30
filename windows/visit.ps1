# runs in the usual Windows: next start only goes to the test Windows, then everything is as before
$id='{PUT-THE-ENTRY-ID-HERE}'
Add-Content C:\NoStick\CHANGES.log ((Get-Date -Format s) + "  [usual Windows] ABOUT TO: one-time start of $id, then restart. Self-clearing. UNDO before restart: bcdedit /deletevalue '{bootmgr}' bootsequence")
bcdedit /bootsequence $id | Out-Null; "boot-once: exit $LASTEXITCODE"
bcdedit /set '{fwbootmgr}' bootsequence '{bootmgr}' | Out-Null; "fw one-shot: exit $LASTEXITCODE"
shutdown /r /t 4 /c "No-Stick: visiting the test Windows"
