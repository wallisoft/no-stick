# No-Stick OS (experiment, parked 31 Dec)

A minimal Debian live image that starts straight into a full-screen No-Stick page. It boots from an
image file on a Windows or Linux drive, from No-Stick's own menu. Not part of any release.

Scripts, in order: `build-root.sh`, `add-screen-and-splash.sh`, `add-test-access.sh` (TEST BUILDS ONLY:
it adds an SSH way in for the build machine's key), `build-image.sh`. `nsiso-hook` is the start-up hook
that finds the image file on any drive. `nostick-admin.vml` is the front page.

## Where it is (31 Dec, evening of a long night)

The OS now starts the No-Stick app itself (`no-stick.vml` 0.9.0), 1360 wide and centred, in about five seconds
after the firmware hands over. Inside the OS the app works through `nostick-lib`:

- **Library tab:** every system, ISO, disk file and partition on the PC, with the old coloured markers.
- **Boot menu tab:** the menu in the boot menu's own colours; move, rename, hide, default, countdown, repair.
- **Actions:** Restart, Power off and Firmware settings come built in; more can be added from the editor.
- **Boot now / Boot at restart:** a one-time choice the menu uses once and clears.
- **Gear:** an SSH switch (random password, shown once, gone at restart), a root shell, Kato still to do.

Proven on the real PC: the menu written by Repair boot, starting a Windows disk from it, the screen,
real mouse and keyboard, dialogs. Emulator only: the one-time choice, defaults inside submenus, actions.
Not built: download, add ISO, new disk, install, back up, restore, delete, rename of library items.

`nostick-admin.vml` is the earlier dark front page, kept for its styling.

## Earlier notes

Works:
- Starts from a 586 MB image file on the Windows drive; quiet start-up screen with a progress bar.
- The page draws at 1920x1080 and lists every drive and library item on the PC (read-only look).
- Userspace takes 1.7 s. The kernel stage takes 7 s (general-purpose start-up bundle, all drivers).

Found and fixed on the real PC (31 Dec, later):
- **"Mouse and keyboard do nothing" was not an input fault.** A kiosk window manager fought the app over
  every dialog (both at 60-80% processor, dialog impossible to close). Without a window manager, dialogs
  open and close and the real mouse and keyboard work.
- **Dark screen after the graphics driver takes over:** `session` now switches each output off and on
  and picks the biggest mode. A workaround, not a cure.
- **Full screen:** the page is sized to the screen at start; the runtime adds a 34-pixel strip of its own.

Does not work yet:
- Buttons ignore the colours set in the page (the runtime draws them in its light scheme).
- Three of the four tiles only describe what they will do.
- The existing No-Stick app says it cannot run here, because it looks for a Linux PC's GRUB, so its
  buttons are switched off.
- The image on the test PC has not been rebuilt with these fixes; they were applied to the running system.

To make it a mouse-driven boot chooser it needs: input fixed, a clean screen handover, the kernel stage
cut down (small start-up bundle, no service manager), and a way to start the chosen system.
