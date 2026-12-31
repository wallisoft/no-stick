# No-Stick on Windows 11

**Status: preview, not yet installable by itself.** Everything on this page has been run on a real Windows 11
PC, but it was set up by hand. The installer that does it for you, and the Microsoft Store listing, are still
being built.

## What it does

- **Its own boot menu.** One "No-Stick" entry is added to the PC's firmware, ahead of Windows. It shows a
  themed menu listing your installed systems first, then Windows disk files, Linux disk files and ISOs.
- **A second Windows in one file.** A fresh Windows 11 installed into a `.vhdx` file on your drive and started
  from the menu. On the test PC it starts cold in about six seconds, and the fresh disk file is about 21 GB.
- **Linux from a file on the Windows drive.** Linux Mint has been started from a disk file sitting on the
  ordinary NTFS `C:` drive, used, and shut down, with Windows reporting the drive clean afterwards. That is one
  PC and one session, not a long soak test.
- **The No-Stick OS.** A small system that starts from the menu in a few seconds and opens the No-Stick app,
  for editing the menu without starting Windows or Linux. See [The No-Stick OS](no-stick-os.html).

## What you need

- A PC that starts in UEFI mode with **Secure Boot off**. See [Secure Boot](secure-boot.html) for why, what it
  costs, and where the switch is.
- **Hibernation and Fast Startup off** if Linux will use a disk file on the Windows drive. Windows keeps the
  drive half-open when it hibernates, and writing to it from another system then can damage files.
- BitLocker's recovery key to hand, if the drive is encrypted.

## What it will never do

- **Shrink a Windows drive from Linux.** Make room from inside Windows, with Windows' own tools. Doing it from
  outside can leave BitLocker and Windows' recovery setup broken.
- **Hand out copies of Windows.** No-Stick builds a Windows disk from an ISO you download from Microsoft.

## Getting back

No-Stick's entry sits alongside Windows' own, which is never removed. To go back to starting Windows directly,
put **Windows Boot Manager** first in the firmware's boot order, or run this in an administrator terminal:

    bcdedit /set "{fwbootmgr}" displayorder "{bootmgr}" /addfirst
