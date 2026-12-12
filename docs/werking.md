# Hoe het werkt

Windows meldt een resolutiewissel pas als Explorer de iconen al verschoven heeft. Daarom ligt er
altijd een actuele snapshot klaar:

1. Een timer (standaard elke 2 s) bepaalt de **configuratiesleutel**: alle actieve monitoren met
   rect, DPI en primair-vlag, bijvoorbeeld `2560x1440@0,0/144P|1920x1080@2560,0/96`.
2. Is de sleutel ongewijzigd, dan leest de tool de posities uit en slaat ze alleen op bij een verschil
   (verplaatst, nieuw of verdwenen icoon). Na het uitlezen bepaalt hij de sleutel opnieuw, zodat een
   tussenstand midden in een wissel nooit wordt vastgelegd.
3. Is de sleutel gewijzigd, dan wordt er **niets** opgeslagen. Na een rustperiode (standaard 2 s) zet
   de tool de snapshot van de nieuwe configuratie terug, als die er is. Na een controle-wachttijd
   (standaard 1,5 s) volgt een controle en zo nodig nog een poging (standaard maximaal 2 pogingen).
   Daarna volgt nog een rustperiode voordat er weer opgeslagen wordt.
4. `WM_DISPLAYCHANGE`, `WM_DPICHANGED`, unlock/reconnect (`WTSRegisterSessionNotification`) en een
   herstart van Explorer (`TaskbarCreated`) starten stap 3 direct. De timer blijft het vangnet.
   Tijdens lock en disconnect wordt niets opgeslagen.

De iconen worden gelezen en gezet via de shell-API (`IShellWindows.FindWindowSW` → `IShellBrowser` →
`IFolderView2`: `Items`/`GetItemPosition`/`SelectAndPositionItems`), niet via de `SysListView32`. De
identiteit van een icoon is zijn parsing name: het volledige pad of de CLSID-string.

## Bestanden

Alles staat per gebruiker in `%APPDATA%\DesktopIconKeeper\`, ook bij de portable versie:

| Bestand | Inhoud |
|---|---|
| `layouts.json` | per configuratiesleutel: `savedUtc`, `description`, `items` (`parsingName`, `displayName`, `x`, `y`) |
| `settings.json` | interval, rustperiode, controle-wachttijd, max. pogingen, balloons, logging, gepauzeerd |
| `DesktopIconKeeper.log` | tekstlog; bij ~1 MB hernoemd naar `DesktopIconKeeper.1.log` |

De JSON-bestanden worden atomair weggeschreven: eerst een `.tmp`-bestand, daarna `MoveFileEx` met
`MOVEFILE_REPLACE_EXISTING`. Tijden in `layouts.json` staan in UTC.

Installeren, bijwerken en verwijderen laten deze map altijd staan. Wil je alles kwijt, verwijder hem
dan zelf.
