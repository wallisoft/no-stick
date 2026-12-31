# No-Stick on Windows 11: a second Windows in one file

Status: **works by hand, not yet in the app.** First booted on real hardware on 30 Dec 2026.

A second, disposable Windows 11 lives in a single `.vhdx` file on the normal Windows drive and starts on the real
hardware. No USB stick, no partitioning, nothing installed: only tools that ship with Windows (DISM, diskpart,
bcdedit, the Storage cmdlets). The only thing changed outside the `C:\NoStick` folder is the boot menu.

## The helper

`nostick-win.ps1` (Windows PowerShell 5.1 or later, run as administrator):

| Command | What it does |
|---|---|
| `status [-Vhd FILE]` | What is in the boot menu, and is this PC ready? Reads only. |
| `newvhd -Iso FILE -Vhd FILE [-SizeGB 64]` | Make a virtual disk and copy Windows onto it from an ISO. |
| `hook -Vhd FILE [-Name TEXT]` | Add the disk to the boot menu. The default is not changed. |
| `unhook -Vhd FILE` | Take it out again. The file is left alone. |
| `bootonce -Vhd FILE` | Start it at the next restart only. |

It saves the boot menu before every change (`bcd-before-no-stick`, `bcd-previous`) and reads the menu back after
each one; if the result is not what it expected it takes its entry out again.

## What the first real run taught us

1. **It works, and it is quick.** Once set up, the second Windows felt as fast as the first: nothing is emulated.
2. **First setup restarts itself and looks like a hang.** "Getting devices ready" finished and restarted, and the
   restart went to the usual Windows because that was still the default. Setup had not failed.
3. **Setup with a network connected updates itself.** A 26100 image upgraded a whole build during the welcome
   screens: about 16 GB written and a long wait. The disk went from 15 GB to 32 GB.
4. **The Enterprise evaluation image asks for a work account.** "Sign-in options > Domain join instead" gives a
   local account.
5. **Windows 11's blue boot menu restarts when you pick a non-default entry.** It only appears after the default
   Windows has begun loading. It looks like a crash. The plain text menu does not do this:
   `bcdedit /set {default} bootmenupolicy legacy` (undo: `standard`).
6. **On a PC that also has Linux, GRUB may come first, and the firmware "start this next" one-shot may be ignored.**
   `bcdedit /set {fwbootmgr} bootsequence {bootmgr}` was stored and read back on the test PC, and GRUB still came
   first. Putting Windows Boot Manager first in the firmware order fixed it:
   `bcdedit /set {fwbootmgr} displayorder {bootmgr} /addfirst`. Linux stays installed; it is reached from the
   firmware's boot-device key, or by putting the order back.
7. **A running virtual disk reserves its full size.** A 64 GB disk needs 64 GB free on the drive to start, however
   little is in it.
8. **The second Windows can read and write the real Windows drive** (it appears as D:). Users must be told.
9. **From inside the second Windows, bcdedit shows the entry as `locate=...`, not `vhd=...`.** So "am I running
   from this disk?" must not rely on that. `(Get-Disk | Where-Object IsBoot).BusType` reads `File Backed Virtual`.
10. **A set-up disk is a template.** Copying a 32 GB disk took 33 seconds on an NVMe drive. A new Windows is then a
    copy plus `hook`.

## Unattended round trip (proven)

With Windows Boot Manager first and the text menu, a PC was sent from the usual Windows to the second one and back
with nobody at the keyboard (`roundtrip.sh`, run from another machine over SSH):

- out: `bcdedit /bootsequence {entry}` then restart: answering in 56 seconds, no menu shown;
- home: plain restart, the menu times out into the default: 79 seconds with a 30 second menu.

This is what lets an assistant start a clean operating system on real hardware, run something, and come home.
Only do it on a machine where a failed start costs no more than a walk to the power button.

## Still to build

- **First setup without the hopscotch:** make the new disk the default while it sets itself up, and have a script
  inside it hand the default back when setup ends.
- **An answer file** so setup makes a local account and skips the welcome and update screens.
- **Fix the "running from this disk" check** (finding 9) before trusting `unhook` from inside the second Windows.
- **A generalised template** (Windows' own sysprep step) for templates other people build; each user builds theirs
  from their own ISO, because a ready-made Windows image cannot be shipped.
- **Child disks:** a small disk that stores only changes on top of the template, so "reset" is deleting one file.
- **Shorter menu countdown and clearer entry names.**
- **Wire the helper into the app** (`no-stick-win.vml` is the window for it).

## Best setup for trying operating systems

Restarting the machine you are working on takes your notes and chat with it. Use a second machine, and a hardware
KVM switch so you can see the boot menu of the one being restarted. Once an OS is up,
[Kato](https://kato.vml.onl) and [Gmen](https://gmen.vml.onl) share the keyboard, mouse and windows across both.

## 31 December: No-Stick's own menu, and Linux from a file on the Windows drive

All on one PC (Secure Boot off), each step through a real restart.

- **No-Stick's own boot menu** now comes up first: a standalone GRUB in `\EFI\NoStick` with a theme
  and submenus (installed systems, Windows virtual disks, Linux virtual disks, ISOs, Restart, Power off).
  Details and the two theme pitfalls are in `grub/README.md`.
- **Each Windows has a direct line.** Windows' boot manager reads its settings from the folder it is
  started from, so each Windows gets its own small folder with one choice and no countdown. No second menu.
- **A live Ubuntu ISO** boots straight off the Windows drive.
- **Linux Mint runs from a 15 GB disk file on the Windows drive.** The Debian-family recipe now opens a
  Windows drive as the host (`ntfs3`). One session: desktop reached, a file written, clean restart, and
  Windows then started with no disk check (drive not marked dirty, no NTFS warnings logged).
  That is one short session, not a soak test.
- **The quiet install works.** A Windows built with `newvhd -User` asked no questions on first start and
  handed the default back to the usual Windows by itself.

Rules that came out of it:
- Hibernation and Fast Startup must be off before Linux writes to a Windows drive. The helper should check.
- Never shrink a Windows drive from Linux. Shrink it from Windows.
- 15 GB is too small for a desktop system of either kind; 30 GB is a sensible default.
