# How it works

Windows only reports a resolution change after Explorer has already moved the icons. That is why a
current snapshot is always ready:

1. A timer (every 2 s by default) determines the **configuration key**: all active monitors with their
   rectangle, DPI and primary flag, for example `2560x1440@0,0/144P|1920x1080@2560,0/96`.
2. If the key is unchanged, the tool reads the positions and saves them only when something differs
   (an icon moved, added or removed). After reading it determines the key again, so an intermediate
   state in the middle of a change is never saved.
3. If the key changed, **nothing** is saved. After a settle delay (2 s by default) the tool restores
   the snapshot of the new configuration, if there is one. After a verify delay (1.5 s by default) it
   checks the result and, if needed, tries again (at most 2 attempts by default). Then follows another
   settle delay before anything is saved again.
4. `WM_DISPLAYCHANGE`, `WM_DPICHANGED`, unlock/reconnect (`WTSRegisterSessionNotification`) and an
   Explorer restart (`TaskbarCreated`) start step 3 at once. The timer remains the safety net.
   Nothing is saved while the session is locked or disconnected.

## Shifted displays

If a display is placed slightly differently than when the layout was saved (for example dragged
120 px lower in Settings > Display), the exact key is different. If there is no layout for that exact
key, the tool looks for a layout in which every display has the same resolution, DPI and role (main
display or not) and is shifted by at most the **margin** (200 px by default). That layout is then
used, with the positions converted per display: an icon moves along with its own display. On the next
save the layout is stored under the new key and the old one is removed, so there is one layout per
configuration. With margin 0 only an exact match counts.

The icons are read and placed through the shell API (`IShellWindows.FindWindowSW` → `IShellBrowser` →
`IFolderView2`: `Items`/`GetItemPosition`/`SelectAndPositionItems`), not through the `SysListView32`.
An icon's identity is its parsing name: the full path or the CLSID string.

## Files

Everything is stored per user in `%APPDATA%\DesktopIconKeeper\`, also for the portable version:

| File | Contents |
|---|---|
| `layouts.json` | per configuration key: `savedUtc`, `description`, `items` (`parsingName`, `displayName`, `x`, `y`) |
| `settings.json` | interval, settle delay, verify delay, max. attempts, shifted display margin, language, theme, balloons, logging, paused |
| `DesktopIconKeeper.log` | text log; renamed to `DesktopIconKeeper.1.log` at ~1 MB |

The JSON files are written atomically: first a `.tmp` file, then `MoveFileEx` with
`MOVEFILE_REPLACE_EXISTING`. Times in `layouts.json` are UTC.

Installing, updating and uninstalling always leave this folder alone. To remove everything, delete it
yourself.
