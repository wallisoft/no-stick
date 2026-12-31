# Getting started on Linux

No-Stick runs on Linux PCs that start with the GRUB boot menu: Ubuntu, Mint, Debian and their relatives.

## Install

Paste this into a terminal:

    curl -fsSL https://github.com/wallisoft/no-stick/releases/latest/download/install.sh | bash

It installs into your home folder, adds No-Stick to your app menu and gives you a `no-stick` command. Installing
changes nothing about how your PC starts. That only happens when you ask No-Stick to put something in the boot
menu. Run the same command again to update.

## Add a distro

Press **Download a distro** and pick one, or **Add an ISO** if you already have the file. ISOs are kept in
`~/.no-stick/isos`.

## Install it to a virtual disk

Select the ISO and press **Install to a VHD**. The distro's own installer runs in a quick virtual machine that
can only see the new disk file, never your real drives. When it finishes, No-Stick prepares the disk to start on
real hardware. Allow about 30 GB of free space for each installed system.

## Boot it for real

Each row has a marker: empty means not in the boot menu, orange means in it, green means it is the default.
Click the marker to put a disk in the menu, then restart and choose **No-Stick**.

- **Boot at restart** starts one chosen disk once, then your PC goes back to normal.
- **Boot now** restarts straight into a disk in seconds. Experimental.
- **Try it live** restarts into an ISO's live system without installing. New and lightly tested.

## What works today

| Distro | Status |
|---|---|
| Debian 13 | Installs and boots |
| Linux Mint 22 | Installs and boots; very new PCs need a newer kernel than the ISO ships |
| Ubuntu | Same method as Mint and Debian |
| Fedora 41 | Installs and boots |
| Arch | Experimental |
| Immutable distros (Silverblue, Bazzite and friends) | Not yet |

The disk files need to be on an ext4 partition. Fedora works as an installed system but not yet as the host.
