@echo off
rem No-Stick: start the app as administrator (it reads and writes the boot partition).
powershell -NoProfile -WindowStyle Hidden -Command "Start-Process -FilePath '%~dp0vml\vml.exe' -ArgumentList '\"%~dp0app\no-stick.vml\"' -WorkingDirectory '%~dp0app' -Verb RunAs"
