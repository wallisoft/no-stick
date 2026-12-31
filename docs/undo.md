# Removing No-Stick and getting back

## Linux

In No-Stick, right-click any row and choose **Remove No-Stick from the main boot menu**. Then:

    sudo rm -f /etc/grub.d/40_nostick && sudo rm -rf /boot/no-stick && sudo update-grub
    rm -rf ~/.vml/apps/no-stick ~/.local/bin/no-stick ~/.local/share/applications/no-stick.desktop

Your ISOs and disks stay in `~/.no-stick` until you delete that folder yourself.

## Windows

Windows' own boot entry is never removed, so the way back is always there.

- **From the firmware:** open the boot-order page and put **Windows Boot Manager** first.
- **From Windows:** in an administrator terminal, run

      bcdedit /set "{fwbootmgr}" displayorder "{bootmgr}" /addfirst

- **If the PC will not start anything:** most PCs have a one-time boot key at power-on (F12, F7, F9 or Esc
  depending on the maker). Press it and choose Windows Boot Manager.

No-Stick's files on a Windows PC are in `\EFI\NoStick` on the boot partition and `C:\NoStick` on the drive.
Disk files there are yours; delete them only when you no longer want those systems.

## If a boot-menu edit went wrong

Each time the menu is rewritten the previous one is kept beside it as `nostick.cfg.before-` and the date. The
last five are kept. **Repair boot** rebuilds the menu from scratch.
