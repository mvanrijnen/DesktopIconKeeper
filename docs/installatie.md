# Installatie

Download de nieuwste versie van de [releases-pagina](https://github.com/mvanrijnen/DesktopIconKeeper/releases).
Er zijn drie varianten; ze bevatten dezelfde `DesktopIconKeeper.exe`. Vereist: Windows 10 of 11, 64-bit.

| Bestand | Voor wie |
|---|---|
| `DesktopIconKeeper-<versie>-setup.exe` | **Aanbevolen.** Installeert standaard alleen voor jou, zonder beheerdersrechten, in `%LOCALAPPDATA%\Programs\DesktopIconKeeper`. Op de eerste pagina kun je ook kiezen voor alle gebruikers (Program Files). Zet op verzoek **Starten met Windows** aan. |
| `DesktopIconKeeper-<versie>-win64.msi` | Voor alle gebruikers in `Program Files\DesktopIconKeeper`, ook voor uitrol met Intune, GPO of SCCM. Elke gebruiker zet zelf **Starten met Windows** aan in het tray-menu. |
| `DesktopIconKeeper-<versie>-win64-portable.zip` | Zonder installatie: uitpakken waar je wilt en `DesktopIconKeeper.exe` starten. |

Kies één van de twee installers. Ze installeren niet als de andere al geïnstalleerd is; verwijder die
eerst via **Instellingen > Apps**.

## Stil installeren

```cmd
DesktopIconKeeper-<versie>-setup.exe /VERYSILENT /CURRENTUSER
DesktopIconKeeper-<versie>-setup.exe /VERYSILENT /ALLUSERS
DesktopIconKeeper-<versie>-setup.exe /VERYSILENT /TASKS="autostart"
msiexec /i DesktopIconKeeper-<versie>-win64.msi /qn
```

## Bijwerken

Installeer de nieuwe versie over de oude heen, met hetzelfde type installer. Een draaiende
DesktopIconKeeper wordt daarbij afgesloten. Je opgeslagen indelingen en instellingen blijven staan.
Bij de portable versie: sluit de tool af (tray-menu > **Afsluiten**) en vervang de exe.

## Verwijderen

Via **Instellingen > Apps**. De setup.exe-versie verwijdert ook de waarde voor **Starten met Windows**
van de huidige gebruiker. De map `%APPDATA%\DesktopIconKeeper` met je indelingen blijft staan.

## Versienummers

Versies heten `JJJJ.MM.DD.XXX`: de builddatum en een doorlopend buildnummer dat nooit terug naar nul
gaat, bijvoorbeeld `2026.12.12.001`. De MSI kent maar drie velden en gebruikt `JJ.MM.XXX`
(bijvoorbeeld `26.12.1`); omdat XXX altijd stijgt, is elke nieuwe versie ook voor de MSI hoger.

## Niet als administrator starten

Start de tool niet "als administrator". Een elevated proces krijgt na een herstart van Explorer het
signaal `TaskbarCreated` niet, en dan komt het tray-icoon niet terug.
