# Known limitations

- **Auto arrange.** When "Auto arrange icons" is on (right-click the desktop > View), Explorer decides
  the order itself and ignores positions. The tool then restores nothing and shows a balloon
  notification. Saving goes on; the last layout from before stays available as the previous version.
- **Align icons to grid.** When this is on, Explorer puts every icon on the nearest grid cell. Within
  the same configuration that is no problem: the saved positions were already on that grid. If the
  grid size changes (for example through a different icon size), icons can jump one cell. The check
  sees that as a difference and stops after the maximum number of attempts with a warning. The grid
  state is logged with every restore attempt.
- **Same configuration only.** A layout is restored only when the same displays are present, with the
  same resolution, DPI and main display, and every display is shifted by at most the margin (200 px by
  default). A different DPI, a display on the other side or a different main display gives a new
  configuration, which starts with the layout Explorer makes at that moment.
- **No restore at startup.** When the tool starts (for example at sign-in) it restores nothing: what is
  on screen is what the user last saw. After a short settle delay it starts watching. A stored
  layout that differs stays available as the previous version.
- **Explorer restart.** After a restart the desktop may not be fully loaded when the settle delay is
  over. Missing items are skipped; the check tries again if needed. An empty view is never saved as a
  layout.
- **Renaming or moving.** The identity is the parsing name. A renamed or moved file is therefore a new
  icon and stays where Explorer puts it.
- **Changes while the session is locked or disconnected** are not saved. Unlock or reconnect always
  starts a restore round for the configuration at that moment.
- **`WM_DPICHANGED`** does not reach a hidden window for every monitor. A DPI change is then noticed on
  the next timer tick (the DPI is part of the key).
- **Deleting the layout of the current configuration.** The tool saves the current layout again on the
  next tick, unless **Watch automatically** is off.
- **Roaming.** `%APPDATA%` roams with the user profile. Layouts of different machines therefore end up
  in the same file; they only collide when the monitor setup is identical.
- **One instance per session** (`Local\` mutex). Every signed-in user, also over RDP, gets their own
  instance. The exe has no icon of its own; the tray icon is the desktop icon from `shell32.dll`.
- **Do not run elevated.** An elevated process does not receive `TaskbarCreated` (UIPI), and then the
  tray icon does not come back after Explorer restarts.
