# Questions

## Is this a virtual machine?

No. A virtual machine is only used briefly, to run a distro's installer safely. After that the system starts on
your real hardware at full speed, with your real graphics card and Wi-Fi.

## How is this different from Ventoy?

Ventoy is an excellent tool for starting ISOs and ready-made disk files, usually from a USB stick, and it has
been tested with far more images than No-Stick has. The two overlap, and they start from opposite ends.

- **Ventoy starts a disk file you built.** For Linux, its own instructions are to install into a virtual disk
  yourself in a virtual machine tool, run its script inside the installed system, run it again after kernel
  updates, and copy the file across with a special name.
- **No-Stick builds it.** It runs the distro's own installer in a throwaway virtual machine (QEMU) that can only
  see the new disk file, prepares the result to start on real hardware, and a hook in the installed system keeps
  that working after kernel updates.
- **No-Stick starts from the PC you have, not a stick.** One entry in your existing boot menu, an app to manage
  the library, and an editor that shows the menu as it will appear.
- **No-Stick can be driven by a script.** See [the API](api.html).

If you want to carry a hundred ISOs in your pocket, use Ventoy. If you want another system installed on this PC
without partitioning it, that is what No-Stick is for.

## Why QEMU and not VirtualBox?

QEMU with KVM is part of Linux itself and can be driven entirely by commands, which is what lets No-Stick run an
install with nobody clicking. No-Stick offers to install it once; you never create a virtual machine yourself.

## What is a VHD?

A virtual disk: one ordinary file that holds a whole installed system. You can copy it, back it up or delete it
like any other file.

## Will it touch my existing systems?

On Linux it adds one entry to your boot menu and edits none of the others. On Windows it adds one firmware
entry beside Windows' own. Installers only ever see the new disk file.

## Why does Secure Boot have to be off on Windows?

No-Stick's menu is not signed yet. See [Secure Boot](secure-boot.html).

## Does it cost anything?

No-Stick is free and its source is on GitHub. It is built with Visualised, whose runtime is a separate product:
free for individuals, but not open source.

## Can I read what it does before I run it?

Yes. The app is readable files in the repository, including the script that runs as root.

## Which Windows versions?

Windows 11 is the one being tested. Windows 10 has not been tried.

## Where do I report a problem?

On the GitHub page, under Issues.
