# DesktopIconKeeper

[![Made with Delphi](https://img.shields.io/badge/Made%20with-Delphi-EE1F35?logo=delphi&logoColor=white)](https://www.embarcadero.com/products/delphi)
[![Built with Claude Code](https://img.shields.io/badge/Built%20with-Claude%20Code-D97757?logo=claude&logoColor=white)](https://claude.com/claude-code)
[![Platform: Windows](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011%20x64-0078D6?logo=windows&logoColor=white)](docs/installatie.md)
[![Release](https://img.shields.io/github/v/release/mvanrijnen/DesktopIconKeeper)](https://github.com/mvanrijnen/DesktopIconKeeper/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/mvanrijnen/DesktopIconKeeper/total)](https://github.com/mvanrijnen/DesktopIconKeeper/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

**Je bureaublad-iconen blijven staan waar jij ze neerzette.** Ook na een RDP-sessie met een andere
resolutie, docken of loskoppelen van een laptop, een extra monitor of een DPI-wijziging.

Windows schuift bureaublad-iconen door elkaar zodra de schermconfiguratie verandert, en zet ze niet
terug als de oude configuratie terugkomt. DesktopIconKeeper is een kleine tray-applicatie die per
schermconfiguratie de posities van alle iconen onthoudt en ze automatisch terugzet zodra die
configuratie terugkomt.

## Wat het doet

- **Onthoudt per schermconfiguratie** (welke monitoren, hun resolutie, positie, DPI en welke de
  primaire is) waar elk icoon staat, en houdt dat bij terwijl je iconen verplaatst.
- **Zet automatisch terug** zodra een bekende configuratie terugkomt, controleert het resultaat en
  probeert het zo nodig opnieuw.
- **Legt nooit een tussenstand vast:** tijdens een wissel, een vergrendelde of losgekoppelde sessie
  wordt niets opgeslagen.
- **Handmatig** opslaan, herstellen, een opgeslagen indeling terugzetten of verwijderen, of het
  bewaken even uitzetten, via het tray-menu.
- **Licht:** één exe, geen .NET of andere runtimes, geen beheerdersrechten nodig. Gegevens staan als
  leesbare JSON in `%APPDATA%\DesktopIconKeeper`.

## Installeren

Download de nieuwste versie van de [releases-pagina](https://github.com/mvanrijnen/DesktopIconKeeper/releases):

| Bestand | Wanneer |
|---|---|
| `DesktopIconKeeper-<versie>-setup.exe` | **Aanbevolen.** Installeert voor jou (of voor alle gebruikers) en zet desgewenst "Starten met Windows" aan. |
| `DesktopIconKeeper-<versie>-win64.msi` | Voor alle gebruikers, ook voor uitrol met Intune of GPO. |
| `DesktopIconKeeper-<versie>-win64-portable.zip` | Zonder installatie: uitpakken en starten. |

Meer, zoals stil installeren en bijwerken: [docs/installatie.md](docs/installatie.md).

## Snel aan de slag

1. Start DesktopIconKeeper. Er verschijnt een icoon in het systeemvak (naast de klok).
2. Klik er met de rechtermuisknop op en zet **Starten met Windows** aan (de setup.exe doet dat al).
3. Zet je iconen neer zoals je ze wilt hebben. De tool legt de indeling binnen een paar seconden vast.
4. Doe hetzelfde in elke andere configuratie die je gebruikt (bijvoorbeeld via RDP of gedockt).

Vanaf nu zet hij de iconen vanzelf terug bij elke wissel.

## Documentatie

| Onderwerp | |
|---|---|
| [Installatie](docs/installatie.md) | de drie varianten, stil installeren, bijwerken, verwijderen, versienummers |
| [Gebruik](docs/gebruik.md) | het tray-menu en de instellingen |
| [Hoe het werkt](docs/werking.md) | detectie, opslaan en herstellen; de bestanden in `%APPDATA%` |
| [Bekende beperkingen](docs/beperkingen.md) | automatisch schikken, raster, DPI, Explorer-herstart en meer |
| [Ontwikkeling](docs/ontwikkeling.md) | bouwen, versienummers, release maken, units |

## Feedback

Een fout gevonden of een idee? Open een [issue](https://github.com/mvanrijnen/DesktopIconKeeper/issues)
(zet bij een fout **Logbestand bijhouden** aan en voeg het log toe), of start een
[discussie](https://github.com/mvanrijnen/DesktopIconKeeper/discussions).

## Licentie

[MIT](LICENSE) © 2026 Maurits van Rijnen
