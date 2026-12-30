# runs INSIDE the test Windows: next start goes straight to Windows Boot Manager (skipping Ubuntu's menu), whose default is the usual Windows
Add-Content D:\NoStick\CHANGES.log ("{0}  [test Windows] ABOUT TO: firmware one-shot to Windows Boot Manager, then restart, going home. Self-clearing, nothing to undo." -f (Get-Date -Format s))
bcdedit /set '{fwbootmgr}' bootsequence '{bootmgr}' | Out-Null; "fw one-shot: exit $LASTEXITCODE"
shutdown /r /t 4 /c "No-Stick: going home"
