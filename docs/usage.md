# Usage

DesktopIconKeeper runs as an icon in the notification area (next to the clock). There is no main
window. The icon's tooltip shows when the last layout was saved, or that watching is off.

You do not have to do anything: while it runs, it remembers the layout of every display configuration
and restores it as soon as that configuration returns. So turn on **Start with Windows**.

The user interface is in English or Dutch (setting **Language**). Below, the Dutch name is given in
brackets.

## The menu

Right-click the icon:

| Menu item | What it does |
|---|---|
| **Save now (current configuration)** (Nu opslaan) | Saves the current layout at once, without waiting for the timer. |
| **Restore now (current configuration)** (Nu herstellen) | Restores the saved layout of the current configuration. Useful if icons moved anyway. |
| **Saved layouts** (Opgeslagen indelingen) | Per saved configuration (with a description of the monitors): **Restore**, **Restore previous version** (Vorige versie herstellen; only when there is one, see [How it works](how-it-works.md#previous-version)) or **Delete**. The layout that applies now is checked. |
| **Watch automatically** (Automatisch bewaken) | Checked (default): the tool saves and restores by itself. Click it to clear the check mark; then nothing is saved or restored, also after a restart of the tool, until you turn it on again. Useful when you rearrange icons and want to keep the old layout. When you turn it on again, the current layout is saved; the old one stays available as **Restore previous version**. |
| **Settings...** (Instellingen...) | Opens the settings window (see below). |
| **Start with Windows** (Starten met Windows) | Starts the tool when you sign in (`HKCU\Software\Microsoft\Windows\CurrentVersion\Run`). |
| **Open log file** (Logbestand openen) | Opens the log in the default text editor (only when logging is on). |
| **Check for updates...** (Controleren op updates...) | Asks GitHub whether a newer version exists and offers to open its download page. See [Update check](#update-check). |
| **Download new version x...** (Nieuwe versie x downloaden...) | Only shown at the top when a newer version was found. Opens its release page. |
| **Exit** (Afsluiten) | Stops the tool. Saved layouts are kept. |

## Settings

| Setting | Default | Range | Meaning |
|---|---|---|---|
| Detection interval (ms) | 2000 | 500–60000 | How often the tool checks the display configuration and reads the positions. |
| Settle delay after a change (ms) | 2000 | 250–60000 | How long the tool waits after a change before it restores; by then Explorer has finished moving icons. |
| Verify delay after a restore (ms) | 1500 | 250–60000 | How long after a restore attempt it checks whether everything is in place. |
| Maximum restore attempts | 2 | 1–10 | How often it tries again if icons are still misplaced after a restore. |
| Shifted display margin (px) | 200 | 0–5000 | A display that was moved by at most this many pixels in Settings > Display (horizontally and vertically, relative to the main display) counts as the same configuration. The icons on that display move along. 0 = exact positions only. |
| Language | System | System, Nederlands, English | The language of the menu, the settings, the notifications and the log. *System* follows the Windows display language: Dutch when that is Dutch, otherwise English. Takes effect at once. |
| New configuration: convert a similar layout | on | | For a configuration without a layout of its own (also not within the margin), convert the layout of the most similar configuration with the same number of displays. See [How it works](how-it-works.md#new-configurations). |
| Theme | System | System, Light, Dark | Light or dark settings window, menu and message boxes. *System* follows the Windows app mode (Settings > Personalization > Colors), also when you change it while the tool runs. Takes effect at once. |
| Show balloon notifications | on | | A notification on a restore, a failed attempt or "Auto arrange". |
| Keep a log file | off | | Writes `DesktopIconKeeper.log` in `%APPDATA%\DesktopIconKeeper\`. Turn this on when you want to report a problem. |
| Check daily for a new version | on | | Asks GitHub once a day whether a newer version exists. See [Update check](#update-check). |

## Update check

Once a day (the first time a minute after the tool starts, and again every day while it keeps
running) the tool asks GitHub which release is the latest. When that is newer than the one you have,
a notification says so once per version; click it to open the release page. The menu then shows
**Download new version x...** until you exit the tool. **Check for updates...** does the same check at
any moment and also tells you when you are up to date.

Nothing is downloaded or installed automatically: you install the new version yourself (see
[Installation](installation.md)). Turn the check off with **Check daily for a new version** in the
settings; **Check for updates...** keeps working. What is sent to GitHub is described in
[How it works](how-it-works.md#update-check).

## Tips

- **After a reinstall or on a new PC** you can take `%APPDATA%\DesktopIconKeeper\layouts.json` along.
  It only works for the same monitor setup.
- **Nothing is restored at startup:** what is on screen then is what you last saw.
  If Explorer moved icons, use **Saved layouts** > **Restore previous version**.
- If something does not work as expected, check the [known limitations](limitations.md) first.
