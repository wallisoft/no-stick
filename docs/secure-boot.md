# Secure Boot and No-Stick

No-Stick's boot menu on a Windows PC only starts when **Secure Boot is off**. This page says why, what turning it
off costs you, and where the switch is on common PCs.

## Why

Secure Boot makes a PC's firmware refuse any boot program that is not signed by a key it trusts. Out of the box
that means Microsoft's key. Windows' own loader is signed with it, and so are the loaders the big Linux distros
ship. No-Stick's menu is its own build of GRUB and is not signed yet, so with Secure Boot on the firmware skips it
and starts Windows as if No-Stick was not there. Nothing breaks; the menu just never appears.

Getting a loader signed means passing a review run for Microsoft and paying for a code-signing certificate every
year. That is planned, and until it is done this page is the honest answer.

On a Linux PC that already uses GRUB, No-Stick adds itself to the menu you have and Secure Boot can stay on.

## What turning it off costs

- **Windows 11 keeps working.** It needs a PC that *can* do Secure Boot, not one with it switched on.
- **BitLocker may ask for its recovery key at the next start.** If your drive is encrypted, find the key *first*
  (your Microsoft account lists it at account.microsoft.com/devices/recoverykey), or suspend BitLocker before
  changing the setting.
- **Some games will not start.** A few anti-cheat systems insist on Secure Boot. If you play those, this is not
  for that PC yet.
- **You lose one layer of protection** against malware that tries to load before Windows. For most home PCs that
  is a small risk; on a work PC, ask whoever looks after it.
- You can switch it back on at any time. No-Stick's menu stops appearing and everything else is as it was.

## Getting to the setting

From Windows 11, the easy way: **Settings > System > Recovery > Advanced startup > Restart now**, then
**Troubleshoot > Advanced options > UEFI Firmware Settings > Restart**.

Or press the maker's key as the PC powers on:

| Maker | Key at power-on | Where Secure Boot usually is |
|---|---|---|
| Dell | F2 | Boot Configuration (or Secure Boot) > Enable Secure Boot: off |
| HP | Esc, then F10 | Security (or Boot Options) > Secure Boot Configuration > Secure Boot: disable |
| Lenovo ThinkPad | Enter, then F1 | Security > Secure Boot > Disabled |
| Lenovo IdeaPad and others | F2, or the small Novo button | Security > Secure Boot > Disabled |
| ASUS | F2 or Del | Boot > Secure Boot > OS Type: Other OS (or Secure Boot Control: Disabled) |
| Acer | F2 (Del on desktops) | Boot > Secure Boot: Disabled. You may have to set a Supervisor Password under Security first |
| MSI | Del | Settings > Advanced > Windows OS Configuration > Secure Boot: Disabled |
| Gigabyte | Del | Boot (or BIOS) > Secure Boot: Disabled |
| ASRock | F2 or Del | Security > Secure Boot: Disabled |
| Microsoft Surface | hold Volume Up, press Power | Security > Secure Boot > Change configuration > None |
| Samsung | F2 | Boot > Secure Boot: Disabled |
| Mini PCs (Geekom, Beelink, Minisforum, Intel NUC) | Del or F2 | Security or Boot > Secure Boot: Disabled |

Menus differ between models and years, so treat the right-hand column as where to start looking. Save and exit
(usually F10) when you have changed it.

## Checking

In Windows, press Start, type `msinfo32`, and look for **Secure Boot State**. It reads Off when No-Stick's menu can
start. The No-Stick helper checks this for you and says so before it installs anything.
