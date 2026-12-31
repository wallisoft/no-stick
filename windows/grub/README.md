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

## Looks and layout

`theme/` holds the theme (background, highlight bar, `theme.txt`). The four fonts are made with
`grub-mkfont` from DejaVu (Sans 16 and 24, Sans Mono 16, Sans Bold 44 limited to plain letters).

Two things the theme needs or the menu drops back to plain text:
- load `efi_gop` only, not `all_video`;
- name the screen font: `set gfxterm_font="DejaVu Sans Mono Regular 16"`.

`export theme` (and `gfxmode`, `gfxterm_font`) so submenus keep the look.

## A direct line for each Windows

Windows' boot manager reads its settings from the folder it is started from. So each Windows gets
`\EFI\NoStick\win-NAME\` holding a copy of `bootmgfw.efi` and a copy of the boot settings
(`bcdedit /export`) cut down to that one Windows with no countdown. Picking its line goes straight in.
The copies are snapshots: refresh them after a Windows update replaces the boot manager, or when a
Windows disk is added or removed.
