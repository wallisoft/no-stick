# The No-Stick OS

A small system whose only job is to start quickly from No-Stick's boot menu and open the No-Stick app. It is the
dependable way to reach the menu editor: it works even when neither Windows nor Linux will start.

**Status: preview.** It has been run on one real PC and in an emulator.

## What it is

- **Debian 13 underneath**, cut down to what the app needs, with No-Stick's own version number on top. The image
  is about 870 MB and runs from memory.
- **No desktop.** It opens straight into the No-Stick app. Two things to do there: fix the boot menu, or open a
  shell (the gear) and run system tools. It is Debian underneath, so `apt` can add a tool you need; whatever you add
  lives in memory and is gone at the next restart.
- **It starts in seconds.** On the test PC the system itself is up in under five seconds from the menu.
- **It changes nothing by itself.** Drives are only read until you ask for a change, and the boot menu file is
  backed up each time it is rewritten. The last five are kept.

## What you can do in it

- **Library:** see the systems, ISOs and disk files it found on your drives.
- **Partitions:** see every partition, with details and a read-only check.
- **Boot menu:** reorder, rename, hide or show lines, choose the default, set the auto-boot timer, add your own
  actions, and repair the menu.
- **Settings (the gear):** remote access, Kato, keyboard layout, a shell, restart and power off.

Downloading distros and installing to disk files are done from the app on Linux for now, not from inside the OS.

## Installing a Linux system into a file

Select a Linux ISO in the Library and press **Install to a VHD**. Give the new disk a name and a size. The
distro's own installer opens in a window; it can only see the new file, never the PC's real drives. Install to
the one disk it shows and choose Restart at the end. The window closes, No-Stick makes the new system able to
start from its file, and it appears in the Library. Press Install boot menu to put it on the menu.

The file is made in the `NoStick` folder of the drive the ISO is on. That can be the Windows drive: if Windows was
hibernated or uses Fast Startup, No-Stick refuses to write to it and says so. Start Windows, choose Restart, and
come back.

**Status:** each half is proven (the installer window opens; a prepared Linux starts from a file on a Windows
drive), in an emulator. A whole install from start to finish on a real PC is still to be tested. Debian, Ubuntu
and Mint are the families with a tested recipe.

## Repair tools

The Partitions tab has a REPAIR group. Select a partition, then:

- **Disk health** reads what the drive reports about its own condition and says whether it is fine, wearing or
  failing. It changes nothing.
- **Repair...** checks a Linux or FAT partition and repairs what is wrong. For a Windows drive it can clear the
  "not shut down properly" mark, and, only if you say so, remove a hibernated session; Windows then checks the
  drive itself. A partition that is in use, including the drive the No-Stick OS is running from, is refused.
- **Rescue files...** copies a folder (Users on Windows, home on Linux) onto another drive, into a new folder
  called rescued-(date). Nothing already on that drive is changed.
- **Reset a password...** is for a PC that is yours or that you have been asked to repair. On Windows it clears
  the password of a local account; a Microsoft account is reset at account.microsoft.com, not here. On Linux it
  sets a new password. The accounts file as it was is kept beside the new one. A BitLocker-encrypted drive
  cannot be opened, so none of this works on one.
- **Reinstall Linux boot...** puts an installed Linux's own boot loader back, using that Linux's own tools.

**Status:** health, repair of a Linux partition, rescue and both kinds of password reset have been run in an
emulator against test drives. Clearing a Windows drive's mark and reinstalling a Linux boot loader have not been
run yet.

## Wi-Fi

A network cable works without setting up. For Wi-Fi, open the gear and choose **Join a network...**: pick the
network by number and type its password. It is not remembered after a restart. The image carries firmware for
the common Intel, MediaTek, Qualcomm Atheros, Broadcom and Realtek adapters.

## On a Linux PC

Put the image in your library (`~/.no-stick/isos/nostick-os.iso`, or **Add an ISO**) and tick it into the boot
menu: it appears as **No-Stick admin**. This has been tested in an emulator from an ext4 drive, not yet on a real
Linux PC. Started that way it shows your partitions and gives you a shell, but it does not yet list a Linux
library kept in `~/.no-stick`; the menu editor for a Linux PC is in the desktop app.

## Versions

The OS has its own version, shown in Settings with the Debian release and kernel. It should change rarely. The
app inside it updates separately: the version number in the footer turns yellow for a small update and red for
a big one, and a click installs it. An updated app is kept on the PC's boot partition, so it is still there at
the next start.

## Remote access

SSH is installed but **off**, with no keys and no password. Turning it on from Settings makes a random password
that is shown once and is gone at the next restart.

Kato (keyboard and mouse sharing) can be set up from Settings. If you ask it to remember, the Kato name and
passphrase are stored on the PC's boot partition in plain text, so that it works at the next start without
typing. Leave that off if other people can get at the PC.
