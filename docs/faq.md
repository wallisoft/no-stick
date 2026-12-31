# Questions

## Is this a virtual machine?

No. A virtual machine is only used briefly, to run a distro's installer safely. After that the system starts on
your real hardware at full speed, with your real graphics card and Wi-Fi.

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
