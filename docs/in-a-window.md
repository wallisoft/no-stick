# A system in a window

Every Linux system in your library can be used two ways: **restart into it**, for full speed on the real hardware,
or **open it in a window** on the desktop you are already using. It is the same disk file either way, so what you
do in the window is there when you restart into it.

Windows can be installed and run in a window too. On a Linux PC that is the only way it runs: see
[Windows](#windows-in-a-window) below.

This is on an installed Linux desktop, in the Library: select a VHD and press **Open in a window**.

## What it is good for

- A quick look, a setting, an update, without leaving what you are doing.
- Trying something in a system before you restart into it.
- Running a system whose kernel is too old for this PC's hardware. In a window the hardware is virtual, so age
  does not matter.

## What to expect

- **Speed.** The processor runs at close to full speed. The screen is drawn in software, so it is fine for
  everyday work and poor for games and video.
- **Memory.** A window takes up to 4 GB of this PC's memory and up to four processor cores while it is open
  (Windows: up to 8 GB).
- **Network.** The system in the window can reach the internet. Other machines cannot reach it.
- **Shutting down.** Shut it down from inside, as you would a real PC.
- **The Windows key** belongs to your desktop, so it does not reach the window. In GNOME, click Activities in the
  top-left corner instead.

## What No-Stick will not do

It refuses to open a VHD that this PC is running from, one that is already open in a window, or one whose disk
is in use by something else. Two systems writing to one disk would wreck it.

## Any installer works

**Install to a VHD** runs an ISO's own installer in a window, into a new disk file. Any ISO that installs on a PC
installs this way, and the result opens in a window, whatever the distro.

Restarting into it is the part that depends on the distro: the system has to be taught to find its disk inside
a file, and each family does that differently (see [recipes](linux.md)). A distro with no recipe still installs
and still runs in a window.

## Windows in a window

Select a Windows ISO in the Library and press **Install to a VHD**. Windows Setup runs in a window, on a virtual
PC made to suit Windows 11: UEFI with Secure Boot, a software TPM, an NVMe disk. Afterwards, **Open in a window**
runs it.

What you need on the Linux PC: QEMU, and the packages `swtpm` and `ovmf` (on Ubuntu or Debian:
`sudo apt install swtpm ovmf`). The disk must be 64 GB or more, because Windows 11 will not install on less.

Three things to know:

1. **Press a key at the start.** The window opens on "Press any key to boot from CD or DVD" for about five
   seconds. Click in the window and press a key. Setup restarts itself a few times after that; when the message
   comes back, leave it alone.
2. **A local account, with no Microsoft account.** On Windows 11 Pro and Enterprise, when Setup asks you to sign
   in, choose **Sign-in options** and then the **domain join** choice. Despite the name, it simply makes an
   ordinary account on that PC, with the name and password you give it.
3. **In a window only, on a Linux drive.** Windows can only be restarted into when its disk file is on a Windows
   (NTFS) drive: its own boot manager opens the file, and NTFS is the only format it reads. On a PC that also has
   Windows, or a small NTFS partition kept for the purpose, that is possible. On an ext4 drive it is not.

Your Windows licence is your own business: No-Stick ships no Windows files. Microsoft's evaluation ISOs run for
90 days.
