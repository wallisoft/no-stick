# No-Stick's own boot menu on a Windows PC

A standalone GRUB in its own folder on the boot partition (`\EFI\NoStick`), with one firmware entry.
Nothing belonging to Windows is replaced.

Build the loader (on Linux):

    grub-mkstandalone -O x86_64-efi -o grubx64.efi \
      --modules="part_gpt part_msdos fat ntfs search chain configfile loopback iso9660 linux normal echo reboot halt all_video gfxterm" \
      "boot/grub/grub.cfg=embed.cfg"

- `embed.cfg` is built into the loader. It finds `\EFI\NoStick\nostick.cfg`; if that is missing it starts Windows.
- `nostick.example.cfg` is the menu as tested on one PC (Windows, a live Ubuntu ISO on the Windows drive, an installed Ubuntu).

Found the hard way: set `root` to the boot partition before `chainloader`. Handing over with
`chainloader ($dev)/path` while root is the loader's memory disk gives `error: unknown error`,
because Windows' boot manager is not told which partition it came from.

Tested on one PC with Secure Boot off. An unsigned loader will not start with Secure Boot on.
