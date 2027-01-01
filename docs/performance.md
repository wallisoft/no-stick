# How fast is a system in a file?

**Short answer: very similar to a full install.** A system started from a disk file runs on your real hardware,
not in a virtual machine, so the only difference is how it reaches its disk.

## What is the same

The processor, memory, graphics card, Wi-Fi, USB and screens are used directly, exactly as by a system installed
the usual way. Nothing sits in between. This is the difference from a virtual machine, where all of those are
shared or imitated.

## What is a little slower

Every read and write goes through one extra layer: the disk file, and then the filesystem of the drive the file
is on. How much that costs depends on the pairing:

| System in the file | Drive the file is on | What to expect |
|---|---|---|
| Linux | ext4 (a Linux drive) | Closest to a full install |
| Windows 11 | NTFS (a Windows drive) | Close; Microsoft built this in and calls it native boot |
| Linux | NTFS (a Windows drive) | The slowest pairing for heavy writing, because Linux writes through its NTFS driver |

On a fast NVMe drive, everyday use (starting up, opening programs, browsing, building software) is unlikely to
feel different. Work that writes a great deal to disk is where a gap would show.

## Measurements

**Not taken yet.** This page will carry the same disk test run three ways on one PC: its usual Windows, a Windows
from a disk file, and a Linux from a disk file on the Windows drive. Until then, treat "very similar" as our
experience on one test PC, where a Windows 11 from a file starts cold in about six seconds, and not as a
benchmark.

## Limits that are not about speed

- **Windows from a file cannot hibernate**, and the drive holding the file cannot be BitLocker-encrypted.
- **Linux from a file on a Windows drive** needs Windows' hibernation and Fast Startup turned off, or files can
  be damaged.
- **Space:** a disk file takes room on the drive it sits on. Allow about 30 GB for a Linux system and more for
  Windows.

## How much room to set aside

- **A fresh Windows 11 or a fresh Linux uses roughly 15 GB.** The Windows 11 we built for testing came to 14 GB
  before any updates or programs.
- **Reserving about 30 GB is prudent.** That leaves room for updates and the things you install.
- **The file grows with what is in it.** A disk file starts small and grows as the system inside it fills up, up to
  the size you gave it.
- **One thing to know about Windows:** while a Windows in a file is running, it wants room on the drive for its file
  to reach that full size, and it stops with a "not enough space" error at start-up if there is not. So give a
  Windows file a size the drive can really spare.
