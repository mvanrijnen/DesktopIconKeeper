# Usage

DesktopIconKeeper runs as an icon in the notification area (next to the clock). There is no main
window. The icon's tooltip shows when the last layout was saved, or that watching is off.

You do not have to do anything: while it runs, it remembers the layout of every display configuration
and restores it as soon as that configuration returns. So turn on **Starten met Windows** (start with
Windows).

The app's user interface is in Dutch; the English meaning is given in brackets below.

## The menu

Right-click the icon:

| Menu item | What it does |
|---|---|
| **Nu opslaan (huidige configuratie)** (save now) | Saves the current layout at once, without waiting for the timer. |
| **Nu herstellen (huidige configuratie)** (restore now) | Restores the saved layout of the current configuration. Useful if icons moved anyway. |
| **Opgeslagen indelingen** (saved layouts) | Per saved configuration (with a description of the monitors): **Herstellen** (restore) or **Verwijderen** (delete). The layout that applies now is checked. |
| **Automatisch bewaken** (watch automatically) | Checked (default): the tool saves and restores by itself. Click it to clear the check mark; then nothing is saved or restored, also after a restart of the tool, until you turn it on again. Useful when you rearrange icons and want to keep the old layout. |
| **Instellingen...** (settings) | Opens the settings window (see below). |
| **Starten met Windows** (start with Windows) | Starts the tool when you sign in (`HKCU\Software\Microsoft\Windows\CurrentVersion\Run`). |
| **Logbestand openen** (open log file) | Opens the log in the default text editor (only when logging is on). |
| **Afsluiten** (exit) | Stops the tool. Saved layouts are kept. |

## Settings

| Setting | Default | Range | Meaning |
|---|---|---|---|
| Detectie-interval (ms) (detection interval) | 2000 | 500–60000 | How often the tool checks the display configuration and reads the positions. |
| Rustperiode na wissel (ms) (settle delay) | 2000 | 250–60000 | How long the tool waits after a change before it restores; by then Explorer has finished moving icons. |
| Controle-wachttijd na herstel (ms) (verify delay) | 1500 | 250–60000 | How long after a restore attempt it checks whether everything is in place. |
| Maximaal aantal herstelpogingen (max. restore attempts) | 2 | 1–10 | How often it tries again if icons are still misplaced after a restore. |
| Marge verschoven scherm (px) (shifted display margin) | 200 | 0–5000 | A display that was moved by at most this many pixels in Settings > Display (horizontally and vertically, relative to the main display) counts as the same configuration. The icons on that display move along. 0 = exact positions only. |
| Balloon-meldingen tonen (show balloon notifications) | on | | A notification on a restore, a failed attempt or "Auto arrange". |
| Logbestand bijhouden (keep a log file) | off | | Writes `DesktopIconKeeper.log` in `%APPDATA%\DesktopIconKeeper\`. Turn this on when you want to report a problem. |

## Tips

- **After a reinstall or on a new PC** you can take `%APPDATA%\DesktopIconKeeper\layouts.json` along.
  It only works for the same monitor setup.
- **Nothing is restored at startup:** what is on screen then is what you last saw.
- If something does not work as expected, check the [known limitations](limitations.md) first.
