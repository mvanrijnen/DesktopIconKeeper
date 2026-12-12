# Bekende beperkingen

- **Automatisch schikken.** Staat "Automatisch schikken" aan (rechtsklik op het bureaublad > Beeld),
  dan bepaalt Explorer de volgorde zelf en negeert hij posities. De tool herstelt dan niets en toont
  een balloon-melding. Opslaan gaat wel door.
- **Uitlijnen op raster.** Staat dit aan, dan legt Explorer elk icoon op de dichtstbijzijnde
  rastercel. Binnen dezelfde configuratie is dat geen probleem: de opgeslagen posities lagen al op dat
  raster. Verandert de rastermaat (bijvoorbeeld door een andere iconengrootte), dan kunnen iconen een
  cel verspringen. De controle ziet dat als afwijking en stopt na het maximale aantal pogingen met een
  waarschuwing. De status van het raster staat bij elke herstelpoging in het log.
- **Alleen dezelfde configuratie.** Herstel gebeurt alleen als dezelfde schermen er zijn, met dezelfde
  resolutie, DPI en hoofdmonitor, en elk scherm hooguit de marge (standaard 200 px) verschoven is. Een
  andere DPI, een scherm aan de andere kant of een andere primaire monitor geeft een nieuwe
  configuratie, die begint met de indeling die Explorer op dat moment maakt.
- **Geen herstel bij het opstarten.** Bij het starten (bijvoorbeeld bij het aanmelden) zet de tool
  niets terug: wat er staat is wat de gebruiker het laatst zag. Na een korte rustperiode begint hij
  met bewaken.
- **Explorer-herstart.** Na een herstart kan het bureaublad nog niet volledig geladen zijn als de
  rustperiode voorbij is. Ontbrekende items worden dan overgeslagen; de controle doet zo nodig een
  tweede poging. Een lege view wordt nooit als indeling opgeslagen.
- **Hernoemen of verplaatsen.** De identiteit is de parsing name. Een hernoemd of verplaatst bestand
  is dus een nieuw icoon en blijft staan waar Explorer het neerzet.
- **Wijzigingen terwijl de sessie vergrendeld of losgekoppeld is** worden niet opgeslagen. Bij unlock
  of reconnect volgt altijd een herstelronde voor de configuratie van dat moment.
- **`WM_DPICHANGED`** krijgt een verborgen venster niet voor elke monitor. Een DPI-wijziging wordt dan
  bij de volgende timer-tick opgemerkt (de DPI zit in de sleutel).
- **Indeling van de huidige configuratie verwijderen.** De tool legt de huidige indeling bij de
  volgende tick direct opnieuw vast, tenzij **Automatisch bewaken** uit staat.
- **Roaming.** `%APPDATA%` roamt mee met het gebruikersprofiel. Indelingen van verschillende machines
  komen dus in hetzelfde bestand terecht; ze botsen alleen als de monitoropstelling identiek is.
- **Eén instantie per sessie** (`Local\`-mutex). Elke aangemelde gebruiker, ook via RDP, krijgt zijn
  eigen instantie. De exe heeft geen eigen icoon; het tray-icoon is het bureaublad-icoon uit
  `shell32.dll`.
- **Niet elevated starten.** Een elevated proces krijgt `TaskbarCreated` niet (UIPI), en dan komt het
  tray-icoon na een herstart van Explorer niet terug.
