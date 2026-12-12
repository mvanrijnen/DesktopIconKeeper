# Gebruik

DesktopIconKeeper draait als icoon in het systeemvak (naast de klok). Er is geen hoofdvenster. De
tooltip van het icoon toont wanneer de laatste indeling is opgeslagen, of dat de tool gepauzeerd is.

Je hoeft niets te doen: zolang hij draait, onthoudt hij de indeling van elke schermconfiguratie en zet
hij die terug zodra de configuratie terugkomt. Zet daarom **Starten met Windows** aan.

## Het menu

Klik met de rechtermuisknop op het icoon:

| Menukeuze | Wat het doet |
|---|---|
| **Nu opslaan (huidige configuratie)** | Legt de huidige indeling direct vast, zonder op de timer te wachten. |
| **Nu herstellen (huidige configuratie)** | Zet de opgeslagen indeling van de huidige configuratie terug. Handig als iconen toch verschoven zijn. |
| **Opgeslagen indelingen** | Per opgeslagen configuratie (met omschrijving van de monitoren): **Herstellen** of **Verwijderen**. |
| **Automatisch bewaken** | Met vinkje (standaard): de tool slaat op en herstelt vanzelf. Klik erop om het vinkje weg te halen; dan wordt er niets opgeslagen of hersteld, ook niet na een herstart van de tool, tot je het weer aanzet. Handig als je iconen gaat herschikken en de oude indeling wilt houden. |
| **Instellingen...** | Opent het instellingenvenster (zie hieronder). |
| **Starten met Windows** | Start de tool bij het aanmelden (`HKCU\Software\Microsoft\Windows\CurrentVersion\Run`). |
| **Logbestand openen** | Opent het log in de standaard-teksteditor (alleen als logging aanstaat). |
| **Afsluiten** | Stopt de tool. Opgeslagen indelingen blijven bewaard. |

## Instellingen

| Instelling | Standaard | Bereik | Betekenis |
|---|---|---|---|
| Detectie-interval (ms) | 2000 | 500–60000 | Hoe vaak de tool de schermconfiguratie controleert en de posities uitleest. |
| Rustperiode na wissel (ms) | 2000 | 250–60000 | Hoe lang de tool na een wissel wacht voordat hij herstelt; Explorer is dan klaar met schuiven. |
| Controle-wachttijd na herstel (ms) | 1500 | 250–60000 | Hoe lang na een herstelpoging hij controleert of alles goed staat. |
| Maximaal aantal herstelpogingen | 2 | 1–10 | Hoe vaak hij het opnieuw probeert als iconen na het herstel nog verkeerd staan. |
| Marge verschoven scherm (px) | 200 | 0–5000 | Een scherm dat in Instellingen > Beeld hooguit zoveel pixels verschoven is (horizontaal en verticaal, tegenover de hoofdmonitor), geldt als dezelfde opstelling. De iconen op dat scherm schuiven mee. 0 = alleen exact dezelfde posities. |
| Balloon-meldingen tonen | aan | | Een melding bij herstel, een mislukte poging of "Automatisch schikken". |
| Logbestand bijhouden | uit | | Schrijft `DesktopIconKeeper.log` in `%APPDATA%\DesktopIconKeeper\`. Zet dit aan als je een probleem wilt melden. |

## Tips

- **Na een herinstallatie of op een nieuwe pc** kun je `%APPDATA%\DesktopIconKeeper\layouts.json`
  meenemen. Die werkt alleen voor precies dezelfde monitoropstelling.
- **Herstel gebeurt niet bij het opstarten:** wat er dan staat, is wat je het laatst zag.
- Werkt iets niet zoals verwacht, kijk dan eerst bij [Bekende beperkingen](beperkingen.md).
