# No-Stick OS (experiment, parked 31 Dec)

A minimal Debian live image that starts straight into a full-screen No-Stick page. It boots from an
image file on a Windows or Linux drive, from No-Stick's own menu. Not part of any release.

Scripts, in order: `build-root.sh`, `add-screen-and-splash.sh`, `add-test-access.sh` (TEST BUILDS ONLY:
it adds an SSH way in for the build machine's key), `build-image.sh`. `nsiso-hook` is the start-up hook
that finds the image file on any drive. `nostick-admin.vml` is the front page.

## Where it got to, on one real PC

Works:
- Starts from a 586 MB image file on the Windows drive; quiet start-up screen with a progress bar.
- The page draws at 1920x1080 and lists every drive and library item on the PC (read-only look).
- Userspace takes 1.7 s. The kernel stage takes 7 s (general-purpose start-up bundle, all drivers).

Does not work yet:
- **Mouse clicks and keyboard do nothing in the page**, although the graphics server lists the devices.
- **The screen went black when the graphics driver took over** and needed the output switching off and
  on by hand. The kernel logged an AMD display timeout at that moment.
- Buttons ignore the colours set in the page (the runtime draws them in its light scheme).
- Three of the four tiles only describe what they will do.
- The existing No-Stick app says it cannot run here, because it looks for a Linux PC's GRUB.

To make it a mouse-driven boot chooser it needs: input fixed, a clean screen handover, the kernel stage
cut down (small start-up bundle, no service manager), and a way to start the chosen system.
