# The boot menu

## On a Linux PC

Your existing boot menu gains one entry, **No-Stick**. Everything else lives in No-Stick's own menu behind it,
so your existing entries are never edited. The rebuilt menu is checked before it replaces the old one, and the
old one is kept in `/boot/no-stick`.

## On a Windows PC (preview)

No-Stick's menu is the first thing the PC shows. It lists:

1. Installed systems (Windows, and any Linux on its own partition)
2. Windows disk files
3. Linux disk files
4. ISOs
5. Restart, Power off and Firmware settings

Each Windows has its own line that goes straight to it, without stopping at Windows' own menu on the way.

## Editing it

In the app's **Boot menu** tab, inside the No-Stick OS:

- **Move up / Move down** change the order.
- **Rename** changes what a line says.
- **Hide or show** takes a line out of the menu without deleting anything.
- **Start by default** picks the line that starts when the timer runs out.
- **Auto-boot** sets the timer, or makes the menu wait.
- **Add an action** adds a line of your own that runs boot-menu commands.
- **Repair boot** rebuilds the menu from what is on your drives.

On a Linux desktop the same choices are in the app's sidebar and on each row's right-click menu.

## One-time choices

**Boot at restart** starts a chosen system once. The next start goes back to your usual default.
