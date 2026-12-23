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

## Previous version

Sometimes a stored layout is replaced although it was not restored first: at startup, after turning **Watch
automatically** back on, when "Auto arrange icons" is on, and after a restore that stayed incomplete. If icons have
moved compared to the stored layout, that layout is then kept as the previous version of the configuration. The same
happens when at least half of the stored icons (and at least 3) are gone at once. Ordinary saves, such as after moving an icon
yourself, leave the previous version alone. **Saved layouts** > **Restore previous version** swaps the two
versions, so choosing it again undoes it.

## Shifted displays

If a display is placed slightly differently than when the layout was saved (for example dragged
120 px lower in Settings > Display), the exact key is different. If there is no layout for that exact
key, the tool looks for a layout in which every display has the same resolution, DPI and role (main
display or not) and is shifted by at most the **margin** (200 px by default). That layout is then
used, with the positions converted per display: an icon moves along with its own display. On the next
save the layout is stored under the new key and the old one is removed, so there is one layout per
configuration. With margin 0 only an exact match counts.

## New configurations

If there is no layout for the configuration, also not within the margin (a resolution you have not
used before, such as a new Remote Desktop window size), the tool converts the layout of the **most
similar** saved configuration (setting **New configuration: convert a similar layout**, on by default):

- It must have the same number of displays. The main display pairs with the main display, the others
  in screen order (left to right). Most similar = the smallest relative difference in width, height and
  DPI; on a tie the newest layout wins.
- Per icon and per direction, within its own display: an icon in the left or top third keeps its
  distance to the left or top edge, one in the right or bottom third its distance to that edge, and one
  in the middle moves proportionally. Distances grow or shrink with the DPI. A column of icons along an
  edge stays a column along that edge.
- If two icons land in the same grid cell (the desktop's icon spacing), the second one moves to the
  nearest free cell on its display.

The source layout is kept. The result is saved under the new configuration as soon as it is in place,
so from then on that configuration has its own layout. Explorer may still snap converted icons to its
grid; that counts as done, not as a failed restore. Configurations with a different number of displays
are not converted.

The icons are read and placed through the shell API (`IShellWindows.FindWindowSW` → `IShellBrowser` →
`IFolderView2`: `Items`/`GetItemPosition`/`SelectAndPositionItems`), not through the `SysListView32`.
An icon's identity is its parsing name: the full path or the CLSID string.

## Update check

The update check (`mvr.Win.UpdateCheck` from mvrCommon) runs on a background thread, once a day (setting **Check daily for a new
version**) or from the menu:

1. HTTPS GET `https://github.com/mvanrijnen/DesktopIconKeeper/releases/latest/download/version.json`, a
   small file attached to every release: `{"tag_name":"v<version>","html_url":"<release page>"}`.
   GitHub counts the downloads of release files, so its download count is the number of update checks.
   GitHub redirects this download to its file server; redirects are followed over HTTPS only, and the
   final address must be `github.com` or `*.githubusercontent.com`.
2. If that fails (or a release has no `version.json`): HTTPS GET
   `https://api.github.com/repos/mvanrijnen/DesktopIconKeeper/releases/latest`, without redirects.

The request carries the user agent `DesktopIconKeeper` and nothing else: no ID, no version, no data
about your PC or your layouts. GitHub sees your IP address, as with any web request. The answer may be
at most 1 MB, the tag must be a version number (`v<yyyy.mm.dd.xxx>`), and the only page the tool will open is a release
page of this repository. Nothing is downloaded or run. WinHTTP (with the system proxy) checks the
certificates.

## Files

Everything is stored per user in `%APPDATA%\DesktopIconKeeper\`, also for the portable version:

| File | Contents |
|---|---|
| `layouts.json` | per configuration key: `savedUtc`, `description`, `items` (`parsingName`, `displayName`, `x`, `y`) and, if there is one, the `previous` version (`savedUtc`, `items`) |
| `settings.json` | file `version`, interval, settle delay, verify delay, max. attempts, shifted display margin, converting a similar layout (`scaledRestore`), language, theme, balloons, logging, paused, update check (`checkForUpdates`, `lastUpdateCheck`, `announcedVersion`) |
| `DesktopIconKeeper.log` | text log; renamed to `DesktopIconKeeper.1.log` at ~1 MB |

The JSON files are written atomically: first a `.part` file, then `MoveFileEx` with
`MOVEFILE_REPLACE_EXISTING`. When a save was interrupted between the two steps, the file itself is still the last
complete version and the next start deletes the `.part`. When `layouts.json` cannot be written, the save is
retried on every check while the tool is running.
Times in `layouts.json` are UTC.

Every save of `layouts.json` keeps the previous version as `layouts.json.bak`. If `layouts.json` is invalid at
startup, it is kept as `layouts.json.corrupt` and the layouts are read from the `.bak`. If it cannot be opened (locked by
another program), it is read again and merged right before the next save; as long as that fails nothing is
overwritten. An invalid or locked `settings.json` gives the default settings and is kept as
`settings.json.corrupt` on the next save.

Installing, updating and uninstalling always leave this folder alone. To remove everything, delete it
yourself.
