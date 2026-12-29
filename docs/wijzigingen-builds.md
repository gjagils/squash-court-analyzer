# Wijzigingen per build

Doorlopend overzicht van wat er sinds de laatste upload is veranderd. Bij elke
nieuwe build schuift het blok "Volgende build" naar beneden onder het
buildnummer, en de releasenotes (`release-notes/`) worden eruit geschreven.

Documentatiereview 6 oktober: [overzicht van recente wijzigingen, branches
en verouderde passages](stand-van-zaken-2026-10-06.md). De nieuwe
SquashLevels-profielknop staat hieronder op de backlog, nog niet in een build.

## 4.0 build 8 (22 november 2026, productiebuild, ingediend bij Apple en Google)

Geen nieuwe functies sinds build 7 behalve: een partij staat bij een teamgenoot in de lijst zodra hij begint ("bezig 7-5"), `WhatsNew.perBuild` uit, `scripts/ios_archive.py` (archief met Firebase-sleutel en controle), schermafbeeldingsscenario `team-match`, toestellentest-route voor 4.0.

## Volgende build (4.2 build 3)

- **Coachen per toestel op Android (29 december 2026, besluiten Gerd-Jan; op de branch
  `claude/coachen-per-toestel`, nog niet op `main`).** Testers op oudere, kleinere Android-toestellen meldden dat
  Coach traag reageert en dat ze het tikken niet bijhouden. Coach kent nu drie niveaus: op een scherm lager dan
  600 dp of met 3 GB werkgeheugen of minder alleen Eenvoudig, met de melding dat Uitgebreid op dit type toestel
  niet beschikbaar is; tussen 600 en 705 dp is Eenvoudig aanbevolen en kan Uitgebreid nog; verder verandert er
  niets. Scheidsrechter, delen en de teamwedstrijd zijn niet aangeraakt; iOS blijft zoals het was. Core
  `DeviceProfile` (tests `DeviceProfileTests`), Android `fillDeviceProfile` en `-PsquashCoachLevel`. **Geschreven in
  een cloudsessie zonder Swift, Xcode of emulator: niet gecompileerd, geen suite gedraaid, op geen toestel
  bekeken.** De grens van 600 dp is geschat. Voorstel, afwijkingen en de commando's om het te controleren:
  `docs/voorstel-coachen-per-toestel.md`.
- **Scorebord in de app bij Wedstrijd volgen (Gerd-Jan, 20 december 2026).** Wie een wedstrijd volgde, had in de
  app alleen de kaart op het vergrendelscherm (op iPhone klein) of moest naar de webpagina. Nu opent een tik op een
  gevolgde wedstrijd in *Wedstrijd volgen* (rij met *Scorebord bekijken*) een scorebord: de punten groot, de games,
  alle gamestanden met de lopende game gemarkeerd, wie serveert, gamebal of matchbal en het laatste punt (als de
  coach dat deelt). Een teamwedstrijd toont de stand in games en E1 tot en met E4 met hun status; de partij die
  bezig is toont ook de punten. Volgen via een live link opent het scorebord meteen, ook als de telefoon het
  vergrendelscherm weigert (Live Activities of meldingen uit). Onderaan: de schakelaar *Op vergrendelscherm* en
  *Stoppen met volgen*; zet je de schakelaar uit, dan staat de wedstrijd na het sluiten niet meer in de lijst.
  Een link naar een wedstrijd die al afgelopen is, opent alleen het scorebord met de eindstand (geen nieuwe kaart
  op het vergrendelscherm). Het scherm blijft aan zolang het scorebord open is en de wedstrijd loopt (`ScreenAwake`, zoals bij coach en scheidsrechter); bij een eindstand en na het verlaten dooft de telefoon weer zoals ingesteld (21 december).
  **Hoe het werkt:** de app haalt de stand elke 2 seconden op met dezelfde `GET /api/live/:id` (team:
  `/api/team/:id`) als de kijkerspagina, na de eindstand elke 15 seconden (`LiveScoreboard` in Core); geen
  pushtoken nodig en de server is niet gewijzigd. Mislukt het ophalen, dan blijft de laatste stand staan met
  *Geen verbinding* en probeert de app het na 4, 8, 16 en daarna elke 30 seconden opnieuw; is de sessie weg (Live
  stoppen), dan *Live delen is gestopt* en stopt het ophalen. Het ophalen loopt zolang het scherm open is; op
  Android pauzeert het niet zelf als de app naar de achtergrond gaat (het systeem bevriest de app dan na korte tijd). Bij een losse wedstrijd staan de
  spelersfoto's in de cirkels als de coach ze deelt (21 december): dezelfde miniaturen als op de kijkerspagina
  (`GET /api/live/:id/photo/1|2`), één keer opgehaald per `photoVersion`, alleen in het geheugen en weg zodra de
  sessie weg is; zonder foto de eerste letter. De rijen van een teamwedstrijd hebben geen foto's. Kijkers in de app tellen niet mee in `viewer-live`/`viewer-team` van de gebruikscijfers: die telt
  alleen de stroom van de webpagina.
  **Ingangen:** iPhone: de rij, de live link, en een tik op de kaart van een gevolgde wedstrijd of teamwedstrijd
  op het vergrendelscherm of in het Dynamic Island (`widgetURL` met de volglink; niet bij de wedstrijd die je zelf
  telt). Ook wie aan de teamwedstrijd meedoet komt met die tik op het scorebord; staat er een coach- of
  scheidsrechterscherm open, dan verschijnt het pas na het sluiten daarvan. Android: de rij en de live link; die link opende tot nu toe geen scherm (alleen een melding
  onderin) en opent nu *Wedstrijd volgen* met het scorebord (`LiveFollow.pendingLink`, de zeven `follow_*`-teksten
  in `strings.xml` zijn weg). Een tik op de Android-melding opent nog gewoon de app.
  Tests: `LiveScoreboardTests` (Core), `LiveScoreAttributesTests` (tiklink). Bekeken op de iPhone-simulator
  (donker en licht, losse en teamwedstrijd, live bijwerken, eindstand) en op de Android-emulator (licht, losse
  wedstrijd via een link met meldingen geweigerd), tegen de test-Worker `squash-live-dev`. Foto's bekeken op beide
  met twee proefplaatjes; scherm-aan op de emulator gemeten (`KEEP_SCREEN_ON` aan op het scorebord, uit na
  teruggaan en bij een eindstand), op iPhone niet meetbaar in de simulator. Niet bekeken: de tik op
  het vergrendelscherm op een echt toestel, en de teamwedstrijd op Android.
  **Bij de build nog doen:** de handleiding op de website (`website/handleiding/iphone.html` en `android.html`,
  alinea "Kun je er niet bij zijn?") noemt het scorebord nog niet.
- **Testersopties met de hand aan (Gerd-Jan, 18 december 2026).** Android kan een build uit de Play-test niet
  onderscheiden van de winkelbuild (zelfde bestand, zelfde installatiebron), dus de testersopties zaten alleen in
  debugbuilds. Nu zet je ze op elke telefoon aan door in Instellingen, Over de app, zeven keer achter elkaar op de
  regel met het versienummer te tikken (*Testersopties staan aan*); nog eens zeven keer zet ze uit en wist ook
  "Doe alsof het wedstrijdavond is". Werkt op iPhone en Android, ook in de winkelversie; dat is onschuldig, want
  de opties werken alleen op die telefoon of in de afgeschermde testcompetitie. Debug- en TestFlight-builds hebben
  ze altijd (`TesterUnlock.builtIn`). Test: `TestLeagueTests`.

## 4.2 build 2 (3 december 2026, naar TestFlight en Play-test)

- **Gebruikscijfers per team (Gerd-Jan, 3 december 2026; alleen de live-Worker, geen app-wijziging).** De
  telling van gestarte teamwedstrijden bewaarde alleen de club (teamnaam zonder nummer). Nu telt de Worker ook
  per dag de volledige naam van het thuisteam, in een eigen tabel `team_days` (dag, soort `team`/`team-only`,
  teamnaam, test, aantal), los van land, regio, taal en platform; de tegenstander niet. `GET /api/stats` geeft
  dit als `teamRows`, `scripts/weekly-stats.py` toont een regel **Teams** onder **Clubs** (clubs tellen nu ook
  `team-only` mee). Oude tellingen zijn niet om te zetten: per team bestaat vanaf de deploy. Privacybeleid nl en
  en bijgewerkt (datum 3 december 2026). Geen releasenote: testers merken er niets van.
- **Testcompetitie voor testers (Gerd-Jan, 3 december 2026).** Een teamavond kon alleen op een echte
  competitieavond worden getest, en echte teamgenoten kregen dan meldingen. Nu staat er bij Zoek je club voor
  testers (`Features.testerTools`, zoek op "test") een *Testcompetitie (alleen voor testers)* met twee nepteams,
  *Test Thuis* en *Test Uit*, met elke dag een wedstrijd om 20:00 (Test Thuis thuis; het nummer van de wedstrijd
  is de dag, `team-match/20261203`, dus elke avond is nieuw). De competitie bestaat alleen in de app
  (`TestLeague.swift`, vaste UUID `7E57C0DE-0000-4000-8000-000000000001`): de app vraagt SBN er niets over. De
  servers behandelen haar als elk ander team, dus teamwedstrijd, meldingen en vergrendelscherm blijven bij
  accounts van die twee teams. De account-Worker laat een account altijd naar een testteam wisselen (zonder de
  daglimiet, en zonder de tijd van de laatste echte wissel te verzetten: van test naar een ander echt team wacht
  nog steeds een dag). Gebruik: iPhone met je account op Test Thuis, een tweede telefoon met een testaccount op
  Test Uit. Let op: de Android-build uit de Play-test heeft geen testersopties; gebruik op Android een lokale
  (debug)build.
- **Doe alsof het wedstrijdavond is (testers).** In Instellingen, Delen en meldingen, *Voor testers*: de app rekent
  alsof de volgende wedstrijd van Mijn team over een half uur begint (`TesterClock`), voor vanzelf aanmaken,
  meedoen, het aanbod van teamwedstrijden en twee pagina's samenvoegen. Het wist ook "al vanzelf aangemaakt".
  Opnieuw tikken zet de echte tijd terug; na vier uur gaat dat vanzelf. Druk hem op beide telefoons. Werkt ook met
  een echt team, maar dan krijgen echte teamgenoten de meldingen.
- Tests: `TestLeagueTests`, een scenario met beide testteams tegen de lokale Workers, een test in de account-Worker.
- **Aanmelden achteraf (Gerd-Jan, 3 december 2026).** Een teamwedstrijd die een telefoon startte vóórdat het
  account af was (of zonder verbinding met de accountserver), werd nooit aangemeld: het team en de tegenstander
  vonden hem niet, en thuis en uit hielden elk een eigen pagina. Nu meldt de app zo'n eigen pagina alsnog aan zodra
  het account een team heeft (`TeamFinding.registerLeftovers`, in beide rondes: Mijn team-kaart en het
  teamwedstrijdenscherm), voor een wedstrijd binnen 36 uur zonder uitslag. Heeft een teamgenoot al een pagina, dan
  doet deze telefoon daar mee en stopt de eigen pagina. Een partij die nog geteld wordt, wacht een ronde. Daarna
  vindt de uitploeg de pagina en voegt de samenvoeging de twee pagina's samen. Tests: `TeamFindingLeftoverTests`.
- **Melding bij een teamwedstrijd zonder account.** Op de statusregel van een eigen teamwedstrijd van het programma
  staat zolang er geen account is: *Alleen via uitnodiging: maak je account af, dan vindt je team hem vanzelf*.

## 4.2 build 1 (2 december 2026, naar TestFlight en Play-test)

- **Eén teamwedstrijd voor beide teams (Gerd-Jan, 2 december 2026).** Sinds 4.1 maakten beide teams op de
  wedstrijdavond elk een eigen teamwedstrijd, waardoor de scheidsupdates van het ene team niet bij het andere
  kwamen. Nu doet `TeamFinding.startToday` mee aan de teamwedstrijd van de tegenstander (met de scheidssleutel)
  als het eigen team er nog geen heeft; een teamwedstrijd van het eigen team gaat voor. Het uitspelende team
  begint een uur later (vanaf 1 uur vóór de aanvang, `autoStartBeforeAway`), zodat het thuisteam meestal
  eerst is. Twee pagina's blijven mogelijk (tegelijk gestart, een 4.1-telefoon aan de andere kant, of met de
  hand aangemaakt via Nieuwe teamwedstrijd of de start van een partij: `makeVisible` kijkt alleen naar het
  eigen team). Tests in `TeamFindingTests` en twee scenario's met beide teams tegen de lokale Workers
  (`scripts/team-scenarios.sh`); nog niet op telefoons geprobeerd.
- **De tegenstander vult alle partijen in (keuze Gerd-Jan, 2 december 2026).** Op die ene pagina mag het meedoende
  team elke partij invullen die het bijhoudt, niet alleen zijn fluitpartijen. Live-Worker: `maySlot` laat de
  scheidssleutel elke partij (en foto's) schrijven zolang de eigenaar de tegenstander niet heeft uitgezet
  (`refereeSlots` []); app: `mayWriteLive` idem. Apps vóór 4.2 schrijven met de scheidssleutel nog alleen hun
  fluitpartijen, dus de server-wijziging verandert voor hen niets. Wie fluit blijft zichtbaar (Tegenstander
  fluit), maar is geen schrijfgrens meer. Teksten bij de tegenstanderkopie aangepast ("Samen met de
  tegenstander", "Eén teampagina met …").
- **Twee pagina's worden vanzelf één (Gerd-Jan, 2 december 2026).** Hebben beide teams toch een eigen pagina
  voor dezelfde wedstrijd, dan stappen de telefoons van het uitspelende team in de ronde van elke minuut over
  naar die van het thuisteam (`TeamFinding.mergeWithOpponent`, `TeamPagesMerge` in de schermen). Wat de
  telefoon had ingevuld gaat mee naar de partijen die op die pagina nog leeg zijn; is een partij op beide
  pagina's ingevuld, dan houdt de telefoon zijn eigen versie en toont de pagina die van het thuisteam. De
  eigen aanmelding bij het team gaat weg, zodat teamgenoten in hun volgende ronde volgen; de oude pagina loopt
  na een dag vanzelf af. Wordt er op die telefoon net een partij geteld, dan wacht het samenvoegen tot de
  volgende ronde. Het vergrendelscherm stapt mee over.
- **Scheids en coach op dezelfde partij** (vraag Gerd-Jan): beide telefoons sturen hun stand naar dezelfde
  partij; de laatste die stuurt staat op de pagina (de server houdt per partij één versie). De coachanalyse
  blijft op de telefoon van de coach. Een regel "de scheids gaat voor" is er nog niet.
- Handleiding (nl/en) bij de 4.2-release bijwerken: Meedoen is niet meer de enige weg naar de wedstrijd van de
  tegenstander.

## 4.1 build 4 (29 november 2026, productiebuild, sinds 29 november in de App Store en Google Play)

Geen nieuwe functies sinds build 3 behalve de testersknop "Teamwedstrijd opnieuw vanzelf aanmaken" (alleen in debug- en
TestFlight-builds). De beveiligingsfix van 29 november (teamsleutel hoogstens eens per dag wisselen, migratie 0009) zit
in de account-Worker en staat los van de app.

## 4.1 build 3 (27 november 2026, geüpload naar TestFlight en de Play-testtracks)

Bevindingen uit de competitieronde van 27 november 2026, op verzoek van Gerd-Jan dezelfde avond gebouwd:

- **Teamwedstrijd van vandaag vanzelf aanmaken (Gerd-Jan, 27 november 2026).** Gerd-Jan verwachtte dat de app op
  de wedstrijddag de wedstrijd uit het programma vanzelf als teamwedstrijd actief zou maken; tot nu toe deed
  de app alleen vanzelf mee als een teamgenoot hem al had aangemaakt (`TeamFinding.joinOwn`). Nu maakt
  `TeamFinding.startToday` hem: van 2 uur vóór tot 3 uur na de aanvang (`autoStartBefore`/`autoStartAfter`),
  zonder uitslag, met account en Mijn team, als deze telefoon nog geen teamwedstrijd voor die wedstrijd
  heeft. Het gaat via `makeVisible`: heeft een teamgenoot er al een, dan doet de telefoon daaraan mee;
  twee telefoons tegelijk vangt `wasThereFirst` op. Alleen voor het team (niet op het clubscherm), en de
  teamstand gaat op het vergrendelscherm (`followJoined`). Hij draait in dezelfde ronde van elke minuut als
  het vanzelf meedoen (beginscherm, `followOffers`) en bij het openen van Competitie (`loadOffers`), na
  `joinOwn`. Eén keer per SBN-wedstrijd (`teamAutoStarted` in de instellingen): wie de teamwedstrijd
  verwijdert, krijgt hem niet terug, en een eigen teamwedstrijd die al op de telefoon stond (ook een die
  alleen voor jezelf is) blijft zoals hij is. Hoe je het merkt: de lopende teamwedstrijd staat op het
  beginscherm en de stand op je vergrendelscherm; een aparte melding is er niet. Tests in
  `TeamFindingTests` (drie nieuwe); niet op een telefoon geprobeerd.
- **Vergrendelscherm: bij pauze de gamestand blijven tonen (Gerd-Jan, 27 november 2026).** Valt het laatste
  punt van een game, dan sprong de teamstand op het vergrendelscherm naar "pauze" en was de stand weg. Nu
  blijft de stand waarmee de game eindigde staan (bijvoorbeeld 9–11) zolang de push die heeft:
  - iOS (`TeamScoreActivityWidget.swift`): bovenaan "pauze" klein boven de punten, in de partijrij "pauze"
    boven de punten (`TeamScoreRowMiddle.pause(String?)`, `pausePoints` in `TeamScoreAttributes.swift`);
  - Android (`TeamScore.kt`, `TeamScoreViews.kt`): bovenaan de punten onder de kop "E3 · pauze", in de
    partijrij de punten in grijs.
  Staat de volgende game al klaar (0–0), dan blijft het "pauze" zoals voorheen. De losse wedstrijd op het
  vergrendelscherm hield de stand al in beeld (alleen een PAUZE-label). Niet op een telefoon bekeken.
- **Voor testers: vanzelf aanmaken opnieuw toestaan (Gerd-Jan, 27 november 2026, na build 3).** Gerd-Jan
  verwijdert teamwedstrijden steeds om te testen. In Instellingen → Delen en meldingen staat onder VOOR TESTERS
  de knop "Teamwedstrijd opnieuw vanzelf aanmaken" (`TeamFinding.clearAutoStarted`). Alleen met
  `Features.testerTools`: iOS debug- en TestFlight-builds (sandbox-ontvangstbewijs), Android debug-builds;
  nooit in de App Store of een Play-build. Nog in geen build.

## 4.1 build 2 (26 november 2026, geüpload naar TestFlight en de Play-testtracks)

- **Nieuw in 4.0 nog één keer voor wie geen team of geen account heeft (Gerd-Jan, 26 november 2026).**
  `WhatsNew.currentVersion` gaat naar 5 (= 4.1), zodat ook wie de carrousel in 4.0 zag hem opnieuw krijgt, nu
  met "Zoek je club". Ingelogd met een gekoppeld team slaat de app hem bij het opstarten over
  (`WhatsNew.alreadySetUp`). De titel blijft "Nieuw in 4.0". Niet op een scherm bekeken.

## 4.1 build 1 (25 november 2026, geüpload naar TestFlight en de Play-testtracks)

- **Eerst je team, dan het account (Minnie via Gerd-Jan, 25 november 2026).** Een nieuwe gebruiker kon bij zijn
  account zichzelf niet kiezen, omdat Mijn team nog niet gekoppeld was; "Zoek je club" zat alleen in de
  rondleiding. De eerste pagina van Nieuw in 4.0 toont nu, zonder gekoppeld team, een kader met drie stappen
  (club en team, account, je eigen naam) en de knop ZOEK JE CLUB. Die opent `SharedTeamLinkSheet` over de
  carrousel: de teamlink wordt bewaard en de spelers meteen opgehaald, zodat Mijn account ze kan aanbieden.
  Mijn account heeft dezelfde knop als er geen team is. Ingelogd met een gekoppeld team slaat de app Nieuw in
  over, alleen bij het opstarten (`WhatsNew.alreadySetUp`). `WhatsNew.currentVersion` blijft 4: wie de
  carrousel al zag, ziet hem niet opnieuw. Op iOS bekeken als nieuwe gebruiker; Android en het kiezen van je
  naam na inloggen niet op een scherm bekeken.
- Gerd-Jan: na de competitieronde van vrijdag 27 november naar productie.

## Eerder klaargezet (zat al in 4.0 build 8)

- **Vergrendelscherm vanzelf bevestigd (Gerd-Jan, 21 november 2026):** de teamstand start op de telefoons vanzelf
  bij *Je team is begonnen*, verstuurd door de live-Worker zelf.
- **Een partij staat bij een teamgenoot in de lijst zodra hij begint.** Tot nu toe pas na de eerste uitgespeelde
  game, terwijl het vergrendelscherm en de webpagina hem al toonden. De app neemt nu van de livepagina ook de
  partij zonder games over (namen, vanaf het inspelen) en de lopende game: `TeamPartij.liveOwnPoints` /
  `liveTheirPoints`, gezet door `TeamPartij.seenLive` in `mergeLive`. De rij toont in zeegroen "bezig 7-5", ook
  achter de games die al binnen zijn; de vraag "welke partij tel je?" en de kaart op het beginscherm (0-0 in
  zeegroen) doen mee. De lopende game zit niet in `games` en telt dus nergens mee. Hij verdwijnt bij een eigen
  bewerking, als de wedstrijd zonder game is weggegooid (de pagina heeft de partij niet meer) en als live stopt.
  Alleen de app; de server is niet gewijzigd. Getest in `TeamLiveTests`; iOS en Android bouwen, niet op een
  scherm bekeken.

## 4.0 build 7 (21 november 2026: geüpload naar TestFlight Squashteam en de Play-testtracks)

- **Opgeleverd op 21 november 2026 vanaf de Mac (uit een worktree):** suites groen (Core met Skip 527 tests, de vier
  scenario's op twee nagebootste telefoons, iOS, Android, live-Worker 105, account-Worker 62, lint). iOS 4.0 (7)
  geüpload, in groep Squashteam, wacht op de bètareview (`--keep-old`); Android versionCode 4000700 op internal,
  alpha en Google Group testers. Website gepubliceerd (testen.html, homepage nl/en, handleidingen nl/en,
  privacyverklaring nl/en met het starttoken). Account-Worker (migratie 0008) en live-Worker staan sinds dezelfde
  dag op productie. `WhatsNew.perBuild` staat nog aan: dit is een testbuild, niet de productiebuild.
  **Op telefoons gezien (Gerd-Jan, A13 en iPhone 16 Pro, debugbuilds van dezelfde dag):** de teamstand start op
  afstand op de iPhone en loopt daarna mee (de start kwam uit een handmatige proef rechtstreeks via APNs).
  **Niet gezien of gedaan:** of de live-Worker de start bij *Je team is begonnen* zelf goed verstuurt; de
  opgeruimde schermen op een scherm bekeken door Claude; nieuwe App Store-schermafbeeldingen en plaatjes in de
  handleiding; de toestellentest (alleen vóór productie).

- **Teamstand vanzelf op je vergrendelscherm en vanzelf meedoen (Gerd-Jan, 21 november 2026).** Na de melding
  *Je team is begonnen* moest een teamgenoot nog de app openen, een minuut wachten en op *Meedoen* tikken, en voor
  de stand op het vergrendelscherm zelf op *Volgen* tikken. Nu:
  - **Vergrendelscherm vanzelf.** Start een teamgenoot een teamwedstrijd, dan zet de live-Worker de teamstand
    meteen op het vergrendelscherm van de teamgenoten met een account, samen met de melding. iPhone: de Live
    Activity start op afstand (push-to-start, iOS 17.2 en hoger; `ActivityKitLiveFollowPresenter.watchTeamStarts`);
    de app laat daarvoor zijn starttoken bij het account achter (`AccountPushToken.start`, migratie 0008 van de
    account-Worker) en meldt, als de kaart er staat, zijn updatetoken aan zoals na *Volgen*. Android: de
    doorlopende teammelding komt met hetzelfde FCM-token (`LiveFollowMessagingService`, event `start`). De kaart
    geeft zelf geen meldingen: de telefoon krijgt die al als teamgenoot, dus niets komt dubbel. Hangt aan
    *Meldingen van je teamwedstrijd* (standaard aan); staan Live-activiteiten (iPhone) of meldingen uit, dan komt
    alleen de gewone melding of niets. Lukt de start op de iPhone niet, dan stuurt de server de gewone melding.
  - **Vanzelf meedoen.** Een live teamwedstrijd van je eigen team komt zonder tik op je telefoon
    (`TeamFinding.joinOwn`, beginscherm en Competitie), één keer per teamwedstrijd. *Meedoen* geldt niet meer voor
    teamgenoten: verwijder je de teamwedstrijd op je telefoon, dan komt hij niet vanzelf terug en wordt hij ook
    niet meer aangeboden (meedoen kan dan nog met de uitnodiging). *Meedoen* blijft alleen voor de wedstrijd die
    de tegenstander bijhoudt. Vanzelf meedoen gebeurt alleen terwijl de app open is of opengaat.
  - **Verwijderen ruimt alles op.** De telefoon die de livepagina startte stopt hem bij *Verwijder* altijd (ook
    na *Live delen*), en de aanmelding bij het team gaat weg als jouw account hem maakte, ook vanaf een telefoon
    die alleen een kopie heeft (nieuwe telefoon, app opnieuw geïnstalleerd; `TeamFinding.forget`).
  - **Meteen zoeken.** Komt de app naar voren of komt *Je team is begonnen* binnen terwijl hij open is, dan zoekt
    het beginscherm direct (was: binnen een minuut).
  - Servers: live-Worker (`followerStart`, `apnsStartPayload`, `pushStart`, `TeamSession.announce`) en
    account-Worker (`start` bij `PUT /me/push`, doorgegeven in `tellTeam`). Getest: live-Worker 105,
    account-Worker 62 (incl. de wedstrijden terug in de wachtrij bij account verwijderen, zie hieronder),
    Core met Skip 518.
  - **Niet op een telefoon gezien:** de start op afstand zelf (iPhone en Android) is alleen met nagebootste
    APNs/FCM getest. Te proberen met twee accounts van één team zodra beide telefoons deze build hebben geopend.
  - **Bij de oplevering bijwerken:** handleiding nl/en (kaart Mijn team: de balk met *Meedoen* is er alleen nog
    voor de tegenstander; meldingen), testen.html, releasenotes. De privacytekst (nl/en) noemt het starttoken al.
  *Releasenote:* Start een teamgenoot een teamwedstrijd, dan staat de teamstand vanzelf op je vergrendelscherm
  en doe je in de app vanzelf mee.
- **Scenariotest teamwedstrijd op twee telefoons (21 november 2026).** `scripts/team-scenarios.sh` speelt een
  teamavond af met twee nagebootste telefoons (elk een eigen account, opslag en instellingen) tegen de account- en
  live-Worker die lokaal draaien: starten, vanzelf meedoen, een partij tellen, app sluiten en hervatten, een
  wedstrijd weggooien, verwijderen bij teamgenoot en bij starter, opnieuw meedoen met de uitnodiging, een
  herinstallatie, en twee teamgenoten die tegelijk starten (`TeamScenarioTests`, vier scenario's). Niet gedekt:
  de schermen en de bezorging van pushmeldingen. Bevinding: op de telefoon van een teamgenoot komt een partij pas
  in de partijenlijst na de eerste uitgespeelde game (`TeamPartij.fromLive`); tot dan staat hij op de livepagina
  en het vergrendelscherm, maar in de app nog als *Nog niet ingevuld*.
- **Hervatten houdt de koppeling met de teamwedstrijd, en meedoen zet Volgen vanzelf aan (Gerd-Jan, 21 november
  2026).** (1) Een partij die deze telefoon aan het tellen is, werd bij het samenvoegen met de livepagina
  vervangen door de kopie van de pagina (`mergeLive`: de partij had nog geen games), waardoor `trackingMatchId`
  verdween; na het sluiten van de app vond *Hervatten* de partij niet meer en ging de stand niet meer naar de
  teampagina. Zo'n partij wordt nu overgeslagen. (2) Wie meedoet aan een lopende teamwedstrijd, langs welke weg
  ook (vanzelf, de uitnodiging, *Meedoen* als tegenstander), krijgt de teamstand op het vergrendelscherm zolang
  *Je teamwedstrijd* aan staat (`LiveFollow.followJoined`), stil, net als na de push. Getest in `TeamLiveTests`
  en `LiveFollowTests`; Core met Skip 523.
- **Android: crash bij een timeroproep van de scheidsrechter opgelost (21 november 2026).** De trilling bij
  *Half-time*, *15 seconden* en *Time* (`.sensoryFeedback` in `RefereeScoring`, sinds 3 november) gooide op
  Android een `SecurityException` omdat `android.permission.VIBRATE` niet in het manifest stond; de app sloot
  dan. Gezien op de A13 om 13:18 tijdens een scheidsrechterwedstrijd. De toestemming staat er nu in (gewone
  toestemming, er wordt niets gevraagd). De code zit sinds 3 november in de app, dus waarschijnlijk ook in de
  Play-versies van daarna; niet nagekeken in een Play-build.
  *Releasenote:* Android: de app sluit niet meer bij een timeroproep van de scheidsrechter.
- **Delen en live opgeruimd (Gerd-Jan, 21 november 2026; schetsen voor en na op het ontwerpcanvas
  "Opruimen delen en live").** Drie schermen:
  - **Scorekop bij Scheidsrechter en Coach:** de grijze LIVE-pil en het losse deelicoon zijn één deelknop
    (`LiveShareButton`). Ernaast staat waar de stand nu heen gaat: `TEAM` (de partij hoort bij een live
    teamwedstrijd) of `LIVE` (kijkers met de link). De knop opent *Delen* met *Live voor kijkers*, *Deel de stand*
    en, terwijl live, de link opnieuw of stoppen.
  - **Teamwedstrijd:** de banner en het blok DELEN (tot veertien onderdelen tegelijk) zijn één statusregel met
    *Delen* (`TeamShareStatusRow`). Het blad (`TeamShareOptionsSheet`) heeft drie rijen, Team, Live en Volgen, en
    onder *Meer* de uitnodiging zonder account met de code, *Tegenstander fluit*, *Vernieuwen* en *Stoppen met
    delen*. Het oude blad *Deel met team* is weg.
  - **Instellingen:** *Live meekijken* heet *Delen en meldingen* (`ShareSettingsSection`, gedeeld door iPhone en
    Android): schakelaars in groepjes met één regel uitleg, *Volg een andere wedstrijd* erin (de losse rij
    *Wedstrijd volgen* is weg) en de lange teksten achter *Uitleg*. De schakelaars blijven oranje.
  Niet op een telefoon bekeken; iOS-tests, Android-build en lint groen. **Bij de oplevering bijwerken:**
  handleiding nl/en (deze drie schermen), testen.html en de schermafbeeldingen.
  *Releasenote:* Delen is overzichtelijker: één deelknop bij het scoren, één blad Delen bij de teamwedstrijd.
- **Badges-tegel opent je eigen badges, en de badgepagina is per categorie ingedeeld (Gerd-Jan, 21 november 2026).**
  Ben je ingelogd en sta je in Spelers (op je accountnaam, anders via je SBN-koppeling), dan opent de tegel
  *Badges* op het beginscherm je eigen badgepagina (`AccountSync.ownPlayer`, zoekt alleen en maakt niets aan);
  anders opent hij *Alle badges* zoals het was. De badgepagina van een speler (`SharedPlayerBadgesView`, iPhone en
  Android) toont de badges nu onder dezelfde koppen als *Alle badges* (In één game, In één wedstrijd, Over al je
  wedstrijden, Competitie, Speciaal), elk met hoeveel er verdiend zijn (2/5), en heeft onderaan een knop
  *Alle badges* naar de uitleg. Niet op een scherm bekeken: alleen gebouwd en getest.
  *Releasenote:* De tegel Badges opent je eigen badges als je bent ingelogd; je badges staan per categorie.
- **Inloggen op een telefoon zonder Mijn team zet het team van het account erop (Gerd-Jan, 21 november 2026).**
  Na inloggen met een bestaand account op een lege Android was de speler gekoppeld maar Mijn team niet: het team
  ging alleen van telefoon naar account (`followOwnTeam`), niet terug. Nu zet `PlayerAccount.adoptTeam` bij het
  laden van het profiel de teamlink uit `teamKey`, één keer per login en alleen als de telefoon nog geen team
  heeft; verwijder je de teamlink daarna, dan blijft hij weg. Getest in `PlayerAccountTests`.
  *Releasenote:* Log je in op een nieuwe telefoon, dan staat je team er meteen.
- **Een verwijderde teamwedstrijd verdwijnt ook bij teamgenoten van het beginscherm (Gerd-Jan, 21 november 2026).**
  Verwijderde de starter zijn teamwedstrijd, dan bleef de kopie waarmee een teamgenoot meedeed tot een dag als
  lopende wedstrijd op diens beginscherm staan (de livepagina was weg, de kopie niet). Nu verwijdert
  `TeamLiveSync.pull` zo'n kopie zodra de pagina weg is, als er op die telefoon niets in is ingevuld of
  overgenomen; een kopie met een partij erin en de wedstrijd van de starter zelf blijven. Na *Verwijder* ververst
  het beginscherm direct (`TeamMatchSupport.noteChange`). Getest in `TeamFindingTests`.
- **Een weggegooide wedstrijd maakt zijn partij weer leeg (Gerd-Jan, 21 november 2026).** Startte je voor een
  partij een wedstrijd en gooide je die weg zonder game, dan bleven de namen in de partij staan en bleef de
  livepagina *inspelen* tonen. Nu onthoudt de partij of de namen met die wedstrijd kwamen
  (`trackingFilledNames`); bij weggooien gaan ze dan weer weg, en de partij gaat van de livepagina
  (`TeamMatchSupport.untrack`). Een opstelling die er al stond, blijft. Getest in `TeamMatchTests`.
- **Account verwijderen zet ingestuurde wedstrijden terug (21 november 2026, alleen server, staat live).**
  Wedstrijden die een ander voor de SBN-speler instuurde, gaan bij het verwijderen van het account terug naar de
  wachtrij van die SBN-speler (`deleteAccount`), zodat een volgend account ze weer krijgt; ze vervallen 90 dagen
  na het insturen. Privacytekst en verwijderpagina (nl/en) zijn aangepast en gepubliceerd.

## 4.0 build 6 (21 november 2026: TestFlight Squashteam, Play internal, alpha, Google Group; website gepubliceerd)

- **Opgeleverd op 21 november 2026 vanaf de Mac (uit een worktree):** suites groen (Core met Skip 514 tests, iOS,
  Android, live-Worker 103, account-Worker 59, website-Worker 5, lint). iOS 4.0 (6) geüpload, in groep Squashteam,
  wacht op de bètareview (`--keep-old`, 3.2 (4) staat in de App Store); Android versionCode 4000600 op internal,
  alpha en Google Group testers. Website gepubliceerd (testen.html, homepage nl/en, handleidingen nl/en,
  privacyverklaring nl/en). Account-Worker en live-Worker staan sinds dezelfde dag op productie.
  **Visueel bekeken:** op de iPhone-simulator (donker) de vraag vooraf, de korte opzet vanaf het beginscherm en
  vanuit Competitie, het partijscherm, *Serveert eerst?* bij Scheidsrechter en *Wie serveert eerst?* bij Coach.
  **Niet gedaan:** de volledige ui-check (licht/donker, Android-emulator, grote tekst), nieuwe App
  Store-schermafbeeldingen en nieuwe plaatjes in de handleiding; een echte melding *Je team is begonnen* en het
  delen bij de start met twee accounts zijn niet op telefoons gezien.

- **Eerste serveerder nog wisselen vlak voor de start (Gerd-Jan, 21 november 2026).** Wie eerst serveert weet je
  vaak pas na het tossen, als de wedstrijd al klaarstaat. Scheidsrechter: zolang er geen rally gespeeld is, staat
  bij de ontvanger de knop *Serveert eerst?*; een tik geeft hem de service (rechtervak, of zijn voorkeursvak).
  Coach: boven *START GAME 1* staat *Wie serveert eerst?* met beide spelers, tot de eerste game gestart is.
  `RefereeMatch.changeFirstServer`, `Match.changeFirstServer`, getest in `FirstServerTests`.
  *Releasenote:* Wie eerst serveert kun je nog wisselen tot de eerste rally.
- **Eén scherm voor een wedstrijd bij een partij, langs elke route (Gerd-Jan, 21 november 2026: "het is complex
  geworden, het begint bij consistentie").** Er waren vier verschillende schermen voor hetzelfde:
  de korte opzet na de vraag vooraf, het blok onder *Meer opties* (lijst teamwedstrijden, knoppen E1–E4, *Wie is
  onze speler?*), de opzet vanuit Competitie → partij → Coach/Scheidsrechter (kale namen met "Team E1" ingevuld en
  nog *Soort wedstrijd* erbij) en de vraag na afloop (eigen partijlijst). Nu:
  - **Eén korte opzet** (`MatchSetupView`, blok TEAMWEDSTRIJD met partij, teamnaam naast SPELER 1 en 2, de
    spelersknoppen van beide teams, wie serveert, Meer opties, Start) langs alle drie de routes: na de vraag
    vooraf, na *Meer opties* → *Koppel aan teamwedstrijd*, en vanuit Competitie (daar zonder *Wijzig*, want de
    partij ligt vast: `teamMatchId`/`teamSlot`).
  - **Eén partijlijst** (`TeamPartijRows`: E1–E4 met namen of *nog leeg*, stand of *wordt geteld*) in de vraag
    vooraf, bij *Koppel aan teamwedstrijd* (met daarboven de teamwedstrijden om uit te kiezen) en in de vraag na
    afloop. Het oude blok onder Meer opties is weg.
  - **Eén stel spelersknoppen** (`TeamNameChips`) op het partijscherm van Competitie en in de korte opzet.
  - ***Wie is onze speler?* wordt alleen nog gevraagd als het echt niet te zien is:** niet meer in de opzet (thuis
    is Speler 1, en anders zegt de naam het), en na afloop alleen als geen van beide namen in de partij of in Mijn
    team staat.
  - Vanuit Competitie staan in de naamvelden geen standaardnamen ("All Inn 8 E1") meer: leeg blijft leeg en de
    teampagina toont dan vanzelf team en positie.
  *Releasenote:* Een wedstrijd voor een partij start je overal op dezelfde manier: kies de partij, tik de spelers
  aan en start.

- **Dezelfde spelerskeuze na de vraag vooraf als onder Competitie (Gerd-Jan, 21 november 2026).** Koos je in de
  vraag vooraf een partij, dan stonden er twee lege naamvelden met *Kies speler*; op het partijscherm van
  Competitie staan de spelers van beide teams als knoppen onder het veld. De korte opzet toont nu dezelfde knoppen
  (`TeamNameChips`, één onderdeel voor beide schermen): onder Speler 1 de spelers van het thuisteam, onder Speler 2
  die van het uitteam. Onze spelers komen uit *In mijn team* en Mijn team (`TeamMatchSupport.rosterNames`), die van
  de tegenstander van SBN (`LeagueOpponentStorage`, een dag bewaard). Een tik vult de naam in en kiest de speler
  uit de spelerslijst als die er staat. De vraag *Wie is onze speler?* is uit de korte opzet: naast SPELER 1 en
  SPELER 2 staat de teamnaam (thuis is Speler 1), en staat onze speler toch in het andere vak, dan ziet de app dat
  aan de naam.
  *Releasenote:* geen (hoort bij de vraag vooraf).

- **Een open wedstrijd die een uur stil ligt is niet meer open (Gerd-Jan, 21 november 2026).** Coach en
  Scheidsrechter vroegen bij een onafgemaakte wedstrijd altijd eerst *Wedstrijd hervatten?*, ook dagen later. Is de
  wedstrijd langer dan een uur niet aangeraakt (`MatchIdle`, de sessie noteert elke opslag), dan gaat hij vanzelf
  als incompleet naar Afgeronde wedstrijden (een lege verdwijnt, zoals bij *Nieuwe wedstrijd*), komt een gekoppelde
  partij van een teamwedstrijd weer vrij, en opent meteen de opzet (met de vraag vooraf als er een teamwedstrijd
  bezig is). Afmaken kan nog met *Uitslag aanvullen*. Binnen het uur blijft de vraag zoals hij was. Een open
  wedstrijd uit een oudere build heeft geen notitie en wordt nog één keer gevraagd.
  *Releasenote:* Een wedstrijd die je een uur niet hebt aangeraakt, staat niet meer in de weg: de app begint meteen
  een nieuwe en bewaart de oude als incompleet.

- **Melding "Je team is begonnen" voor teamgenoten met een account (Gerd-Jan, 21 november 2026).** Wie niet speelt
  kreeg niets zolang de app dicht was. Nu, alleen voor accounts van hetzelfde team:
  - **App** (`TeamStartAlerts`, Core, iOS en Android): is iemand ingelogd, heeft het account een team en staat
    *Meldingen van je teamwedstrijd* aan, dan meldt de telefoon zijn pushtoken bij het account
    (`PUT /api/v1/me/push`: platform, token, taal, installatiecode), bij de start van de app, na inloggen en als het
    token of de instelling verandert; hooguit één keer per dag opnieuw. Om meldingen wordt één keer gevraagd
    (dezelfde vraag als bij meedoen aan een teamwedstrijd, dus niet dubbel). Instelling uit, uitloggen of geen team
    meer: het token gaat weg (`DELETE /api/v1/me/push`).
  - **Account-Worker** (migratie `0007_push_tokens.sql`): bewaart het token per account (hooguit 5 telefoons, weg
    met het account, bij uitloggen en na 60 dagen zonder melding van de app). Maakt iemand een teamwedstrijd
    zichtbaar voor het team (`PUT /me/team/lives`, nieuw voor het team), dan meldt de Worker de telefoons van de
    andere accounts van dat team aan als meldingenvolger bij die teamwedstrijd op de live-Worker (`tellTeam`,
    `LIVE_SERVER`). De account-Worker stuurt zelf geen pushberichten en logt geen tokens of namen.
  - **Live-Worker**: `announce: true` op `POST /api/team/:id/followers` stuurt een nieuwe meldingenvolger één keer
    *Je team is begonnen* / *Your team has started* met de teamnamen (`TeamSession.announce`); de tekst maakt de
    server zelf. Daarna krijgt die telefoon de gewone meldingen (partij begonnen, beslist, uitslag).
  - Instellingen → Live meekijken legt het uit; privacyverklaring nl/en bijgewerkt (nog niet gepubliceerd).
  - Achterwaarts compatibel: oudere builds sturen geen token en merken niets; zonder uitgerolde account-Worker
    krijgt de nieuwe app een 404 en probeert het bij de volgende start opnieuw.
  - **Getest:** Core 511 tests (met Skip), account-Worker 59, live-Worker 103, iOS, Android-unit-tests, lint.
    **Niet getest:** een echte melding op een telefoon (vraagt twee accounts in één team, de uitgerolde
    account-Worker en een build met deze code), en of de account-Worker de live-Worker bereikt (een Worker bereikt
    een andere Worker in dezelfde zone alleen via een eigen domein, niet via een route; na de uitrol te zien in
    het log `team start {"201": n}`).
  - **Uitgerold op 21 november 2026:** de account-Worker op productie (migratie 0007 toegepast, `wrangler deploy`
    vanaf de Mac; `/health` 200, `PUT /api/v1/me/push` zonder login 401) en de live-Worker via CI. Interne build
    4.0 (5.2, met ook de twee punten hierboven) staat op de iPhone 16 Pro van Gerd-Jan (Debug, productieservers, APNs-sandbox).
  - **Nog te doen:** `LIVE_SERVER` voor de testomgeving kiezen (nu alleen productie); website publiceren voor de privacyverklaring; de teksten bij het account en *Account verwijderen*
    nalopen op "wat we bewaren".
  *Releasenote:* Met een account krijg je een melding als iemand van je team een teamwedstrijd start, ook als je
  zelf niet speelt.

- **De vraag vooraf: "welke partij tel je?" (Gerd-Jan, 21 november 2026).** Het opzetscherm van Coach en
  Scheidsrechter had veel keuzes, en *Teamwedstrijd* stond als derde knop bij *Soort wedstrijd*, nooit
  voorgeselecteerd. Nu:
  - **Is er een teamwedstrijd bezig, dan komt eerst de vraag** (`MatchSetupView.teamQuestion`): de teamwedstrijd,
    de vier partijen E1–E4 (met namen, stand of *wordt geteld*) en *Nee, gewone wedstrijd*. Eén tik op een partij
    beantwoordt de vraag en kiest de partij. "Bezig" is wat de teamkaart op het beginscherm toont en nog niet
    beslist is (`TeamMatchSupport.homeMatch`: live, of de laatste 24 uur op deze telefoon gewijzigd), anders de
    wedstrijd van vandaag (opgeslagen of uit het programma van Mijn team): `TeamMatchSupport.startCandidate`.
  - **Met een account zoekt de opzet ook de live teamwedstrijd van een teamgenoot van vandaag** (backlog K1,
    `TeamFinding.matchDayCandidate`, dezelfde zoektocht als de vraag na afloop). Is er op de telefoon niets om naar
    te vragen, dan wacht de opzet daar hooguit 2 seconden op (*Teamwedstrijd zoeken…*); komt het antwoord later,
    dan onderbreekt het de opzet niet meer en vangt de vraag na afloop het op. Zonder account of zonder
    teamwedstrijd verandert er niets en is er geen wachttijd.
  - **Na een partij de korte opzet:** een blok met de teamwedstrijd en *Partij E2 · best of 5* (met *Wijzig* terug
    naar de vraag), de namen uit de partij (thuisspeler als Speler 1) en wie serveert. *Soort wedstrijd* staat er dan
    niet. Wie onze speler is volgt uit de vakken (thuis is Speler 1) en anders uit de naam
    (`TeamMatchSupport.ownIsPlayer1`); de opzet vraagt het niet.
  - **Soort wedstrijd is weer Wedstrijd of Oefenpartij.** Een andere teamwedstrijd (inhaalwedstrijd, volgende
    week) koppel je onder *Meer opties* → *Koppel aan teamwedstrijd*; daar staat het oude blok.
  - **Na *Nee, gewone wedstrijd* komt de vraag na afloop niet nog eens.**
  - De teamwedstrijd wordt bij de start opgeslagen via dezelfde route als de vraag na afloop
    (`TeamMatchSupport.storeForStart`): een teamwedstrijd die al op de telefoon staat wordt niet meer overschreven
    met de kopie die het opzetscherm eerder las.
  - **Met een account wordt een teamwedstrijd uit het programma bij de start gedeeld met het team**
    (`TeamFinding.shareAtStart`, na *Start*, op de achtergrond): bestaat er al een live teamwedstrijd van een
    teamgenoot voor dezelfde SBN-wedstrijd, dan sluit de telefoon daarbij aan, anders maakt hij er een (alleen voor
    het team, niet op het clubscherm) en meldt hem aan (`TeamFinding.makeVisible`, dezelfde route als *Deel met
    mijn team* bij het aanmaken). Zo komen twee teamgenoten die elk een partij starten op één pagina zonder dat
    iemand eerst een teamwedstrijd aanmaakt, en lopen de punten vanaf dat moment live mee
    (`TeamTarget.onLive`). Het blok in de opzet zegt het vooraf: *Bij de start delen we deze teamwedstrijd met je
    team … Alleen teamnamen, voornamen en de stand gaan naar de server.* Niet voor een teamwedstrijd die al op de
    telefoon stond zonder delen (de maker zette *Deel met mijn team* uit), niet voor een met de hand getypte
    teamwedstrijd, en niet zonder account of verbinding: dan blijft hij lokaal, zoals eerst.
  - Geen serverwijziging (bestaande routes), geen schemawijziging. Engelse teksten toegevoegd.
  - **Nog niet geprobeerd:** het delen bij de start en het aansluiten bij een teamgenoot met twee telefoons en
    twee accounts (op de simulator is geen account; in Core getest met een nagebootste server). Android alleen
    gebouwd en de unit-tests gedraaid, niet op de emulator bekeken.
  - **Nog te doen bij de build:** de handleidingen (iPhone en Android, nl/en) noemen *Teamwedstrijd* nog bij *Soort
    wedstrijd*; die passen we aan als de build naar testers gaat.
  *Releasenote:* Loopt er een teamwedstrijd, dan vraagt de app bij Coach en Scheidsrechter meteen welke partij je
  telt. Eén tik en de namen staan er al.

## 4.0 build 5 (18 november 2026: TestFlight Squashteam, Play internal, alpha, Google Group; website gepubliceerd)

- **Opgeleverd op 18 november 2026 vanaf de Mac:** suites groen (Core met Skip 499 tests, iOS, Android, live-Worker 102, account-Worker 55, Node-reserve 16, lint). Visuele controle (ui-check): iOS-scenario's licht en donker, de teamkaart in het Engels met "League ›" op iOS en Android, en het blok DELEN van een lokale, niet-gedeelde teamwedstrijd op Android. Geen live teamwedstrijd op productie aangemaakt, omdat die op het clubscherm van All Inn zou komen; A1 en A2 had Gerd-Jan al op 16 november op telefoons goedgekeurd. Homepage nl/en: het testblok noemt build 5. TestFlight met `--keep-old` (zonder die optie vervalt ook 3.2 (4)). App Store-screenshots niet opnieuw geüpload en storeteksten niet gepubliceerd (dat gebeurt bij de productierelease).

- **Klaar voor 4.0 build 5 en de release (18 november 2026, cloudsessie zonder Mac):** releasenotes
  `release-notes/4.0-5.md` en `android-4.0-5.md`; `website/testen.html` met de onderdelen van build 5 (datum
  bovenaan bij de upload nalopen); handleidingen nl/en bijgewerkt (rij icoonknoppen, foto linksboven, ballonnetje,
  de vraag na afloop met de teamwedstrijd van een teamgenoot, *Nodig teamleden uit* en *Volg op vergrendelscherm* in
  DELEN; Engels kreeg ook Mijn account); badgepagina met de categorie Competitie en overal 39 badges, 18 met treden;
  Trakteer op de homepage zegt "een account is niet verplicht"; Play-listing (nl/en) met het blok over team en
  account, zonder AI Coach en zonder "Geen account nodig"; App Store-teksten Nieuw in 4.0 met de twee punten van
  build 5. Niets gebouwd, geüpload of gepubliceerd: dat gebeurt op de Mac.
- **Engels: "League ›" op de teamkaart** in plaats van "Competition ›"; elders heet Competitie al League.
  *Releasenote:* geen.
- **Google Wachtwoordmanager op Android (14 november 2026):** een tester kreeg in Teamwedstrijd → Partij E2 het blad
  "Je opgeslagen wachtwoord gebruiken?". Tekstvelden doen op Android niet meer mee met automatisch invullen
  (`AutofillGate.kt`, elk venster van de app, ook een blad). Alleen het inlogformulier van Mijn account doet mee: het
  e-mailadres- en wachtwoordveld zeggen wat ze zijn (`.textContentType`, bij Account maken `.newPassword`). Gemeten op
  de emulator met een debug-autofillservice (zie `docs/skip-valkuilen.md`): naamvelden worden niet meer aangeboden,
  de twee inlogvelden wel. **Nog open:** Gerd-Jan probeert het op een echte telefoon met een bij Google bewaard
  wachtwoord (geen blad bij een naamveld; wachtwoord nog aangeboden bij inloggen en bewaard bij Account maken). iOS
  verandert niet.
  *Releasenote:* Android: de wachtwoordmanager biedt je wachtwoord niet meer aan bij een naamveld.
- **Wedstrijden aan de teamwedstrijd van een teamgenoot koppelen (Gerd-Jan, 13 november 2026, na de competitieavond
  tegen Sluipers):** Niels had de teamwedstrijd in 4.0 aangemaakt (zichtbaar voor mijn team), de anderen telden met
  3.2 en kregen hun partij er niet aan. Twee wijzigingen, geen serverwijziging:
  - **Uitnodigen zonder Live delen.** Het blok DELEN van een teamwedstrijd die alleen voor het team zichtbaar is,
    heeft nu *Nodig teamleden uit* en de code om mee te doen (zelfde uitnodiging als op het deelscherm), met de
    regel dat teamgenoten zonder account of met een oudere app zo meedoen. Daarvoor moest je eerst *Live delen*
    aanzetten, en dan stond de wedstrijd ook op het clubscherm.
  - **De vraag na afloop vindt de teamwedstrijd van een teamgenoot.** Na een coach- of scheidsrechterwedstrijd vroeg
    de app alleen naar een teamwedstrijd op de eigen telefoon, of maakte een nieuwe losse uit het programma. Met een
    account vraagt hij nu eerst de account-Worker of het eigen team vandaag al een live teamwedstrijd heeft
    (`TeamFinding.matchDayCandidate`). Zo ja, dan gaat de vraag over die teamwedstrijd ("Een teamgenoot houdt deze
    teamwedstrijd bij…"); een partij kiezen doet mee én koppelt de wedstrijd, *Nee, gewone wedstrijd* doet niet mee
    (`ensureStored` in `TeamMatchSupport`). Heeft de telefoon zelf al een niet-gedeelde teamwedstrijd voor dezelfde
    SBN-wedstrijd, dan neemt die de livepagina over (geen tweede). Zonder account, verbinding of vondst blijft het
    de oude vraag. De wedstrijd wordt nu opgeslagen vóór het zoeken, niet erna. Alleen voor het eigen team, niet
    voor de teamwedstrijd van de tegenstander; nog niet bij het starten van een wedstrijd.
  - Core-tests erbij (`TeamFindingTests`). Gecontroleerd op 13 november 2026: Core met Skip, iOS, Android en Worker
    groen; geprobeerd op twee iOS-simulators met de lokale accountopstelling (A maakt de teamwedstrijd van vandaag
    aan, B telt een losse scheidsrechterwedstrijd en tikt op Sluiten: de vraag komt, E2 kiezen zet de partij op de
    teamwedstrijd van A). *Nodig teamleden uit* is op 16 november 2026 door Gerd-Jan akkoord bevonden (A2 in
    `backlog-2026-11-13.md`); **de vraag na afloop (A3) is nog niet op echte telefoons en niet op Android geprobeerd.**
  - Releasenote (nl): *Houdt een teamgenoot de teamwedstrijd al bij? Na je wedstrijd vraagt de app of hij erbij
    hoort en zet hem op dezelfde pagina. Teamgenoten zonder account nodig je uit vanuit de teamwedstrijd.*
  - Releasenote (en): *Is a teammate already keeping the team match? After your match the app asks whether it
    belongs to it and puts it on the same page. Invite teammates without an account from the team match.*

- **Teamwedstrijd waar je aan meedoet op je vergrendelscherm (Gerd-Jan, 13 november 2026):** wie meedoet aan een
  live teamwedstrijd kreeg alleen de meldingen (T6) en kon hem niet op het vergrendelscherm zetten: de app had er
  geen knop voor, en een teamwedstrijd die alleen zichtbaar is voor het team heeft geen kijkerslink om bij
  *Wedstrijd volgen* te plakken. Het blok DELEN van een live teamwedstrijd heeft nu **Volg op vergrendelscherm**
  (en daarna *Stoppen met volgen*), voor de starter, een teamgenoot en de tegenstander; alleen zolang de
  teamwedstrijd niet compleet is. Het is dezelfde volger als de knop op de teampagina (`LiveFollow`,
  `TeamLockScreenRow` in `SharedTeamLiveViews.swift`). Krijgt de telefoon al de meldingen van die teamwedstrijd
  (`TeamAlertFollow.isRegistered`), dan meldt de app de kaart aan met `alerts: false`, zodat een besliste partij
  niet twee keer meldt. Geen serverwijziging. Core-test erbij (`LiveFollowTests`). Gecontroleerd
  op 13 november 2026: suites groen; op de iOS-simulator wisselt de knop naar *Stoppen met volgen*. Op 16 november 2026
  door Gerd-Jan akkoord bevonden (A1 in `backlog-2026-11-13.md`).
  - Releasenote (nl): *Doe je mee aan een live teamwedstrijd, dan zet je hem met Volg op vergrendelscherm op je
    vergrendelscherm.*
  - Releasenote (en): *Taking part in a live team match? Put it on your lock screen with Follow on lock screen.*

## 4.0 build 4 (11 november 2026: TestFlight Squashteam, Play internal, alpha, Google Group; website gepubliceerd)

- **Eigen accountmails (Gerd-Jan, 11 november 2026):** bevestigen en wachtwoord vergeten verstuurt de account-Worker
  zelf via Cirrux (noreply@squashanalyzer.com, afzendernaam SquashAnalyzer), met de naam en in de taal van de app.
  Firebase levert alleen de link. Kan de Worker niet mailen, dan stuurt Firebase zoals voorheen. Zie
  [firebase-mailteksten.md](firebase-mailteksten.md), sectie 7.
- **Bevestigmail na Dit ben ik:** pas na naam en geboortejaar, zodat de naam erin staat en wie te jong is geen mail krijgt.
- **E-mailadres wijzigen:** in Mijn account (accounts met wachtwoord). Link naar het nieuwe adres (24 uur), daarna een
  mail aan het oude adres om het 7 dagen terug te zetten (logt elke telefoon uit en stuurt een wachtwoordlink).
- **Herinnering om te bevestigen:** Mijn account zegt het zolang het adres niet bevestigd is, met *Bevestigmail
  opnieuw sturen*. Inloggen blijft meteen werken (niet blokkeren, besluit Gerd-Jan).
- **Worker:** onbekend adres bij wachtwoord vergeten geeft 202; een blokkade van Firebase geeft 429 (te veel pogingen);
  wrangler 4.160 (4.156 gaf fout 10021 bij elke deploy). Op iPhone getest tegen productie.

## 4.0 build 3 (11 november 2026: TestFlight Squashteam in bètareview, Play internal, alpha, Google Group; website gepubliceerd)

- **Beginscherm variant 2 (Gerd-Jan, 10 november 2026):** de vier regels onder Scheidsrechter en Coach zijn één rij
  icoonknoppen: *Wedstrijden*, *Spelers*, *Badges*. Met Mijn team open je Competitie via "Competitie ›" op de kaart;
  zonder teamlink staat er een vierde knop *Competitie* (zeegroen met een stip bij een live teamwedstrijd). Scheelt
  ongeveer 130 pt hoogte.
- **Nieuw pictogram Wedstrijden (Gerd-Jan, 11 november 2026):** een squashbal met de dubbele stip van een wedstrijdbal
  en een geschiedenispijl eromheen, in plaats van het klokje met pijl. De app tekent hem zelf
  (`MatchHistoryIconView` in `OutlineIcons.swift`), dus iOS en Android zijn gelijk; de bal is licht gevuld en de pijl
  iets dunner, zodat de bal ook klein voorop staat. Ook groot op het lege scherm van Afgeronde wedstrijden.
- **Je foto linksboven (4.0):** linksboven, tegenover het tandwiel: je avatar (of het persoonsicoon zonder
  account) opent Mijn account in een venster.
- **Spraakballon rechtsboven (Gerd-Jan, 11 november 2026):** naast het tandwiel een ballonnetje met vraagteken. Het
  opent *Stel een vraag* als venster in de app (`ManualQuestionSheet`, Core `ManualQuestion`): dezelfde
  `/api/vraag` als op de website, antwoord met links *Lees verder* naar de handleiding.
- **Vragen bijhouden (Gerd-Jan, 11 november 2026):** elke vraag aan *Stel een vraag* (app en website) staat 180 dagen in
  de accountdatabase (tabel `manual_questions`, migratie 0005; de website-Worker bindt die database), met datum, taal,
  platform, app of web en of er een antwoord kwam. Geen IP-adres of account; e-mailadressen en telefoonnummers gaan eruit.
  Bekijken: `scripts/vraag-stats.py` (sleutel uit `~/.squash-keys/stats-key.txt`, endpoint `GET /api/vraag/stats`). De
  nachtelijke taak van de account-Worker ruimt oudere vragen op. Teksten in app en site en het privacybeleid zeggen nu
  dat we de vraag bewaren.
- **Herinnering na twee weken (Gerd-Jan, 11 november 2026):** heeft iemand 14 dagen na de eerste start van 4.0 nog
  geen team en geen account, dan komen de kaart *Speel je competitie bij SBN?* en het blok *Maak je account* één keer
  terug, ook als ze weggetikt waren. Daarna niet meer. Alleen in de app, geen melding (Core `SetupReminder`).
- **Team voorop, badges als bonus (Gerd-Jan, 11 november 2026):** carrousel (*Je team in één app* · *Met een
  account* met teamwedstrijd, meldingen en partijen eerst en badges en foto als bonus · *Hoe meer teamgenoten, hoe
  makkelijker*), deelbericht, de herinnering *Maak je account* en de uitleg in Mijn account herschreven. Foutje
  hersteld: Mijn account zei dat foto's op de telefoon blijven; je eigen foto staat bij je account als je die kiest.
- **AI Coach uit (Gerd-Jan, 11 november 2026):** `Features.shared.aiCoach` staat uit: geen AI-kaart in het
  coachdashboard, geen AI-instelling, geen aanroepen naar OpenAI (iOS `IOSAICoach.context` en Android geven nil). De
  code blijft; opruimen staat op de roadmap. Handleidingen (nl/en) en homepage noemen hem niet meer; het privacybeleid
  houdt het stuk over OpenAI zolang 3.2 (met AI Coach) in de stores staat.
- **Nieuw in 4.0 in drie pagina's (Gerd-Jan, 11 november 2026):** *Squashen met je team wordt makkelijker* (maar je
  hebt een account nodig) · *Met een account* (drie punten: je partijen komen in jouw app, met één tik meedoen aan de
  teamwedstrijd, je foto bij je teamgenoten; knop Account maken) · *Hoe meer teamgenoten, hoe meer badges* (Deel met je
  team). De aparte pagina over de teamwedstrijd is opgegaan in pagina 2.
- **Teksten Nieuw in 4.0 herschreven met Gerd-Jan (11 november 2026):** *Je wedstrijden komen naar jou* (komt in jouw
  app binnen) · *Maak je account* (vanaf 16 jaar; "Liever niet? Dan werkt alles zoals je gewend bent." klein onder de
  knop) · *Hoe meer teamgenoten, hoe meer badges* ("Jij staat op de baan, dus een ander fluit of coacht jouw partij")
  · *Teamwedstrijden nu veel makkelijker*. Nieuw deelbericht vanuit de teamgenoot ("Ik houd onze competitiepartijen
  bij met SquashAnalyzer…").
- **Stel een vraag bij de handleiding (website):** bovenaan de vier handleidingen (nl/en, iPhone/Android) een vraagvak.
  De website-Worker heeft sinds nu een klein script (`server/website-worker/src/`): `POST /api/vraag` kiest de passende
  stukken handleiding en vraagt Workers AI (`llama-3.3-70b-instruct-fp8-fast`) om een kort antwoord met links. Vragen
  worden niet bewaard of gelogd; hoogstens 10 per minuut per IP. Tests: `node --test server/website-worker/test/`.
  Privacybeleid (nl/en) bijgewerkt.

- **Nieuw in 4.0 bekijken (Gerd-Jan, 10 november 2026):** bij Instellingen → Over de app staat onder *Rondleiding
  opnieuw bekijken* de regel *Nieuw in 4.0 bekijken*; die opent dezelfde carrousel (met Account maken en Deel met
  je team). De titel volgt `WhatsNew.title`, dus bij een volgende versie verandert hij vanzelf.

## 4.0 build 2 (10 november 2026: TestFlight Squashteam beschikbaar, Play internal, alpha, Google Group; account-server met avatars uitgerold; website gepubliceerd)

- **Competitiebadges Teamspeler en Matchwinnaar (4.0, T7; keuze Gerd-Jan, 10 november 2026):** nieuwe
  categorie *Competitie* in de badges. **Teamspeler** brons, zilver en goud voor 3, 8 en 15 gespeelde
  competitiepartijen; **Matchwinnaar** als je de partij won die de teamwedstrijd besliste (had je hem verloren, dan
  had je team niet gewonnen; bij een 4-0 is er geen). Ze komen uit de teamwedstrijden op de telefoon, ook de
  partijen van teamgenoten via de livepagina, en gaan naar de speler in Spelers met dezelfde naam. Een walkover
  telt niet; een ongedaan gemaakte partij neemt de badge weer mee. Core `TeamBadges` met tests, iOS
  `BadgeAwarder.syncTeamAwards`, Android `BadgeAwardStore.syncTeamAwards`; de kaartpagina (`website/kaart/`) kent
  de nieuwe ids. Artwork: zie hieronder. De openbare badgepagina en de tellingen ("37 badges") op de website gaan
  pas mee bij de release van 4.0.
- **Seizoen per speler in Mijn team (4.0, T2; keuze Gerd-Jan, 10 november 2026):** het blok *Spelers* in het
  Mijn team-overzicht heet nu *Seizoen per speler*: per speler de stand van SBN ("SBN 3-1") en daaronder wat de
  teamwedstrijden in de app zeggen ("In de app: 2 partijen, 1-1 · games 4-3"). Wie in de app een partij speelde
  maar niet op de SBN-pagina staat, komt erbij als *invaller*. Alleen teamwedstrijden van dit team en dit seizoen.
  Core `TeamSeason` met tests.
- **Meedoen vanaf het beginscherm (4.0, teamwedstrijd vinden):** heeft een teamgenoot (of de tegenstander) een
  teamwedstrijd aangemaakt voor vandaag of morgen, dan toont de Mijn team-kaart in plaats van de volgende wedstrijd
  "Kees heeft een teamwedstrijd aangemaakt · Thuis · Bevo 3" met *Meedoen*. Een tik doet mee en opent de
  teamwedstrijd. Alleen met een account; de kaart vraagt het **elke minuut** (was vijf minuten; Gerd-Jan zag de
  teamwedstrijd van een teamgenoot op 10 november eerder onder Competitie dan op het beginscherm) en alleen rond
  een wedstrijd uit het programma.
- **Je foto bij je account (avatar; Gerd-Jan, 10 november 2026):** in Mijn account **Foto kiezen** (systeemkiezer,
  512 px vierkante JPEG zoals een spelersfoto), met vooraf de vraag *Je foto delen?*: wie jou als speler of
  tegenspeler kiest, ziet hem. Andere telefoons (ook zonder account, met hun apparaatsleutel) halen hem op bij
  spelers in Spelers die aan jouw SBN-speler gekoppeld zijn: bij het openen van de app, elk uur vanaf het
  beginscherm en meteen na nieuwe koppelingen uit Mijn team. Een foto die iemand zelf koos gaat altijd voor; alleen
  een opgehaalde foto wordt vervangen of verwijderd (herkend aan een checksum). Onder zo'n foto staat *Foto uit het
  account van deze speler* met **Foto melden**. Server: tabel `avatars` en `avatar_reports` (migratie 0004),
  `PUT/GET/DELETE /api/v1/me/avatar`, `GET /api/v1/avatars?sbn=…`, `GET /api/v1/avatars/image`,
  `POST /api/v1/avatars/report`; weg met het account. Core `AccountAvatars` met tests, iOS `IOSAvatarSource`, Android
  `AndroidAvatarSource`. Privacybeleid (nl/en) en de verwijderpagina's bijgewerkt; Play-gegevensveiligheid had
  Foto's al (verzameld, optioneel, app-functionaliteit). Apple-privacy bij de release: *Gebruikersinhoud, Foto's*.
- **Nieuw in 4.0 als carrousel (Gerd-Jan, 10 november 2026):** in plaats van één scherm met een lijstje vier
  pagina's om door te vegen, zoals de rondleiding: *Jouw wedstrijden, jouw badges* · *Maak je account* (knop
  **Account maken** opent Mijn account boven de carrousel; met een account staat er "Je hebt al een account") ·
  *Hoe meer teamgenoten, hoe meer badges* (knop **Deel met je team**: deelmenu met een berichtje waarom je
  teamgenoten de app en een account zouden nemen, en beide stores) · *Teamwedstrijd zonder gedoe*. Overslaan kan
  altijd, de laatste pagina biedt de rondleiding. Tijdens de testronde komt hij bij elke nieuwe build één keer
  terug (`WhatsNew.perBuild`); voor de productiebuild uitzetten (zie opleveren-en-hosting stap 8).
- **Maak je account op het beginscherm (4.0):** zonder account staat op de plek van Wedstrijdverzoeken een rustig
  blok "Maak je account · Dan tellen de partijen die je team bijhoudt mee voor jouw badges". Een tik opent Mijn
  account; het kruisje haalt het blok voorgoed weg (`accountNudgeHidden`).
- **Wedstrijdverzoeken op het beginscherm (4.0; keuze Gerd-Jan, 10 november 2026, variant B):** wachten er
  wedstrijden in het Postvak (of teamwedstrijden onder *Ben jij X?*), dan staat onder de tegels Scheidsrechter en
  Coach een zeegroen blok met een brievenbus: "WEDSTRIJDVERZOEKEN · 2 wedstrijden wachten op je · Van Kristian
  Koster, 10 nov". Een tik opent het Postvak (Gebruiken, Niet gebruiken, Blokkeren, Dat ben ik). Wacht er niets,
  dan is het blok weg. Het beginscherm vraagt het Postvak meteen en daarna elke vijf minuten op. Het Postvak zelf
  is nu een los onderdeel (`SharedAccountInbox`), ook gebruikt in Mijn account; het brievenbus-icoon is getekend
  in `OutlineIcons` (`mailbox`), naar Gerd-Jans schets.
- **Melding als een teamgenoot een partij speelt (T6, keuze Gerd-Jan 10 november 2026: "Vanzelf volgen bij
  meedoen")**, op `main` sinds 10 november 2026 (de live-Worker rolt mee uit met die push).
  Wie een live teamwedstrijd start of meedoet (Live delen, zichtbaar voor mijn team, uitnodiging, aanbod in
  Competitie) volgt hem vanzelf met gewone meldingen, zonder kaart op het vergrendelscherm: "E2 begonnen:
  Paul – Jan" als een partij van een teamgenoot begint, "E2: Paul wint 3–1" als een partij beslist is, en de
  einduitslag. Nooit per rally of game en niet over je eigen partij (de server herkent het toestel aan een
  willekeurige installatie-id bij elke schrijfactie; de open app verbergt ook een melding over de partij die
  je zelf scoort of invulde). Toestemming voor meldingen wordt één keer gevraagd, bij de eerste
  teamwedstrijd. Uit te zetten in Instellingen → Live meekijken → **Meldingen van je teamwedstrijd**
  (standaard aan). Live-Worker: volger met `mode: "alerts"` (achterwaarts compatibel; oudere apps sturen het
  nooit), APNs push-type `alert` / FCM `kind: "alert"`. Code: `TeamAlertFollow` (Core),
  `TeamAlertNotifications.swift` (iOS), `AndroidTeamAlertPlatform.kt`.
  - Releasenote (nl): *Doe je mee aan een live teamwedstrijd, dan krijg je een melding als een teamgenoot aan
    een partij begint, als een partij beslist is en bij de uitslag. Uit te zetten in Instellingen.*
  - Releasenote (en): *Taking part in a live team match? You now get a notification when a teammate's match
    starts, when a match is decided and at the final result. You can turn it off in Settings.*
  - Privacybeleid (nl/en, onderdeel *Meldingen van je teamwedstrijd*) en handleidingen (nl/en, iPhone en
    Android: seizoen per speler en Meedoen bij Mijn team, Meldingen bij Competitie, de schakelaar bij
    Instellingen, alles met "vanaf versie 4.0") bijgewerkt en gepubliceerd op 10 november.
  - Nog te doen: testen op echte toestellen (APNs-apparaattoken en FCM).

## 4.0 build 1 (8 november 2026: TestFlight Squashteam in bètareview, Play internal, alpha, Google Group; website gepubliceerd)

Releasenotes: `release-notes/4.0-1.md`, `release-notes/android-4.0-1.md`. Toestellentest Android 16 en 17
groen (0 lay-outpunten, 0 mislukte stappen). TestFlight met `--keep-old`: 3.2 (4) blijft staan, die ligt
bij Apple in de App Store-review. Firebase Test Lab overgeslagen.

- **Schakelaar om (Gerd-Jan, 8 november 2026):** `Features.shared.playerAccount` staat in de appbuilds
  standaard aan: `SQUASH_PLAYER_ACCOUNT = YES` in het Xcode-project, `squashPlayerAccount` standaard true
  in Gradle (`-PsquashPlayerAccount=false` bouwt zonder). De app praat met de echte accountserver
  (`account.squashanalyzer.com`; migraties 0002 en 0003 en de nieuwe code op 8 november door Gerd-Jan uitgerold).
  Een iOS-archief heeft `SQUASH_FIREBASE_API_KEY=<uit ~/.android-keys/google-services.json>` op de
  xcodebuild-regel nodig; het archief is daarop gecontroleerd.
- **Website (gepubliceerd 8 november):** privacybeleid (nl/en) met het spelersaccount, `account-verwijderen`
  en `en/delete-account`, de pagina `/wedstrijd` voor Stuur naar speler (branch `claude/wedstrijd-link-site`
  samengevoegd en opgeruimd), `testen.html` en het testblok op de homepage voor 4.0.
- **Play Gegevensveiligheid** via de API ingestuurd: account met e-mail en wachtwoord, e-mailadres en
  gebruikers-ID's, verwijderen op verzoek via squashanalyzer.com/account-verwijderen.
- **Toestellentest:** wacht langer op de eerste start van een koude emulator en start één keer opnieuw.
- Nog open voor de release van 4.0: zie `docs/overdracht-4.0-spelersaccount.md`, "Teksten en formulieren".

## 3.2 build 4 = RELEASE 3.2 (7 november 2026: TestFlight Squashteam en Play; 8 november ingediend bij App Store en Google Play-productie; op 9 november in beide stores live en website bijgewerkt)

Releasenotes: `release-notes/3.2-4.md`, `release-notes/android-3.2-4.md`. Firebase Test Lab deze keer overgeslagen.

Release (8 november 2026, akkoord Gerd-Jan): storeteksten `release-notes/store-3.2/` (App Store nl/en,
versie 3.2 aangemaakt met `scripts/asc_version.py --version 3.2 --build 4`, zeven screenshots van 7 november
met `scripts/upload_screenshots.py --version 3.2`, daarna `--submit`) en `release-notes/android-3.2-production.md`
(Play, 468 tekens, `scripts/play_upload.py --production`). Play-listing: vier regels over 3.2 erbij, alleen
de tekst bijgewerkt met de nieuwe optie `scripts/play_listing.py --text-only` (de screenshots in Play blijven).
Website: homepage (nl/en) met "Nieuw: versie 3.2" en een testblok zonder lopende test, `testen.html` zegt dat
de testronde is afgerond, handleidingen "beschrijven versie 3.2" (de vervallen zin over de schakelaar voor
de getinte balk is weg). Na goedkeuring: homepage-tekst en testen.html op "in de stores" zetten,
en `docs/opleveren-en-hosting.md` bijwerken.

- **Mijn team: teamwedstrijden in het programma (7 november 2026, Gerd-Jan):** in het overzicht van Mijn team
  krijgt een wedstrijd met een teamwedstrijd op deze telefoon de stand in games en *LIVE* (of *Bezig*); een tik
  opent de teamwedstrijd. Een tik op een komende wedstrijd zonder teamwedstrijd opent *Nieuwe teamwedstrijd* met
  alleen die wedstrijd en *Deel met mijn team*. Opslaan en delen gaat via `TeamMatchCreation`, dezelfde weg als in
  Competitie; de koppeling wedstrijd–teamwedstrijd via `CompetitionOverview.match(for:in:)`.
- **Teamnamen via de livepagina herkend (7 november 2026, gevonden op Gerd-Jans iPhone):** de live-server haalt
  komma's en andere tekens uit teamnamen, dus "Sluipers, RLT & SV De 1" (SBN) kwam binnen als "Sluipers RLT & SV De 1"
  en `TeamMatch.sameTeam` vond ze verschillend. Daardoor koppelde een meegedane teamwedstrijd niet aan zijn
  wedstrijd uit het programma (geen LIVE in Mijn team) en vond de app de tegenstander niet. `sameTeam` volgt nu de
  opschoning van de server (`teamKey`) en negeert hoofdletters, spaties en leestekens.
- **Live teamwedstrijd koppelt op thuis- en uitteam (7 november 2026, Gerd-Jan):** een live teamwedstrijd zonder
  SBN-wedstrijd (zelf ingevuld, op een andere dag) hoort bij de eerstvolgende nog niet gespeelde wedstrijd uit het
  programma met dezelfde thuis- en uitploeg, in Mijn team en in Competitie (`CompetitionOverview.match(for:in:among:)`).
  Een gespeelde wedstrijd, de return (thuis en uit omgedraaid) en een latere met dezelfde teams blijven los.
- **Balk op het beginscherm meteen bij meedoen via een link:** de kaart las de teamwedstrijden alleen bij openen en
  daarna elke minuut, dus na meedoen via de link (iOS: het blad sluit naar het beginscherm) stond de balk er pas
  later of na herstarten. Meedoen verhoogt nu `TeamMatchSupport.revisionKey`, waarop de kaart meteen opnieuw leest;
  op iOS ook na het sluiten van het Mijn team-overzicht, op Android pauzeert de kaart zolang dat overzicht open is.
- **Namen van de tegenstander ook zonder Mijn team (7 november 2026):** de spelers van de tegenstander kwamen
  alleen via de stand van de eigen poule in Mijn team, dus op een meedoende telefoon zonder (of met een ander)
  Mijn team bleef de lijst leeg. De telefoon die de livepagina start, stuurt nu de SBN-teampagina's van beide
  teams mee in de kop (`homeTeam`/`awayTeam`, als `LeagueTeamLink.accountKey`); de meedoende telefoon bewaart ze
  in de teamwedstrijd (`homeSbnTeam`/`awaySbnTeam`) en `LeagueOpponent.link(for:in:)` gebruikt ze eerst. Worker:
  `validate.js` neemt de velden aan, `setTeam` houdt ze bij een `PUT` van een oudere app. Geldt voor
  livepagina's die met deze build gestart worden.

## 3.2 build 3 (geüpload 7 november 2026: TestFlight Squashteam, Play en website)

Toestellentest geslaagd op Android 16 (7 schermmaten) en 17 (3), Firebase Test Lab op A13 en OnePlus Nord CE 3 Lite.
Releasenotes: `release-notes/3.2-3.md`, `release-notes/android-3.2-3.md`. App Store-screenshots gemaakt maar niet
geüpload: er is in App Store Connect nog geen App Store-versie 3.2.


- **Android: lege balk weg en icoon goed (7 november 2026, gevonden met de toestellentest):** boven Coach en
  Scheidsrechter stond op elk Android-toestel een lege navigatiebalk van ongeveer 58 dp; dat was de lege band op de
  schermafbeelding van een OnePlus Nord 3 (`AndroidHomeView`). Via een teamwedstrijd of link geopend is nog niet bekeken. Bij
  *Ophalen bij SBN* stond een waarschuwingsdriehoek omdat het icoon ontbrak (`AppSymbol`). De test zelf:
  `scripts/android_devices.py`, voorstel in `docs/toestellentest.md`.
- **Wedstrijd volgen naar Instellingen (7 november 2026, vraag Gerd-Jan):** de rij staat niet meer op het beginscherm maar
  in Instellingen, onder Live meekijken, op iOS en Android. Een volglink opent het scherm zoals altijd. De teller "2 LIVE"
  op die rij is daarmee weg. Handleidingen (nl en en) aangepast.
- **Bob en Wim weg (7 november 2026, vraag Gerd-Jan):** een nieuwe installatie krijgt geen voorbeeldspelers meer
  (`voorbeeldspelers.zip` en `SamplePlayers` zijn weg). Staan Bob, Wim, Bombardino of Whiskey nog in de lijst, dan vraagt
  de app eenmalig of ze weg mogen (`SamplePlayersQuestion`, `SamplePlayerCleanup`). Alleen op naam, dus een speler die
  "In mijn team" staat wordt niet genoemd. Wedstrijden blijven bewaard.
- **Competitie: alle wedstrijden in één volgorde (7 november 2026, vraag Gerd-Jan):** Competitie toonde alleen de
  teamwedstrijden op die telefoon en gespeelde wedstrijden met een uitslag bij SBN; komende wedstrijden stonden er
  niet in, dus elke telefoon liet iets anders zien. Nu staat het hele programma van Mijn team erin, samen met de
  teamwedstrijden: vandaag en de komende op datum, een streep, daarna het verleden van oud naar recent
  (`CompetitionOverview`). De kopjes "Gedeeld met mijn team", "Alleen op mijn telefoon" en "Gespeeld, nog niet in de
  app" vervallen; een komende wedstrijd opent Nieuwe teamwedstrijd. De lijst Wedstrijden op het teamscherm heeft
  dezelfde volgorde. De SBN-inlezer zelf was niet de oorzaak: op vijf teampagina's vond hij alle wedstrijden (7
  november). Zonder Mijn team blijft het programma leeg.
- **Opgeruimd (7 november 2026):** de code van de oude teamimport (zip met namen en foto's) is weg op iOS, Android en in
  Core, met tests en de bestandskiezer voor zips. De SquashLevels-koppeling van een verwijderde speler wordt nu ook opgeruimd.
  Documenten bijgewerkt: gebouwde punten staan niet meer als open, en de roadmap noemt 4.0 als volgende stap.
- **Teamwedstrijd ververst zelf (7 november 2026, vraag Gerd-Jan):** staat het scherm van een live teamwedstrijd open, dan leest het
  elke minuut wat teamgenoten op de livepagina zetten, zoals het beginscherm al deed (`followLive`). Niet tijdens het invullen of
  spelen van een partij. *Vernieuwen* blijft. Een melding als een teamgenoot een partij invult komt in 4.0 (T6).
- **Niet gezien bij het coachen (7 november 2026, vraag Gerd-Jan):** elke invoerstap heeft naast *Annuleren* de knop *Niet gezien*: het
  punt telt mee voor de score, zonder details. Technisch een `.rally` zonder zone (`Point.isUnseen`), zodat oudere builds en
  back-ups het kunnen lezen. Zo'n punt maakt een game niet "eenvoudig gecoacht" en verandert de invoerstand niet; de analyse meldt hoeveel
  punten niet gezien zijn. Badges voor geen unforced errors vallen in die wedstrijd af, want het kan een fout geweest zijn.
- **Nieuw in 3.2 (7 november 2026, tekst met Gerd-Jan afgestemd):** `WhatsNew.currentVersion` 3, vijf punten, in nl en en.
- **Kleine punten en toestellentest (7 november 2026):** een geplakte teamlink brengt je na bewaren ook terug. Een lege partij
  toont alleen E1 en *Nog niet ingevuld*. *Badges* past nu op 360 x 740 dp (rijen 46 dp, minder ruimte onder de kop, ook op iOS). De
  Engelse handleidingen noemen *Find your club*. In Firebase Test Lab praat de app niet met de live-server. Toestellentest vast vóór
  elke externe upload, met `scripts/android_devices.py release` (Android 16 en 17), en `scripts/test_lab.py` voor echte toestellen.
- **Vol scorebord op de OnePlus (7 november 2026):** de grens van de compacte coachopzet ging van 740 naar 705 dp beschikbare
  hoogte; de instructie staat altijd op één regel. Metingen in `docs/toestellentest.md`.
- **Team kiezen brengt je terug (7 november 2026, bevinding Gerd-Jan):** wie in *Zoek je club* een team tikt, heeft het meteen
  bewaard en is terug op het vorige scherm (`SharedSettingsView.pick`, iOS `isPresented`). Een geplakte link
  blijft met *Bewaar teamlink* en blijft in Instellingen staan.
- **Teamwedstrijd op het beginscherm (7 november 2026, ontwerp A van Gerd-Jan):** zodra je actief aan een teamwedstrijd
  meedoet, op welke datum die ook staat (besluit Gerd-Jan, eerst was het de wedstrijddag), wordt de balk van de Mijn
  team-kaart die wedstrijd. Actief is: live en niet klaar, of op deze telefoon gewijzigd in de laatste 24 uur; een
  uitslag blijft tot het eind van de dag van de laatste wijziging. De balk toont LIVE, Bezig of Afgelopen, thuis of uit en de tegenstander, de
  gewonnen games (eigen team eerst) en E1 t/m E4. Een tik opent de teamwedstrijd, waar je een partij fluit of coacht.
  Zonder Mijn team staat de balk als eigen kaart. Op het beginscherm leest de kaart elke minuut bij
  (`TeamMatchSupport.homeMatch`, `SharedLeagueTeamCard`); hij wacht als er een scherm open staat dat teamwedstrijden
  wijzigt, zodat hij daar niet overheen schrijft. Nog niet met een echte avond geprobeerd.
- **Tegenstanderteam ook als je met een link meedoet (7 november 2026):** de spelers van de tegenstander kwamen alleen
  op de telefoon die de teamwedstrijd uit het programma maakte; de link geeft de SBN-wedstrijd niet mee, dus wie
  meedeed zag ze niet. `LeagueOpponent.link(for:in:)` zoekt de tegenstander nu ook op teamnaam (ook voor wie al
  eerder meedeed), en `TeamMatch.adoptFixture(from:)` geeft de kopie de wedstrijd uit het programma van Mijn team:
  daarmee werkt ook *Haal op van SBN*, en biedt de app die wedstrijd niet meer aan alsof hij nog geen teamwedstrijd
  heeft. Zonder Mijn team op de telefoon kent de app de poule niet en blijven de namen leeg. Getest in Core; nog
  niet op twee telefoons geprobeerd.
- **Uitgebreid of Eenvoudig wisselen tijdens de wedstrijd (7 november 2026, vraag Gerd-Jan):** onder aan het coachscherm
  staat tussen de punten door **Invoer: Uitgebreid · Eenvoudig**; niet tijdens het invoeren van een punt. Het geldt
  vanaf het volgende punt en is dezelfde instelling als Instellingen → Coachen, dus de volgende wedstrijd begint zo.
  Een opgeslagen wedstrijd gaat verder zoals zijn laatste punt is ingevoerd (`Match.lastInputMode`). Dit vervangt "een
  wedstrijd houdt de manier waarop hij begon". De analyse kijkt nu per game (`Game.isSimpleInput`): een game zonder
  eenvoudige punten houdt de volledige analyse, een gemengde game toont het eenvoudige overzicht met "Deels eenvoudig
  gecoacht". Badges: een wedstrijd met één eenvoudig punt telt niet mee voor badges die slagen of fouten nodig hebben
  (`recordsPointTypes`), zoals een eenvoudige wedstrijd nu al. Handleiding bijgewerkt (nog niet gepubliceerd, 7 november).

- **4.0 teamwedstrijd vinden zonder uitnodiging (6 november 2026, achter de vlag; keuzes Gerd-Jan):** een nieuwe
  teamwedstrijd uit het programma van Mijn team is met een account vanzelf zichtbaar voor teamgenoten met een
  account en voor de tegenstander, maar staat niet op het clubscherm en heeft nog geen kijkerslink. Dat komt pas
  met **Live delen** op de deelkaart. Competitie toont **Lopende teamwedstrijden** met *Meedoen*. Maakt een teamgenoot
  dezelfde wedstrijd aan, dan doet zijn telefoon mee met de bestaande in plaats van een tweede te maken. De
  tegenstander kijkt mee en zet de partijen die hij fluit op de teampagina (standaard: thuis fluit E4 en E1, uit
  E2 en E3); de eigenaar past dat per partij aan. Server: `clubScreen` en een tegenstandersleutel in de live-Worker
  (staat live, oude apps merken niets), tabel `team_lives` in de account-Worker (nog uit te rollen). Core:
  `TeamFinding`, `TeamFindingTests`. Nog niet op een telefoon geprobeerd. Plan:
  `docs/voorstel-teamwedstrijd-vinden-4.0.md`.
- **4.0 synchroniseren, gevonden op de A13 (4 november 2026, achter de vlag):** de app haalt je wedstrijden nu ook
  meteen na het inloggen op. `since` staat als tekst in `accountImportedSinceMillis`: milliseconden passen niet in
  Android's 32-bits `Int` (de app stuurde `since=-1766382246` en haalde steeds alles op). Een wedstrijd uit je
  account houdt de datum waarop hij gespeeld is (`Match.playedAt`, iOS en Android) in plaats van de datum van
  binnenkomst. Je eigen speler is nu eerst de speler met je accountnaam, daarna de speler aan wie je SBN-speler
  gekoppeld is (keuze Gerd-Jan): een bijnaam op je telefoon trekt je badges niet meer weg en houdt zijn koppeling.
- **Focus tegen de cijfers (C7, 4 november 2026):** heeft de speler bij Spelers een coachingfocus (Backhand,
  Serve, Conditie…), dan staat in de analyse boven het tactisch advies de kaart **Focus van <naam>**: per
  focus-tag één regel met wat deze game erover zegt. Backhand en Voorhand = linker- en rechterkant van de baan,
  zoals bij een rechtshandige speler; de regel noemt de kant, want de app weet niet wie linkshandig is
  (`docs/bewuste-keuzes.md`) (gewonnen, verloren, beste slag daar); Serve = punten op eigen service, servicepunten en servicefouten; Volley,
  Drop en Boast = de punten met die slag (en die van de tegenstander); Achterwand = achterin; Conditie = lange
  tegen korte rally's en de langste rally; Snelheid = punten verloren onder druk en de korte rally's; Beweging =
  lets mee en tegen, strokes tegen; Mentaal = eigen fouten, waarvan vanaf een stand van 8, en de langste reeks
  verloren punten; Tactiek = beste zone, beste slag en het aantal verschillende slagen. Cijfers, geen advies: het
  advies staat eronder. Bij Eenvoudig coachen vervallen de regels die slagen of fouten nodig hebben
  ("Niet vastgelegd bij Eenvoudig coachen"). `FocusInsights` in Core, `FocusInsightsTests`; iOS en Android via het
  gedeelde dashboard. De Engelse vertaling van "app" in de SBN-vergelijking (`LeagueTeamMatch`) ontbrak en is
  toegevoegd.
- **Let en stroke als label onder het scorevak (3 november 2026, keuze Gerd-Jan):** het zwarte vlak met
  `STROKE -> NAAM` is weg. Een stroke staat nu onder het scorevak van wie hem krijgt, in die spelerkleur:
  "Stroke voor / Anna · +1". Een let staat in het midden: "Let · rally over". Het label blijft tot de volgende
  rally of Undo. `RefereeMatch.lastDecision` (Core) vervangt `lastCallText`.
- **Knoppen springen niet meer bij de timers:** de timerbalk neemt de plek van de MATCH/GAME-klok in, op een
  vaste hoogte. In build 2 schoven alle knoppen zo'n 44 punt omlaag zodra de eerste rally werd gespeeld.

- **Clubscherm voor de tv (alleen server, 3 november 2026):** `/c/<SBN-club-id>?k=<sleutel>` toont alle live
  teamwedstrijden van een club op één scherm. Geheime link per club, clubs in de secret `CLUB_WALLS`; zonder
  die secret bestaat er geen scherm. Geen app-update nodig. Aan voor All Inn Squash sinds 3 november 2026, privacybeleid
  gepubliceerd. Zie `docs/voorstel-clubscherm.md`.
- **Volg-knop ook voor wie de app nog niet heeft (3 november 2026, naar aanleiding van Hoeveelishet):** de knop
  "Volg op je vergrendelscherm" op de kijkpagina en de teampagina wijst nu naar
  `https://squashanalyzer.com/volg/#<id>` (team `#team/<id>`, andere server `@<host>`) in plaats van naar
  `squashanalyzer://volg#…`. De link komt uit op `website/volg/` met de winkels en `Heb je de app al? Open hem` (de
  oude schema-link, die ook apps van vóór deze build opent). `LiveFollowLink` in Core leest de link; Android met deze
  build opent hem direct (manifest). iOS opent hem pas direct als `/volg` en `/volg/*` in de AASA staan, en die volgen
  na de App Store-release (`docs/bewuste-keuzes.md`); tot die tijd reageert iOS alleen op de testlink
  `https://squashanalyzer.com/volg/?test=1#<id>`. Het id staat in het fragment, net als bij `/kaart/#` en `/team/#`:
  de statische site geeft op `/volg/<id>` een 404. Publiceer de website vóór de Worker uitrolt, anders wijst de knop
  naar een 404.

## 3.2 build 2 (geüpload 3 november 2026, ingediend voor de TestFlight-bètareview op 4 november 2026, groep Squashteam; Play internal, alpha, Google Group; website gepubliceerd; 3.2 build 1 en 3.1 build 9 op TestFlight laten vervallen)

Releasenotes `release-notes/3.2-2.md` en `android-3.2-2.md`; `website/testen.html`, handleiding (iPhone en
Android) en privacy (nl/en, SquashLevels) bijgewerkt. Geüpload op verzoek van Gerd-Jan met lokaal groene suites
(Core, iOS met de vlag uit en aan, Android); de CI-run brak Core en iOS af zonder testresultaat. Geen nieuwe
App Store-screenshots.

- **Officiële timers voor de scheidsrechter (R2, 3 november 2026):** vóór de eerste rally staat
  `Start inspelen · 4:00`; dan telt de app het inspelen af (na 2 minuten "Half-time: wissel van kant",
  `Klaar` beëindigt het eerder), daarna 1 minuut tot de start, en na elke game 2 minuten pauze vanaf de
  laatste rally. Bij "Half-time", "15 seconden" en "Time" trilt de telefoon. De eerste rally stopt de
  timer. Tijden uit de WSF-regels 2025 (regel 4.1 en 7.1, PDF op squash.nl). Logica in
  `RefereeInterval.swift` (Core, tests `RefereeIntervalTests`), de balk in `RefereeScoring.swift`.
  Nog niet op een toestel bekeken.
- **Voortgang naar de volgende badgetrede (3 november 2026):** bij Spelers → badges staat onder de
  carrièrebadges hoeveel er nog nodig is, bijvoorbeeld "Nog 3 tot zilver": Veteran (wedstrijden), Ten out
  of ten (overwinningen), Centurion (gewonnen punten) en Hat trick (overwinningen op rij). Badges binnen één
  wedstrijd of game hebben geen lopende telling; Nemesis telt per tegenstander en doet niet mee. Telt
  dezelfde wedstrijden als de badges zelf (niet van vóór de badgereset, geen oefenpartijen). Core
  `BadgeProgress.swift` (tests `BadgeProgressTests`), de opslag geeft de geschiedenis via
  `PlayerBadgeSummaryStore.careerHistory` (iOS `SwiftDataBadgeSummaryStore`, Android `BadgeAwardStore`).
- **Onderlinge stand bij Kies speler (3 november 2026):** staat er al een naam in het andere vak, dan toont
  Kies speler achter elke speler die daar eerder tegen speelde de stand, bijvoorbeeld "3-1 tegen Bas"
  (gewonnen-verloren, afgeronde wedstrijden op deze telefoon, coach en scheidsrechter). Vergeleken op de
  namen zoals bij de wedstrijd bewaard, zonder hoofdletters. Core `HeadToHead.swift` (tests
  `HeadToHeadTests`); de wedstrijdopzet krijgt de geschiedenis nu ook in de scheidsrechtersmodus.
- **Scouting (C6, 3 november 2026):** in de wedstrijdopzet staat onder een gekozen speler `Profiel bekijken`
  (het spelersprofiel met vorm en trend, vóór de wedstrijd). In een teamwedstrijd staat onder de partijen
  `TEGENSTANDERS` met de spelers van de tegenpartij (uit de SBN-selectie of de partijen) die ook in Spelers
  staan, elk met `Profiel bekijken`. Een tegenstander die niet in Spelers staat heeft nog geen profiel.
- **Coachscherm rustiger op een kort scherm en op Android (S5, 3 november 2026):** op een scherm lager dan
  740 punt (Samsung A13, grote schermzoom, iPhone SE) blijft het scorebord de hele game de compacte balk;
  het wisselde eerst twee keer per punt tussen groot en klein. Onder de balk staat zolang er geen punt
  ingevoerd wordt wie serveert, met de keuze links/rechts. Op Android gaan de stappen van een punt zonder
  animatie en is de baanvloer één vlakke kleur in plaats van twee verlopen. Nog niet op de A13 bekeken
  (de emulator was in gebruik door een andere sessie).
- **Tests in beide standen van de 4.0-vlag (3 november 2026):** CI draait de iOS-tests ook met
  `SQUASH_PLAYER_ACCOUNT=YES` en de iOS-stap faalt nu echt bij een mislukte test (`set -o pipefail`).
  Daardoor kwam boven dat de Keychain-test van `APIKeyManager` op de GitHub-runner al sinds oktober
  faalde (de simulator daar weigert elke Keychain-schrijfactie, OSStatus -34018, geen entitlement
  zonder code signing, ook lokaal met `CODE_SIGNING_ALLOWED=NO`); die test slaat zichzelf nu over als
  een proefschrijfactie wordt geweigerd en controleert in Xcode, met code signing, nog steeds de echte
  Keychain (4 november 2026).
- **SquashLevels bij een speler (3 november 2026):** in de spelereditor het blok SQUASHLEVELS: plak de
  link uit de ranglijst of typ het speler-ID; op het badgescherm opent `Bekijk op SquashLevels` de
  SBN-ranglijst met de speler gemarkeerd. De app haalt zelf niets op bij SquashLevels. Opslag in
  `squashlevels.json`, mee in de back-up. Details in `docs/plan-squashlevels-profiel.md`.

## 3.2 build 1 (geüpload 3 november 2026: TestFlight Squashteam in bètareview, Play internal, alpha, Google Group; website gepubliceerd)

Begin van de testronde 3.2. De app is gelijk aan 3.1 build 9 (alleen versie en buildnummer); het nieuwe zit op de
live-Worker, die met de push van 3 november is uitgerold. Releasenotes `release-notes/3.2-1.md` en `android-3.2-1.md`;
`website/testen.html` op 3.2 build 1, handleiding (iPhone en Android) noemt de stand in het linkvoorbeeld. Geen nieuwe
App Store-screenshots: er is niets aan de schermen veranderd.

- **Stand in de linkpreview van een losse wedstrijd (3 november 2026, uit Hoeveelishet; patroon gekopieerd,
  geen code gedeeld):** `/l/<id>` krijgt als titel `🔴 Live: Jansen 2 – 1 Vries` en als beschrijving
  `Game 4 · 7–5 · volg live in SquashAnalyzer` (Engels `· follow live`); inspelen `Inspelen`, afgelopen
  `Uitslag: …` met `Eindstand · 11–8, 9–11, …`. Regels in `server/live-worker/src/preview.js`, tests in
  `test/preview.test.js`. Alleen de Worker verandert, dus het werkt na de uitrol ook met oudere apps.
  WhatsApp en iMessage halen de preview één keer op: het is de stand van het moment van delen.
- **Clublogo's bij een teamwedstrijd:** uitgewerkt en lokaal getoond (3 november 2026), op verzoek van
  Gerd-Jan niet overgenomen.

## 3.1 build 9 = RELEASE 3.1 (ingediend 1 november 2026, live in App Store en Google Play op 2 november 2026; website zonder testversie gepubliceerd)

Releasenotes `release-notes/3.1-9.md` en `android-3.1-9.md`; storeteksten `release-notes/store-3.1/` (App Store
nl/en, via `scripts/asc_version.py --build 9 --submit`) en `release-notes/android-3.1-production.md` (Play, via
`scripts/play_upload.py --production`); Play-listing bijgewerkt met `scripts/play_listing.py` (tekst zonder
team-import; op 2 november ook zeven nieuwe screenshots van 3.1 van de emulator, 1080×2160, zonder Spelers
omdat dat scherm de namen van teamgenoten toont). Dezelfde code als build 8 plus "Nieuw in 3.1" en de rondleiding.
Website: homepage (nl/en) op versie 3.1, handleiding "beschrijft versie 3.1", `testen.html` zegt dat de
testronde is afgerond. Na goedkeuring: homepage-label en testen.html op "in de stores" zetten,
`docs/opleveren-en-hosting.md` ("in productie staat iOS 3.1 / Android 3.1") en de screenshots in de Play-listing.

- **"Nieuw in 3.1" in de app (1 november 2026, akkoord Gerd-Jan):** `WhatsNew.currentVersion` 2, vijf
  punten (Mijn team zonder link, Eenvoudig coachen, Teamwedstrijd zonder gedoe, Oefenpartij, Nieuwe look),
  Nederlands en Engels (`Onboarding.swift`, `en.lproj/Localizable.strings`). Verschijnt één keer bij
  iedereen die de versie voor het eerst opent, dus voor de releasebuild. Storeteksten 3.1 staan in
  `release-notes/store-3.1/` (App Store nl/en) en `release-notes/android-3.1-production.md` (Play, 374 tekens).

## 3.1 build 8 (geüpload 1 november 2026: TestFlight Squashteam in bètareview, Play internal, alpha, Google Group; website gepubliceerd; gekoppeld aan storeversie 3.1 in App Store Connect en als conceptrelease in Play-productie)

Releasenotes `release-notes/3.1-8.md` en `android-3.1-8.md`; testen, handleiding (nl/en), privacy (nl/en) en de
kijkpagina gepubliceerd. Eerst als 3.1 build 7.1 op Gerd-Jans iPhone gezet. Suites: Core 406 tests (met Skip),
Worker 78, Android-unittests, iOS-build en lint groen; "Ophalen bij SBN" live getest op de simulator met de
wedstrijd van 30 oktober (team-match/1074).

## 3.1 build 7 (geüpload 1 november 2026: TestFlight Squashteam, Play internal, alpha, Google Group; website gepubliceerd)

Releasenotes `release-notes/3.1-7.md` en `android-3.1-7.md`. Storeversie 3.1 aangemaakt in App Store Connect
(`scripts/asc_version.py`: teksten nl/en uit `release-notes/store-3.1/`, screenshots, build gekoppeld; niet
ingediend) en een conceptrelease in Play-productie (`scripts/play_upload.py --production-draft`).

- **Partijen van teamgenoten komen vanzelf (1 november 2026, naar aanleiding van de teamwedstrijd van
  30 oktober: E1 en E3 bleven leeg op Gerd-Jans telefoon).** Oorzaak: alleen het scherm Teamwedstrijd las
  de livepagina, en de server wist die twee uur na de laatste update. Nu: `TeamLiveSync.pull(store:)`
  (Core) leest alle live teamwedstrijden en voegt samen; aangeroepen bij het openen van Competitie, bij
  terugkeer naar de voorgrond (iOS `ContentView`, Android `MainActivity.onResume`) en vanuit het
  beginscherm (iOS, vóór de LIVE-markering). Worker: `TEAM_IDLE_MINUTES` (standaard 1440) voor
  teamwedstrijden, `TeamSession.scheduleIdleAlarm`; `TeamMatch.liveIdleInterval` 24 uur; privacy
  (nl/en), handleiding en `team.html` zeggen nu een dag. Bij "weg" noemt de app de partijen die niet
  binnenkwamen. `TeamMatchSupport.autoLink`: afgeronde wedstrijden van dezelfde avond (bijgehouden of
  naar je gedeeld) met de spelers van een lege partij koppelen zelf (`TeamPartij.fromSBN`,
  `LeagueTeamMatchTests`).
- **Uitslag ophalen bij SBN.** `LeagueTeamMatch.swift`: parser van de SBN-teamwedstrijdpagina
  (`/team-match/<n>`, de link van elke wedstrijd in het programma): per partij spelers, winnaar en
  gamestanden; `LeagueTeamFetcher.fetchTeamMatch`, `TeamMatch.fill(fromSBN:)` (lege partijen vullen,
  onbekende punten aanvullen als de winnaars per game kloppen, verschillen melden, gekoppelde partijen
  ongemoeid) en `TeamMatch.from(fixture:ownTeam:sbn:)`. Schermen: knop "Uitslag van SBN ophalen" in een
  niet-complete teamwedstrijd (ook automatisch bij openen van een gespeelde, niet-live wedstrijd) en
  onder Competitie de sectie "Gespeeld, nog niet in de app" met "Ophalen bij SBN" voor gespeelde
  wedstrijden uit het programma zonder teamwedstrijd. Android: de LIVE-markering bij Competitie op het
  beginscherm is er alleen op iOS (de Android-host geeft `competitionLive` nog niet mee).

- **Beginscherm: het icoon van een rij met LIVE-markering kleurt mee in zeegroen** (Gerd-Jan zag in
  build 6 de pil wel en het icoon niet; `HomeMenu.menuRow`).
- **LIVE-markering bij Competitie volgt de server.** De Worker haalt een live teamwedstrijd twee uur
  na de laatste update weg, maar de telefoon hield de sleutel (en dus de markering) tot Live stoppen
  of een bevestigd Vernieuwen. Nu: `TeamMatch.isProbablyLive(now:)` (live, niet compleet en binnen
  `liveIdleInterval` van 2 uur na `updatedAt`) bepaalt de markering, het beginscherm leest opnieuw
  als Competitie sluit, en de teamwedstrijd beëindigt de live-stand meteen als de server "gone"
  zegt, ook bij het openen (de tussenstap "lijkt afgelopen, tik op Vernieuwen" is weg). Core-test
  `testALiveTeamMatchIsOnlyProbablyLiveWithinTheServersIdleWindow`.

## 3.1 build 6 (geüpload 1 november 2026: TestFlight Squashteam in bètareview, Play internal, alpha, Google Group; website gepubliceerd)

Releasenotes `release-notes/3.1-6.md` en `android-3.1-6.md`; testen, homepage (nl/en), handleiding (nl/en,
met nieuwe afbeeldingen van beginscherm, coach, scheidsrechter, analyse en wedstrijden op iPhone en het
beginscherm op Android) gepubliceerd. Suites: Core 399 tests, iOS-tests, Android-unittests, Worker 78 tests
en lint groen. Gecontroleerd op de iPhone 17 Pro Max-simulator (donker en licht) en de Android-emulator.

- **Ontwerpreview en steunkleur (1 november 2026, gedeeld iOS en Android).** Alle schermen bekeken in
  donker en warm licht (canvas "SquashAnalyzer ontwerpreview"); besluit Gerd-Jan: één steunkleur en één
  taak per kleur, vastgelegd in `docs/style/README.md` ("Steunkleur en kleurrollen"), `tokens.json`
  (versie 4), `.claude/ui-check.md` en `AGENTS.md`. Nieuw token `SharedColors.support` (zeegroen
  #3DBDA9, licht #1A6F63) voor goed nieuws en alles wat live is; `positive` (het groen #66C773) is
  weg. Goud alleen nog voor badges, medailles, de kroon en "afgerond"; staalblauw alleen speler 2;
  rood alleen fout. Concreet: LIVE-pil bij coach en scheidsrechter zeegroen in plaats van rood
  (`LiveShareButton`); Delen in Wedstrijden en Analyse zeegroen in plaats van staalblauw/goud;
  Analyse: "wint!" in de spelerskleur, gekozen game als gevulde oranje pil (was goud 30%), Beste
  zone/slag in gewone tekst met grijs icoon, slagbalken en -iconen grijs, Druk en Cadeautjes
  zeegroen, sectie-iconen oranje, AI-coachknop en info-advies zeegroen, focusblok oranje 12%;
  avatars zonder foto in de tekstkleur (Spelers, profiel, badges, wedstrijdstart, trend) en de
  cameraknop oranje; deelkeuzes (wedstrijd, teamwedstrijd) en kaartimport oranje in plaats van
  goud; trend: iconen oranje/grijs; LET-overlay neutraal; klokiconen grijs.
- **Scores in het ronde font.** Gamestand in de kop van coach en scheidsrechter, de scores en het
  streepje in de Analyse, de rallyklok, MATCH/GAME-klokken, de compacte scorebalk en de uitslag in
  Wedstrijden: `design: .rounded` in plaats van `.monospaced`; klokken met `monospacedDigit()`
  (alleen Apple, Skip kent het niet).
- **Beginscherm A3.** Merkheader zonder kader; de kop "Klaar om te spelen?" is weg (ook uit de
  vertalingen); tegels Scheidsrechter en Coach met `tileCard` (accent 15%) en `tileStroke` (1,5 pt
  op 70%), icoon 32; Mijn team-kaart altijd met balk (`brandCard` nu accent 7%, rand 25%, balk 7%)
  en de schakelaar "Mijn team-kaart met balk" uit Instellingen → Weergave (iOS en gedeeld;
  `HomeTeamCardStyle`/`HomeTeamCardStyleToggle` verwijderd); lijntjes tussen de menurijen 13%;
  zeegroene `LivePill` bij Competitie (een eigen teamwedstrijd met `liveId` die niet af is, iOS
  leest dat uit de teamwedstrijdopslag via `competitionLive`) en bij Wedstrijd volgen (aantal uit
  `LiveFollow.shared.following`, gelezen bij verschijnen).
- **Coach:** de laatste drie punten als lijst ("LAATSTE PUNTEN", `LastPointRow`) in het lege midden
  zolang er geen punt wordt ingevoerd, in plaats van één regel onder de knoppen.
- **Scheidsrechter:** de scorekaart van de ontvanger houdt een zichtbare rand in zijn kleur
  (rand 30%, vulling 6%; server 50%/12%).
- **Baan in warm licht:** zandkleurige vloer (`courtSand` 50%), lijnen in `courtLine` (#BF6B52),
  zones met een sterkere rand; donker ongewijzigd (`SharedColors.isLight`, `courtLine`).
- **Website en live-pagina's:** handleiding (nl/en) zonder de kop en de schakelaar, LIVE
  "zeegroen zolang je live bent", de LIVE-markering op het beginscherm; homepage (nl/en) en
  testen.html voor build 6; `live.html` en `team.html`: `--live` zeegroen (#3DBDA9 / licht #1A6F63)
  met donkere tekst en een stip in `currentColor`.

## 3.1 build 5 (geüpload 1 november 2026: TestFlight Squashteam in bètareview, Play internal, alpha, Google Group; website gepubliceerd)

Releasenotes `release-notes/3.1-5.md` en `android-3.1-5.md`; testen, homepage (nl/en), handleiding (nl/en,
met nieuwe beginschermafbeeldingen) en privacybeleid (nl/en) bijgewerkt en gepubliceerd. TestFlight build 4 is
verlopen; App Store-screenshots niet opnieuw geüpload (de scenario's tonen de teamkaart niet). Suites: Core 396
tests, iOS-tests en Android-unittests groen; Worker ongewijzigd (in de worktree geen node_modules).

- **Mijn team-kaart opnieuw ontworpen (1 november 2026, gedeeld iOS en Android).** Gerd-Jan was
  niet tevreden over de compacte kaart van build 4 en wilde de oude sfeer (de drie grote cijfers)
  terug, maar die past samen met de tegenstanderregel niet op een gewone iPhone (gemeten: 173–193
  pt ruimte op iPhone 15–17, 259 dp op Android). Ontwerp op een canvas met de oude kaart en tien
  varianten met de langste poulenaam ("Squash & Padel Centrum Zwolle 2"); gekozen zijn 3c en 3d:
  MIJN TEAM met "Competitie ›", de teamnaam met rechts de stand als badge ("8e" met STAND),
  daaronder "5 gespeeld · 37 punten"; de volgende wedstrijd als één rij: datumblok ("6" boven
  "NOV"), "Thuis ·" of "Uit ·" met de tegenstander, "Vorige keer 7-8 verloren", en rechts de stand
  van de tegenstander in dezelfde badge, omlijnd. 3d zet die rij in een getinte balk (accent 10%).
  Beide zitten erin: schakelaar **Mijn team-kaart met balk** in Instellingen → Weergave
  (`HomeTeamCardStyle.barKey`, standaard uit); de testers kiezen deze middag. Nieuw in de UI:
  `LeagueRankBadge`, `LeagueDateBlock`, `LeagueOrdinal` ("8e"/"8th"),
  `LeagueOpponentText.previousLine`, `LeagueDates.dayNumber/monthShort`. Hoogte 184 pt (3c) en
  187 pt (3d) bij de langste namen: past op iPhone 17 en Android, op iPhone 15/16 alleen als de rij
  Badges onder de home-indicator mag.
- **Team-import verwijderd (backlog S3, 1 november 2026, op verzoek van Gerd-Jan eerder dan 3.2).**
  De knop Team bij Spelers (team ophalen via een squashanalyzer.com/teams-link of een zip) is weg
  op iOS (`PlayerManagementView`) en Android (`PlayerDirectoryView`, `SharedTeamImportView`
  verwijderd), met `TeamDownloader`, `TeamLinkImporter`, `TeamImport.link(from:)`,
  `URLSessionTeamDownloader` en `HttpTeamDownloader`. Het zip-formaat (`TeamImport`,
  `TeamImportService.importTeam(zipData:)`, `RoomTeamImporter.importZip`) blijft intern voor de
  voorbeeldspelers Bob en Wim en de screenshot-scenario's. Website: de uitleg uit de handleidingen,
  het privacybeleid ("Teams via een link", "Teams op squashanalyzer.com") en de homepage gehaald;
  `docs/team-import/` naar `docs/archief/`. De teamzips onder `website/teams/` (buiten git) staan
  nog online; Gerd-Jan beslist of die weg mogen.


## 3.1 build 4 (geüpload 1 november 2026: TestFlight Squashteam in bètareview, Play internal, alpha, Google Group; website gepubliceerd)

Releasenotes `release-notes/3.1-4.md` en `android-3.1-4.md`; testen, homepage (nl/en) en handleiding
bijgewerkt. 4.0 staat uit in deze build (alleen het Sign in with Apple-entitlement zit erin).

- **Mijn team-kaart compacter (1 november 2026, gedeeld iOS en Android).** Op vraag van Gerd-Jan: het
  beginscherm paste niet meer op een gewone iPhone. De kop "Jouw team / Competitie" boven de kaart en
  de drie grote cijfers vervallen; MIJN TEAM met "Competitie ›" rechts, de teamnaam (twee regels mag),
  "Nr. 1 · 5 gespeeld · 69 punten" op één regel, daaronder Volgende en de tegenstander.
- **Speler toevoegen en bewerken: Annuleren en Opslaan bovenaan** (iOS en Android). Op Android scrolde
  het formulier niet mee en viel Opslaan onder het scherm.

## 3.1 build 3 (geüpload 31 oktober 2026: TestFlight Squashteam in bètareview, Play internal, alpha, Google Group; website gepubliceerd)

Releasenotes `release-notes/3.1-3.md` en `android-3.1-3.md`; website testen, homepage (nl/en) en handleiding bijgewerkt. Geen "met SBN afgestemd" meer in de teksten (opmerking Gerd-Jan). Inhoud: zie hieronder.

### 3.x

- **Tegenstander in het programma (T5, 31 oktober 2026, gedeeld iOS en Android).** Bij een komende
  wedstrijd in Mijn team en onder "Volgende" op de thuiskaart staat een regel als "Nr. 2 · vorige
  keer 7-13 verloren": de plaats van de tegenstander in de stand en de laatste uitslag tegen hen,
  vanuit ons team gezien. Core: `LeagueTeamSnapshot.opponent(in:)` (`LeagueOpponentInfo`,
  `LeagueResult`); een bekerwedstrijd zonder stand of een eerste ontmoeting laat weg wat er niet is.
- **Oefenpartij (C8, 31 oktober 2026, gedeeld iOS en Android).** Schakelaar "Oefenpartij" in de
  opzet van coach en scheidsrechter (niet bij een partij van een teamwedstrijd). Zo'n wedstrijd wordt
  gewoon bewaard en staat met het label OEFENPARTIJ in Afgeronde wedstrijden, maar levert geen
  badges op (ook geen carrièrebadges), telt niet in de reeksen van andere wedstrijden en niet in
  profiel en trend. Opslag zoals de notities per game: `practice-matches.json` naast de
  teamwedstrijden (`PracticeMatches`), geen SwiftData- of Room-migratie; de volledige back-up
  draagt `practiceMatchIds` (samenvoegen voegt toe, een oud bestand wist niets).
- **Opzet korter (31 oktober 2026, Gerd-Jan koos voorstel 1 + 3).** In plaats van de schakelaars
  "Onderdeel van een teamwedstrijd" en "Oefenpartij" één rij **Soort wedstrijd**: Wedstrijd ·
  Oefenpartij · Teamwedstrijd (die laatste alleen als er een teamwedstrijd klaarstaat). Best of en
  Later instappen staan ingeklapt onder **Meer opties** met een samenvatting ("Meer opties · Best of 3
  · start bij game 2"). Best of en oefenpartij worden onthouden (`setupLastBestOf`,
  `setupLastPractice`), niet bij een partij uit een teamwedstrijd. Handleidingen bijgewerkt.
- **Eigen team uitgelicht** bij "Volgende" op de thuiskaart en in het programma van Mijn team (wit en
  vet, de tegenstander gedempt).
- Releasenote-tekst: "Oefenpartij: kies in de opzet bij Soort wedstrijd voor Oefenpartij. De wedstrijd wordt
  bewaard, maar telt niet mee voor badges en je spelersprofiel." en "In Mijn team zie je bij een
  komende wedstrijd de plaats van de tegenstander in de stand en hoe het vorige keer tegen hen ging."

### 4.0 (achter de vlag, uit in 3.x)

- **Vlag `Features.shared.playerAccount`** (31 oktober 2026, Core, iOS en Android). Standaard
  uit. Aan in een 4.0-testbuild: iOS `xcodebuild … SQUASH_PLAYER_ACCOUNT=YES` (build setting →
  `Info.plist` sleutel `SquashPlayerAccount`), Android `./gradlew … -PsquashPlayerAccount=true`
  (`BuildConfig.PLAYER_ACCOUNT`). Gecontroleerd: de iPhone-build heeft `NO` resp. `YES` in
  Info.plist, de Android-build compileert in beide standen. CI draait de Android-unittests ook met
  de vlag aan. Nog geen zichtbare 4.0-code in de app.
- **Account-Worker `server/account-worker`** (31 oktober 2026, nog niet uitgerold, geen route):
  D1-schema (accounts, spelers met code en SBN-pad, apparaatsleutels, wedstrijden pending/accepted,
  awards met tombstones, blokkades), Firebase-ID-tokens controleren, insturen met apparaatsleutel
  (zelfde antwoord voor onbekende spelers, limieten per apparaat en IP, opnieuw proberen geeft geen
  dubbel verzoek), postvak gebruiken/niet gebruiken/blokkeren, eigen wedstrijden, awards samenvoegen,
  account verwijderen, dagelijks verzoeken ouder dan 90 dagen wissen. 19 tests, in CI.
- **Spelersaccount in de app, stap 1–3** (31 oktober 2026, Core, iOS en Android, alleen met de
  vlag aan). Getest tegen een lokale Worker op de iOS-simulator en de Android-emulator:
  registreren, inloggen (fout wachtwoord geeft een melding), sessie na herstart, "Dit ben ik" met
  geboortejaar (onder 16 geweigerd) en toestemming, spelerscode, postvak met Gebruiken, Niet
  gebruiken en Blokkeren, uitloggen, account verwijderen (Worker-data en Firebase-gebruiker weg).
  - Core `FirebaseAuthREST`: Firebase Authentication via de REST-API (registreren, inloggen,
    wachtwoord vergeten, bevestigingsmail, token verversen, gebruiker verwijderen, inloggen met een
    Apple- of Google-token, Apple-token intrekken). Geen Firebase-SDK, geen `skip-firebase`.
  - Core `AccountClient` voor de account-Worker en `PlayerAccount` voor de schermen. De
    refresh-token en apparaatsleutel staan in de Keychain (iOS) of versleuteld met de Android
    Keystore (`KeystoreAccountSecrets`).
  - Compact wedstrijdformaat (`AccountMatchUpload`, uit `BadgeMatchInput`, ca. 2–3 KB voor
    4 games; badges uit de kopie zijn gelijk aan die uit de wedstrijd) en uitgaande wachtrij
    `account-outbox.json` naast de teamwedstrijden. Oefenpartijen gaan nooit mee. De wachtrij
    wordt nog niet gevuld: het koppelen van spelers bij de coach komt later.
  - Instellingen → Mijn account (gedeeld scherm `SharedAccountSection`), alleen met de vlag aan.
  - Inloggen met Apple (iOS, native): sinds 1 november aan (entitlement
    `com.apple.developer.applesignin`, `SQUASH_APPLE_SIGN_IN=YES`; de knop staat alleen in Mijn
    account, dus alleen met de vlag aan). Google en Apple op Android zijn nog niet gebouwd.
- **Koppelen zonder spelerscode** (1 november 2026, op vraag van Gerd-Jan: "liever geen code die
  mensen moeten doorgeven"). Alleen met de vlag aan. Draaiboek: `docs/testplan-4.0-koppelen.md`.
  - Spelers: regel **SBN-speler** (gedeeld scherm `PlayerProfileFields`); spelers uit Mijn team
    worden vanzelf gekoppeld als de naam gelijk is (`PlayerSBNLinks`, in de instellingen zoals
    `TeamRoster`, geen SwiftData- of Room-migratie).
  - Een afgelopen wedstrijd (coach en scheidsrechter, geen oefenpartij) gaat bij het opslaan in de
    wachtrij (`AccountSending.queueFinished`): naar de SBN-speler, of als "deze naam in mijn team".
    De eigen kant van de ingelogde speler telt meteen.
  - Mijn account: geen spelerscode meer; **Naam wijzigen**; "Dit ben ik" kan ook later (één keer);
    **Uit je team → Ben jij "Gerd Lasso"? → Dat ben ik / Niet ik**. Na een claim leert de telefoon
    van de coach de koppeling (`GET /devices/links`).
  - **Stuur naar speler** op het eindscherm: een link `squashanalyzer.com/wedstrijd#<token>`;
    openen in de app voegt de wedstrijd toe (`SharedAccountClaimSheet`). De webpagina en de
    app-link (`/wedstrijd` in apple-app-site-association) staan op de branch
    `claude/wedstrijd-link-site`: publiceren pas na akkoord van Gerd-Jan.
  - Worker: migratie `0002_open_matches.sql` (open_matches, learned_links, team_key), `PATCH /me`,
    `/me/team`, `/me/claim`. Test-Worker `squash-account-test` (`[env.test]`), nep-coach
    `dev/send-match.mjs --test`, `npm run reset-test`. Build setting `SQUASH_ACCOUNT_SERVER=test`.
  - Tests: Worker 28 (9 nieuw), Core 395 (10 nieuw).
- **Ingericht door Gerd-Jan (1 november 2026):** Firebase e-mail/wachtwoord (mails in het
  Nederlands) en Apple (Services ID `com.squashanalyzer.app.signin`, sleutel `W76A7C25SX` in
  `~/.squash-keys/`), iOS-app aangemeld in Firebase; D1 `squash-account` in de EU (EEUR),
  migratie gedaan, Worker uitgerold op `account.squashanalyzer.com` (`/health` geeft ok). De
  Firebase-sleutel (Android key, geen app-beperking) gaat bij een iOS-testbuild mee als
  `SQUASH_FIREBASE_API_KEY` uit `~/.android-keys/google-services.json`.
  - Build settings: iOS `SQUASH_ACCOUNT_SERVER` (`local` = de Mac), `SQUASH_FIREBASE_API_KEY`,
    `SQUASH_APPLE_SIGN_IN`; Android `-PsquashAccountServer=local` (de Firebase-sleutel komt uit
    google-services.json). Lokaal testen: `npm run local` in `server/account-worker`.
  - 24 nieuwe Core-tests (ook in Kotlin), 1 Android-test voor de Keystore-opslag.

## 3.1 build 2 (geüpload 31 oktober 2026: TestFlight Squashteam in bètareview, Play internal, alpha, Google Group)

Build 1 staat alleen op Play; de iPhone-upload van build 1 strandde op de nieuwe Apple-
licentieovereenkomst, dus iOS begint bij build 2. Releasenotes: `release-notes/3.1-2.md` en
`release-notes/android-3.1-2.md`. Op vraag van Gerd-Jan zit de gebruikstelling er nu in
(branch `claude/gebruikstelling-3.1` gemerged; een push naar `main` rolt de Worker uit).

- **Anonieme dagelijkse gebruikstelling (27 oktober 2026, iOS en Android, live-server)**: op
  vraag van Gerd-Jan, voorstel en besluit in `docs/voorstel-gebruikstelling-app.md`. De app
  meldt hooguit één keer per dag `POST /api/app/day` met platform, versie, taal en welke delen
  die dag gebruikt zijn (coach, scheidsrechter, analyse, competitie), plus éénmalig "eerste
  melding" van een installatie; geen apparaat-ID of tijdstip. Core `AppUsage` (dag en gemelde
  delen in UserDefaults, mislukt = volgende keer opnieuw, 404 = klaar), alleen release-builds
  melden. Schakelaar "Anoniem gebruik tellen" (standaard aan) in Instellingen onder Live, op
  beide platforms. Worker: eigen tabel `app_days` in `StatsCounter`, `appRows` in
  `GET /api/stats`, limiet 20 per IP per minuut. Weekrapport: blok App-gebruik.
  `PrivacyInfo.xcprivacy`: Productinteractie (Analyse, niet gekoppeld). Nog te doen bij de
  release: privacytekst op de website, App Privacy in App Store Connect en Data safety in Play
  Console (zie het voorstel). Releasenote: "Nieuw in Instellingen: Anoniem gebruik tellen. Eén
  keer per dag meldt de app zonder naam of apparaat-ID dat hij gebruikt is, zodat we zien hoe
  de app gebruikt wordt. Je kunt het uitzetten."
- **Platform bij live en teamwedstrijd** (commit van de branch `claude/gebruikscijfers-app`
  overgenomen): zie het punt hieronder.


## 3.1 build 1 (31 oktober 2026, alleen Play)

Releasenotes: `release-notes/3.1-1.md` en `release-notes/android-3.1-1.md`. Website: 3.1-sectie op
de homepage (nl en en), testen.html met "Nieuw in 3.1", handleidingen bijgewerkt (club zoeken,
eenvoudig coachen, Sluiten, scheidsrechterwedstrijd openen, tegenstanders, Instellingen →
Coachen).


- **Competitiekaart en rondleiding: "Zoek je club" (31 oktober 2026, iOS en Android)**: de
  kaart "Speel je competitie bij SBN?" op het beginscherm en de Competitie-pagina van de
  rondleiding zeggen niet meer "vul je teamlink in" maar "zoek je club en kies je team"; de knop
  heet "Zoek je club" en opent Instellingen met Mijn team al opengeklapt (`opensTeam`). De link
  "Waar vind ik die?" op de kaart is weg (in Instellingen staat hij nog). Android-test
  `TeamPromptScreenTest` aangepast.

- **SBN: club zoeken en namen van de tegenstander (31 oktober 2026, iOS en Android, gedeelde
  schermen)**: op vraag van Gerd-Jan, afgestemd met SBN. Alleen openbare pagina's van
  sbn.toernooi.nl, er gaat niets terug.
  - *Teamlink via club en team*: Instellingen → Mijn team heeft "Zoek je club"
    (`LeagueClubFinder`): typ minstens 3 letters, kies de club, tik je team; de link wordt
    opgeslagen. Plakken van een link blijft kunnen. Core: `LeagueTeamFetcher.searchClubs`
    (POST `LeagueHome/DoSearch`), `teams(of:)` (de tab "Teams" van de club,
    `club/<n>/GetTabContent/teams`, alleen met `X-Requested-With: XMLHttpRequest`; daarvoor is
    `LeaguePageLoader.getFragment` erbij op iOS en Android), parsers `clubs` en `clubTeams`.
  - *Seizoen vast*: gekoppeld aan SBN Competitie 2026-2027 (`LeagueSeason.leagueID`). **Vóór
    de nieuwe competitie (september 2027) het ID vervangen** (https://sbn.toernooi.nl/find/league).
  - *Spelers van de tegenstander*: bij een teamwedstrijd uit het programma van Mijn team zoekt
    de app de tegenstander op in de poulestand, haalt die teampagina op en toont de spelers als
    knopjes onder "tegenstander" in de partij (`LeagueOpponent`, `LeagueOpponentStorage`:
    bewaard op de telefoon, na een dag opnieuw opgehaald, zonder verbinding de bewaarde namen).
    Een tegenstander buiten de poule (beker) of een zelf ingevulde teamwedstrijd: typen zoals
    altijd.
  - Tests: `LeagueLookupTests`; de live-test `TeamLinkLiveTests` (met `SBN_LIVE_TEAM=1`) zoekt
    All Inn Squash, vindt team 7, de tegenstander en zijn spelers (geslaagd op 31 oktober).
  - Releasenote: "Mijn team instellen gaat nu zonder link: zoek je club en tik je team. In een
    teamwedstrijd kies je de spelers van de tegenstander met één tik."

- **Eenvoudig coachen (31 oktober 2026, iOS en Android, gedeelde schermen)**: op vraag van
  Gerd-Jan na de competitie-avond (`docs/voorstel-simpel-coachen.md`). Per punt alleen wie
  en waar: tik op de score, dan direct op de baan. Instellingen → Coachen: Uitgebreid ·
  Eenvoudig (`CoachInputMode`, `@AppStorage("coachInputMode")`, standaard Uitgebreid); de
  eerste keer dat Coach opent vraagt een pop-up "Hoe wil je coachen?" (`CoachInputModePrompt`,
  eenmalig via `coachInputModeAsked`). Core: nieuw punttype `PointType.rally` ("Rally",
  titel "Punt"): zone ja, slag nee; telt als aanvallend punt (`PointType.isAttacking`) voor
  beste zone, `ZoneProfile` en het zone-advies, niet als winner. Een wedstrijd houdt zijn
  manier (`Match.isSimpleInput`, `inputMode(setting:)`), ook als de instelling halverwege
  verandert. Badges: `recordsPointTypes` is uit bij een eenvoudige wedstrijd (geen "zonder
  fouten"-badges). Analyse: uitleg bovenaan; slagen, punttypes, volleys en "Beste slag"
  verborgen. Geen schemawijziging (punttype is al tekst). Let op: een oudere Android-build
  kan een wedstrijd met `Rally`-punten niet openen (Room weigert een onbekend punttype); alleen
  relevant bij teruggaan naar een oudere build, een back-up zet hem daar om naar Winner.
  Tests: `SimpleCoachTests`. Getest op iOS-simulator en Android-emulator (pop-up, instelling,
  een game van 11-4, analyse en coachkaart). Nog niet: de handleiding op de website.
  - Releasenote: "Nieuw: eenvoudig coachen. Tik alleen wie het punt maakt en waar op de baan;
    de analyse laat zien waar punten gewonnen en verloren worden. Kies in Instellingen →
    Coachen tussen Uitgebreid en Eenvoudig."

- **Bevindingen competitie-avond 30 oktober (31 oktober 2026, iOS en Android, gedeelde
  schermen)**: op vraag van Gerd-Jan.
  - *Groot lettertype / schermzoom* (Galaxy A57: het veld was een niet aan te tikken
    postzegel en de punttypes pasten niet): de tekstgrootte was al begrensd
    (`FontScaleCap`, 1.3), Samsung-schermzoom niet. Coach toont nu tijdens het invoeren van
    een punt een compacte scorebalk (`CompactScoreBar`) in plaats van het grote scorebord als
    het scherm lager is dan 740 punten (`CoachScoringView.compactEntryHeight`; alle huidige
    iPhones zitten erboven, een iPhone SE en een telefoon met grote schermzoom eronder). De
    punttypes, foutsoorten en slagen scrollen als ze niet passen (`FitOrScroll`) en het veld
    is minstens 300 punten hoog (dan scrollt het). Smaller dan 380 punten verdwijnt de titel
    "Coach" (hij viel over LIVE) en de regel met rallyklok en instructie mag twee regels hoog
    worden. Getest op de emulator met A57-scherm, lettergrootte 1.3 en density 504.
  - *Sluiten na een afgeronde coachwedstrijd*: de eindkaart had alleen "Nieuwe wedstrijd";
    er staat nu ook "Sluiten" onder (terug naar Home, met de vraag om de teamwedstrijd te
    koppelen op een competitiedag), zoals bij de scheidsrechter.
  - *Afgeronde wedstrijden*: een scheidsrechterwedstrijd was niet aan te tikken (en ze staan
    bovenaan, dus het leek alsof de lijst niets deed). Nu opent hij een overzicht
    (`RefereeMatchDetailView`): uitslag, per game de stand, tijd, alle rally's als
    gekleurde strook, langste reeks en strokes, met Delen. Core: `MatchShareReport.minutesText`
    is publiek.
  - Releasenote: "Op telefoons met grote tekst of schermzoom past het invoeren van een punt
    weer: het scorebord wordt even één regel, zodat het veld en alle keuzes passen. Na een
    coachwedstrijd kun je nu ook gewoon Sluiten, en scheidsrechterwedstrijden in Afgeronde
    wedstrijden zijn aan te tikken voor een overzicht per game."

- **Gebruikscijfers van de live-dienst (23 oktober 2026, live-server; app-kant op branch
  `claude/gebruikscijfers-app`)**: op vraag van Gerd-Jan (`docs/voorstel-gebruikscijfers.md`).
  De Worker telt per dag hoe vaak een livewedstrijd en een live teamwedstrijd gestart worden en
  hoe vaak kijkers en volgers op het vergrendelscherm verbinden, met land en regio (uit
  `request.cf`), taal, platform, bij een teamwedstrijd de club (thuisteamnaam zonder
  teamnummer) en apart voor de testspelers (Bob én Wim, of Bombardino of Whiskey, of een team
  met "test"/"voorbeeld"). Geen namen, sessie-ids, IP-adressen of tijd fijner dan een dag.
  Nieuw Durable Object `StatsCounter` (migratie v3), `GET /api/stats` alleen met de secret
  `STATS_KEY`. Worker-tests: `test/stats.test.js` (71 tests groen op 23 oktober). Privacytekst
  (nl en en) uitgebreid onder "Technische verzoekgegevens". De app stuurt bij het starten van
  live en van een teamwedstrijd het veld `platform` ("ios"/"android") mee naast `lang`
  (`AppPlatform.current` in Core, `LiveSnapshot.platform`, `TeamLiveHeader.platform`;
  achterwaarts compatibel, een oudere app telt als "unknown"). Geen zichtbare wijziging in de
  app; geen releasenote nodig.

## 3.0 build 6 (geüpload 22 oktober 2026)

De laatste testversie vóór de productierelease van 3.0. TestFlight (Squashteam, notes
`release-notes/3.0-6.md`, bètareview) en Google Play (internal, alpha, Google Group testers,
versionCode 3000600, R8-mapping; notes `release-notes/android-3.0-6.md`). App Store-screenshots
vernieuwd (donker, met het potloodje), handleidingsafbeeldingen opzet/coach/scheidsrechter
vernieuwd, testen.html en nieuws bijgewerkt. Play-productietoegang was al toegekend.
**Stand 23 oktober 2026: iOS 3.0 (deze build) staat in de App Store** (gezien op de
storepagina); de Android-productierelease van deze build is op 22 oktober ingediend en wordt
beoordeeld.

- **Best of 1, 3 of 5 in de wedstrijdopzet (22 oktober 2026, iOS en Android, gedeeld
  scherm)**: op vraag van Gerd-Jan (`docs/backlog-2026-10-21.md`, N2), ondanks de feature
  freeze. In de opzet van Coach en Scheidsrechter staat onder "Wie serveert eerst?" de keuze
  "Best of" 1 · 3 · 5 (standaard 5), in de stijl van de serveerkeuze. Bij best of 3 is de
  wedstrijd na twee gewonnen games afgelopen (uitslagkaart, analyse, badges, deeltekst
  "best of 3" en livepagina volgen); best of 1 verbergt "Later instappen?" en bij best of 3 kan
  een speler hooguit 1 game voorsprong hebben. Een partij van een teamwedstrijd blijft best
  of 5 (de keuze verdwijnt zodra "Onderdeel van een teamwedstrijd" aanstaat). Core:
  `Match.bestOf` is nu een `var` met `bestOfOptions` en `validBestOf` (een onbekende waarde
  wordt 5); `setupMatch(bestOf:)`; de scheidsrechter geeft de keuze door aan `RefereeMatch`.
  Opslag: SwiftData (V7 had het veld al, geen migratie), Room en de back-up droegen `bestOf`
  al mee; `SavedMatch.toMatch` en Room's `restore` zetten hem nu ook terug (Room weigerde tot
  nu alles behalve 5). Oudere builds en de livepagina begrijpen een andere waarde al. Tests:
  `BestOfTests`. Handleidingen (nl en en) bijgewerkt.
  - Releasenote: "Training of een korte partij? Kies in de opzet Best of 1, 3 of 5; bij best
    of 3 is de wedstrijd na twee gewonnen games klaar."

- **Namen aanpassen in een lopende wedstrijd (21 oktober 2026, iOS en Android, gedeelde
  schermen)**: op vraag van Gerd-Jan (`docs/backlog-2026-10-21.md`, N1), ondanks de feature
  freeze. Coach: een potloodje rechts onder het scorebord (naast de rally-timer en de
  instructie); Scheidsrechter: tik op de regel met de namen en de games boven de scores (met
  een potloodje). Beide openen het gedeelde blad "Namen aanpassen" (`PlayerNamesEditor`) met
  twee velden in de stijl van de wedstrijdopzet, Annuleren en Bewaar. Core: `Match.rename` en
  `RefereeMatch.rename` (spaties eraf, leeg wordt weer de standaardnaam; alle gespeelde games
  krijgen de nieuwe namen, dus analyse, advies en deeltekst volgen). Een speler die via Kies
  speler gekozen is blijft alleen gekoppeld zolang de naam dezelfde is: een andere naam laat
  het id en de coachingfocus los, dezelfde regel als in de wedstrijdopzet; het blad zegt dat
  erbij als er een gekozen speler in de wedstrijd zit. Opslaan loopt via de bestaande
  `onMatchChanged` (SwiftData, Room, scheidsrechter-UserDefaults) en de live-update stuurt de
  namen mee (livepagina, vergrendelscherm, Dynamic Island). Niet mee: de labels op de live
  teampagina komen uit de opstelling van de partij (`TeamLive.bind`), niet uit de wedstrijd.
  Na afloop van de wedstrijd is het potloodje weg (de uitslagkaart dekt het scherm). Tests:
  `PlayerRenameTests`. Handleidingen (nl en en, iPhone en Android) bijgewerkt.
  - Getest en gemergd op de Mac op 22 oktober 2026: Core-suite met Skip (318 tests, ook in
    Kotlin), iOS-tests, Android unit-tests en debug-APK, Worker-tests en lint groen. Eén fout
    in de nieuwe test gecorrigeerd (de live-snapshot toont alleen voornamen, dus "Speler 2"
    wordt daar "Speler"). UI-check op iPhone 17 Pro Max-simulator en Android-emulator in licht
    en donker: coach-potloodje, scheidsrechter-namenregel en het blad zien er op beide
    platforms gelijk uit; naam aanpassen met LIVE aan, Annuleren, leeg veld → standaardnaam en
    de nieuwe naam na afsluiten en Hervatten (SwiftData en Room) kloppen. Niet gecontroleerd:
    de livepagina en het vergrendelscherm met een echte meekijker.
  - Releasenote: "Een naam verkeerd ingevuld? Tik tijdens de wedstrijd op het potloodje
    (Coach) of op de namen boven de scores (Scheidsrechter) en pas hem aan; de stand blijft
    staan."

## 3.0 build 5 (geüpload 21 oktober 2026)

TestFlight (groep Squashteam, bètareview ingediend) en Google Play (internal,
alpha, Google Group testers; met R8-mapping). UI-check vooraf gedraaid (één
bevinding, hersteld: "Player 1" in de Engelse wedstrijdopzet). Website
(handleidingen, testen.html, nieuws) gepubliceerd. Releasenotes:
`release-notes/3.0-5.md` en `release-notes/android-3.0-5.md`.

- **Competitiewedstrijd op het vergrendelscherm, ontwerp B (20 oktober 2026, op `main` sinds
  commit 51cad99, in build 5)**:
  iPhone en Android 9–15. Tijdens de avond bovenaan groot de partij die nu bezig is
  ("● E3 · bezig", "games 1–1", de spelers met foto en de punten in het midden, een
  gouden stip bij wie serveert; tussen games "pauze"), twee banen tegelijk als twee
  regels, en tussen partijen de volgende partij ("E3 · inspelen" met de spelers, of
  "Volgende partij · E3"). Daaronder een strook E1–E4 (uitslag in de kleur van de
  winnaar, "bezig", "w.o."/"opgave", grijs "–"). Na afloop de vier uitslagen als regels.
  De balk onderin, het Dynamic Island (compact en minimaal) en de Android-titel en -chip
  tonen nu **partijen** in plaats van games (SBN: partijen eerst); Android 16: "E3 bezig:
  Bas 7–5 Tim (1–1) · games 6–4", na afloop "Uitslag · partijen 3–1 · games 9–6". De
  live-server stuurt in de teampush nu ook `server` mee voor een partij in een rally
  (achterwaarts compatibel; oudere apps negeren het). Debug: `-LiveActivityDemo team`,
  `team-pause`, `team-two`, `team-next`, `team-finished`; Android `--es team
  spel|pauze|twee|tussen|uitslag`.
  - Releasenote: onderdeel van "Nieuw ontwerp live score" in `release-notes/3.0-5.md`.

- **Engelse variant en Instellingen → Taal (21 oktober 2026, iOS, Android, live-server en
  website, Gerd-Jan)**: Nederlands blijft de brontaal en leest precies als voorheen; een
  telefoon die niet op Nederlands staat (ook Duits of Frans) krijgt Engels. In Instellingen
  staat een rij **Taal** met Telefoon / Nederlands / English voor de hele app, het
  vergrendelscherm en de meldingen (sleutel `appLanguage`; op Android zet de app ook zijn
  eigen taal via `AppCompatDelegate.setApplicationLocales`). Mechanisme: Core via `L10n`
  met `en.lproj` (de Nederlandse tekst is de sleutel), UI-package, iPhone-app en widget via
  `Localizable.xcstrings` met een nl- én en-waarde per sleutel, Android-hostteksten via
  `values/` en `values-en/` (`HostLocale`). De live-server krijgt `lang` mee voor de
  alertteksten en het linkvoorbeeld; de website heeft `/en/` met Engelse handleidingen.
  Uitleg en woordenlijst in `docs/i18n.md`. Daarna op 21 oktober: iPhone-alerts, menu's en
  knoppen volgen ook de keuze (via `appText`), Android-meldingen vóór Android 13 ook
  (`HostLocale` leest de keuze), en de iOS-testsuites zetten Nederlands vast zodat ze ook
  op een Engelse simulator groen zijn.
  - Releasenote: in `release-notes/3.0-5.md` en `release-notes/android-3.0-5.md`.
- **Dubbele voornamen in een teamwedstrijd (21 oktober 2026, iOS, Android en server,
  Gerd-Jan)**: live, op het vergrendelscherm en in de meldingen blijft het de voornaam,
  maar heeft een andere bekende speler dezelfde voornaam (in de teamwedstrijd of in Mijn
  team), dan komt de eerste letter van de achternaam erbij, zonder tussenvoegsels: "Paul S",
  "Paul R", "Niels G" (`LiveNames` in Core; twee letters als ook die gelijk is). De server
  laat alleen zo'n letter door, nooit een hele achternaam.
- **Competitie op het vergrendelscherm: teamnamen en speelvolgorde (21 oktober 2026, iOS en
  Android, Gerd-Jan)**: een teamnaam staat er volledig tot en met 16 tekens; langer zonder
  Squash/Sportcity ("Squash Utrecht 11" → "Utrecht 11"), en met komma of & het eerste deel
  plus teamnummer ("Sluipers, RLT & SV De 1" → "Sluipers 1"); `TeamNameShortener` (iOS) en
  `TeamNames` (Android). De volgende partij volgt de SBN-speelvolgorde E4, E2, E1, E3; de
  strook en de regels blijven E1–E4. De supporterspagina zet "Volgende partij" bij dezelfde.
- **"Nieuw in 3.0" en de badgereset-melding (20 oktober 2026, iOS en Android, keuze
  Gerd-Jan)**: bij de eerste start van 3.0 krijgt iedereen (nieuw, 2.0 en testers) één
  blad met vijf nieuwe dingen (`WhatsNew` in Core, `SharedWhatsNewView`). "Aan de slag"
  slaat de rondleiding over, "Rondleiding" toont hem in hetzelfde scherm; daarna is geen
  van beide nog vanzelf te zien. Daarna, vanaf de badgereset, één blad: "Badges beginnen
  opnieuw" met Pionier voor wie badges van vóór de start had (`TestDataCounts.earlierBadges`),
  en de opruimvraag als er iets op te ruimen is (anders alleen BEGREPEN). Rondleiding:
  Competitie noemt de teamwedstrijd E1–E4, Delen het vergrendelscherm. Getest op iPhone
  17 Pro Max (simulator) en de Android-emulator; de badgereset-melding alleen in unit tests
  (geen gegevens van vóór de start op die toestellen).
  - Releasenote: in `release-notes/3.0-5.md` en `release-notes/android-3.0-5.md`.
- **Lange namen op Scheidsrechter en Coach (18 oktober 2026, gedeeld scherm, gemeld door
  Gerd-Jan op zijn A13)**: de gamestand bovenin staat nu altijd in het midden (elke naam
  krijgt de helft van de ruimte en wordt zo nodig afgekapt), en de naam boven een
  scorekolom breekt over twee regels in een vaste hoogte in plaats van over de rand te
  lopen (Android negeert `minimumScaleFactor`). Op de live score (iPhone) heeft het
  games-vakje van speler 2 nu een blauwe rand.
  - Releasenote: in `release-notes/3.0-5.md` en `release-notes/android-3.0-5.md`.
- **Badges op 0 bij de release en Pionier (18 oktober 2026, iOS, Android en website/kaart)**:
  vanaf `BadgeSeason.start` (vrijdag 23 oktober 2026, 00:00) tellen badges en
  wedstrijden van daarvoor niet meer mee; kaarten met badges van daarvoor krijgen Pionier
  (Speciaal, niet in de 37). Eenmalige vraag "Testgegevens opruimen" met een schakelaar
  per groep, na een volledige back-up. Handleidingen bijgewerkt (website nog publiceren).
  Zie de backlog en ARCHITECTURE.md.
  - Releasenote: in `release-notes/3.0-5.md` en `release-notes/android-3.0-5.md`.
- **Voorbeeldspelers heten Bob en Wim (18 oktober 2026, iOS en Android)**: nieuwe namen en
  foto's in `voorbeeldspelers.zip`; Bombardino en Whiskey waren drankjes met foto's van
  alcohol, wat niet past bij de leeftijdsvragen in de stores. Alleen nieuwe installaties
  (en 2.0-gebruikers die updaten) krijgen ze; testers houden Bombardino en Whiskey. De
  voorbeeldspelers werken een bestaande speler met dezelfde naam niet meer bij
  (`addOnly`), zodat een echte Bob of Wim zijn eigen foto houdt. Handleidingen bijgewerkt
  (website nog publiceren).
  - Releasenote: geen (testers merken het niet).
- **Live score in een nieuw ontwerp (18 oktober 2026, iPhone en Android 9–15)**: gekozen
  door Gerd-Jan uit drie varianten naast de LiveScore-kaart. Wedstrijd: de spelers links
  en rechts (foto of letter met een ring, de stip van wie serveert op de foto, de naam
  eronder), de stand groot in het midden met LIVE en de status erboven en de games
  eronder, en een balk onderin met het vergrootglas en "SquashAnalyzer", de gespeelde
  games en (iPhone) de speeltijd. Competitie: E1–E4 elk op een eigen regel, en in de balk
  onderin het vergrootglas, de teamnamen met de games per team en LIVE. Vervangt
  "SquashAnalyzer rechtsboven" van 16 oktober (nooit geüpload). Android 16 en nieuwer
  toont een Live Update van het systeem; daar mag geen eigen ontwerp in en verandert
  niets. Het Dynamic Island blijft zoals het was. Debug: `-LiveActivityDemo team` en
  `team-finished` tonen een teamwedstrijd op het vergrendelscherm van de simulator.
  Daarna (18 oktober, voorstel B na Gerd-Jans schermafbeelding met "Squash Delft 8" en
  "All Inn Squash 8"): in de competitiebalk een rode stip naast het vergrootglas in plaats
  van de LIVE-pil, zodat lange teamnamen volledig passen (ze mogen iets krimpen), en een
  partij die nog niet bestaat toont "nog niet begonnen" in plaats van tweemaal de teamnaam.
  Op Android breken namen niet meer af bij een spatie of streepje (bijvoorbeeld "Gerd-Jan").
  - Releasenote: in `release-notes/3.0-5.md` en `release-notes/android-3.0-5.md`.
## 3.0 build 4 (geüpload 16 oktober 2026)

TestFlight (groep Squashteam, door Apple meteen goedgekeurd; 3.0 (3) verlopen)
en Google Play (intern, alpha, Google Group testers; met R8-mapping). App
Store-screenshots vernieuwd, website (handleiding Wedstrijd volgen,
privacybeleid) gepubliceerd. Live-server met push-geheimen sinds 16 oktober.
Gegevensveiligheid in Play bijgewerkt (Apparaat- of andere ID's) en ter
beoordeling ingediend; het App Store-privacylabel hoefde niet te veranderen.

- **Dezelfde pictogrammen op iPhone en Android (11 oktober 2026)**: de rondleiding en de
  starttegels toonden op de iPhone SF Symbols en op Android Material-iconen, met een andere vorm
  van de fluit, het klembord, de spelers, de beker, het deel-pictogram en de medaille. Die zes tekent de app nu
  zelf als lijnicoon (`OutlineIcon`, 24-raster, in de stijl van de sticker), op beide platforms
  gelijk. Ze gelden overal waar die namen staan: rondleiding, beginscherm, kopjes in Afgeronde
  wedstrijden, Coachkaart- en deelknoppen. De verschuiving van het deel-pictogram in de rondleiding
  en de losse Apple-fluit zijn weg.
- **Live score op je vergrendelscherm (15–16 oktober 2026, bonus voor 3.0, besluit
  Gerd-Jan)**: wie niet bij de wedstrijd is, tikt op de kijkpagina (`/l/…` of `/t/…`) op
  *Volg op je vergrendelscherm* of plakt de link bij de nieuwe menurij *Wedstrijd volgen* op
  het beginscherm (`SharedLiveFollowView`). De live-server stuurt na elke update een push
  (APNs `liveactivity` of een FCM-databericht, `server/live-worker/src/push.js`), dus de app
  hoeft niet open. iPhone: Live Activity op het vergrendelscherm en in het Dynamic Island in
  de stijl van de live-ticker (foto of beginletter, games als getal, gamechips,
  GAMEBAL/MATCHBAL, pauze en AFGELOPEN). Android 16+: Live Update (chip in de statusbalk,
  uitgelichte melding met knop Stoppen); Android 9–15: doorlopende melding met de
  tickerlayout als je hem uitklapt. Teamwedstrijden (Competitie): teamscore in het midden en
  E1–E4 met foto, lopende stand en beslist partijen. Meldingen met geluid bij een gewonnen
  game en de uitslag (teamwedstrijd: per beslist partij en de einduitslag), nooit per rally;
  schakelaar *Melding bij elke game* in Instellingen, standaard aan. Alleen iPhone: de eigen
  wedstrijd op het vergrendelscherm, schakelaar *Stand op vergrendelscherm*, standaard aan.
  Foto's alleen als de scorer *Foto's van de spelers meesturen* aan heeft; bij een
  teamwedstrijd gaan ze nu per partij naar de server (`PUT /api/team/:id/partij/:slot/photos`).
  Push-token en foto's staan tijdelijk op de live-server (EU-jurisdictie) en gaan weg met de
  wedstrijd (2 uur na de laatste update). Details, tests en open punten:
  `docs/plan-live-vergrendelscherm.md`. Voor de upload: privacytekst
  (`website/privacy.html`, nog niet gepubliceerd) en de formulieren in de stores, zie
  "Vóór de upload van 3.0 build 4" in `docs/opleveren-en-hosting.md`.
  Releasenote: "Nieuw: de live score op je vergrendelscherm. Tik op de kijkpagina op Volg op
  je vergrendelscherm of plak de link bij Wedstrijd volgen; de stand loopt mee, ook met de app
  dicht, met een melding bij elke game en de uitslag (uit te zetten in Instellingen). Ook voor
  teamwedstrijden. Samsung: zet de meldingsstijl op het vergrendelscherm op Details."
- **Android-release met R8 (16 oktober 2026)**: de release-build wordt verkleind en vermomd
  (`isMinifyEnabled`, `isShrinkResources`, keep-regels in `Android/app/proguard-rules.pro`),
  naar aanleiding van de Play-melding over codeoptimalisatie. Universele release-APK 81,0 →
  27,4 MB, .aab 28,8 → 23,0 MB; `scripts/play_upload.py` uploadt de mapping mee. Zie "R8 in
  de release-build" in `docs/android-port.md`. Releasenote (alleen Android, kort): "De app is
  ook veel kleiner."
- **Releasenotes 3.0 build 4 (16 oktober 2026, klaargezet)**: `release-notes/3.0-4.md` en
  `release-notes/android-3.0-4.md` (490 tekens), met het verhaal van "de bonus" (meneer
  Steenks aan de bar bij All Inn). Het buildnummer is nog niet opgehoogd en er is niets
  geüpload.

## 3.0 build 3 (geüpload 12 oktober 2026)

TestFlight (groep Squashteam, bètareview aangevraagd; build 2 is daarbij verlopen) en Google Play
(intern, alpha, Google Group testers), versionCode 3000300. Releasenotes: `release-notes/3.0-3.md`
en `release-notes/android-3.0-3.md`, met de nadruk op de input van de testers. App Store-screenshots
vernieuwd; het oude concept 2.2 in App Store Connect heet nu 3.0 (nog niet ingediend).

- **iPhone: overal dezelfde Instellingen (12 oktober 2026)**: het tandwiel bij Coach en
  Scheidsrechter opende op de iPhone het gedeelde (Android-)scherm, zonder iCloud-back-up en met de
  Android-handleiding en "Android" als versie in de feedbackmail. Nu opent het overal het eigen
  iPhone-scherm (`SettingsContext.ownScreen`, `SettingsSheet`); Android houdt het gedeelde scherm.
- **Tandwiel ook bij Scheidsrechter (12 oktober 2026)**: rechtsboven in het scheidsrechterscherm
  staat nu Instellingen, op dezelfde plek als bij Coach en op het beginscherm (altijd het laatste
  icoon in de hoek; delen staat ervoor). De titel krimpt mee in plaats van over LIVE te vallen. De
  screenshotscenario's tonen dezelfde knoppen als de echte schermen.
- **Kop van het beginscherm (12 oktober 2026)**: het tandwiel staat rechtsboven in de hoek, het logo
  is groter (72 pt) en even hoog als het tekstblok ernaast; SquashAnalyzer, de zin en de tagline
  staan gecentreerd. De kop staat in een kader zoals de andere blokken (zonder vulling, zodat het logo op
  de achtergrond blijft), met gelijke ruimte boven en onder de zin.
- **Knoppen oranje, goud alleen voor badges en winnaars (12 oktober 2026)**: Analyse, Coachkaart
  en Deel score na een game, START GAME, de knoppen bij Spelers en bij het importeren van een team
  en Deel kaart waren goud; nu in de nadrukkleur, zoals de rest van de app.
- **Website en handleiding klaar voor 3.0 build 3 (12 oktober 2026, nog niet gepubliceerd)**:
  handleiding iPhone en Android bijgewerkt (rondleiding, Analyse, Coachkaart, notitie, service en
  return, Competitie zoals in build 2, weergave), alle schermafbeeldingen opnieuw (donker, 9:41),
  nieuwe afbeeldingen voor Coachkaart en rondleiding; homepage met nieuwsblok voor 3.0 en nieuwe
  hero-afbeeldingen (`website/screenshots/`, buiten git, staan in de hoofdmap klaar); testpagina
  bijgewerkt; iconenlettertype van de website nu omtrek (FILL 0). In de app: de uitleg over de
  winnaar van een teamwedstrijd volgt nu het reglement (meeste partijen eerst), en Afgeronde
  wedstrijden en Instellingen noemen Scheidsrechter vóór Coach.
- **Iconen als omtrek, overal (12 oktober 2026)**: alle iconen in de app zijn nu lijniconen, zoals
  op de sticker, op iPhone en Android, licht en donker (`AppSymbol`: op Apple het symbool zonder
  ".fill", op Android Material "Outlined"). *Analyse* heeft overal het vergrootglas, *Coachkaart*
  en alles van coachen het klembord, *Scheidsrechter* overal de fluit (ook in Afgeronde
  wedstrijden). De fluit is op iPhone als omtrek getekend (`WhistleOutline`).
- **UI-check, de rest (12 oktober 2026)**: de gekozen servicekant ("Rechts") was in licht vaag
  (een uitgeschakelde knop wordt op iOS doorzichtig getekend); de ontvanger is in licht minder
  vaag; in Afgeronde wedstrijden zijn filter, "Bekijk analyse" en de kopjes oranje in plaats van
  goud; bij Badges verdiend staat de naam boven de medailles (werd afgekapt); knoppen met grote
  tekst op Android krimpen in plaats van tegen de rand te lopen. Nagelopen: Android donker en
  grote tekst, Instellingen, Spelers en Competitie.
- **Volgorde van de sticker: Scheidsen · Coachen · Delen (12 oktober 2026)**: de rondleiding
  (drie thema's op het eerste scherm, daarna Scheidsrechter vóór Coach), de inleidende zin, de
  handleiding (Scheidsrechter vóór Coach), de introzin op de website en de twee tegels op het
  beginscherm (Scheidsrechter links) volgen nu die volgorde. De handleidingfoto's van het
  beginscherm tonen nog de oude volgorde: vernieuwen bij de volgende build.
- **Rondleiding bijgewerkt (12 oktober 2026)**: het eerste scherm toont de drie thema's
  (Coach, Scheids, Deel) met de iconen van het beginscherm. Coach noemt teamgenoot, analyse en
  coachkaart; Scheidsrechter heeft de fluit, Kies speler het spelersicoon, Competitie de beker en
  delen via WhatsApp; de laatste pagina heet *Delen* (teamgenoten en supporters op de hoogte
  houden) en het deelicoon staat nu in het midden van de cirkel. Geen nieuwe rondleidingsversie:
  wie hem al zag, krijgt hem niet opnieuw.
- **UI-check 12 oktober, Android licht**: kaarten en tegels kregen een lavendelzweem
  (`RoundedRectangle().fill(...)` in een `.background` tekent op Android over een
  Material-oppervlak). Alle 34 plekken zijn nu `.background(kleur).clipShape(...)`, en de lichte
  kaartkleur is een vaste kleur in plaats van doorzichtig wit.
- **Eén naam: Analyse (12 oktober 2026)**: het scherm heette "Coach dashboard" terwijl de
  knoppen erheen *Analyse* en *Bekijk analyse* zeggen. De titel is nu *Analyse*, ook in de
  handleiding.

- **Na de eerste test van coachkaart en notities (12 oktober 2026)**: na een game staan
  *Analyse*, *Coachkaart* en *Deel score*. De coachkaart opent op de speler uit Mijn team
  (bij geen of allebei: de eerstgenoemde; `CoachCard.focus`). Het potlood in het coachscherm
  is weg (het deed niets en opende de notitie pas na de game); notities alleen via het
  dashboard. *Service en return* eenvoudiger: % gewonnen op eigen service en op die van de
  tegenstander, vanaf game 2 omhoog/omlaag ten opzichte van de vorige game, en het
  percentage over de wedstrijd tot en met die game.
- **Notitie per game en service/return (12 oktober 2026, C3 en C4; in build 3, door Gerd-Jan
  bekeken)**: via *Notitie* in het dashboard (ook achteraf) schrijf of dicteer je per game wat je opviel. De notitie staat in het dashboard
  en op de coachkaart, niet in gedeelde teksten. Opslag in `game-notes.json` naast de
  teamwedstrijden (`GameNotes`, geen databasemigratie) en in de back-up (`FullBackup.gameNotes`,
  optioneel, formaat 4). In het dashboard nieuw: *Service en return*, rally's gewonnen op eigen
  service en op die van de tegenstander (`ServiceReturnStats`).
- **Coachkaart (12 oktober 2026, eerste versie om te ervaren; in build 3, door Gerd-Jan
  bekeken)**: in het coachdashboard (na een game en bij Afgeronde wedstrijden, dus ook voor
  al gecoachte wedstrijden) staat bovenaan *Coachkaart*: één scherm om de speler tussen games
  te laten zien, met de heatmap van beide spelers (punten gewonnen per vak), de 3
  belangrijkste coachpunten van de game (uit het lokale advies) en vanaf game 2 *Sinds game N*:
  *Nog steeds* bij een werkpunt dat terugkomt, *Verbeterd!* bij een werkpunt van de vorige
  kaart dat weg of gehalveerd is, *Pak dit op zoals je in game N deed* bij iets dat eerder
  goed ging en nu niet (`CoachCard`, `SharedCoachCardView`). Geen timer (besluit Gerd-Jan).
- **Instellingen gelijkgetrokken (12 oktober 2026, testmelding)**: een uitgeschakelde gevulde
  knop (zoals *Bewaar API key* zonder sleutel) was lichte tekst op grijs; `ActionButton`
  tekent hem nu als rustige omlijnde knop, in de hele app. In het gedeelde Instellingen-scherm
  (Android, en op iOS vanuit Coach/Scheidsrechter) zijn de systeemknoppen vervangen door
  `ActionButton`; de AI Coach-knop en het pictogram zijn op iOS oranje zoals de andere blokken
  in plaats van goud.
- **Scherm blijft aan tijdens een wedstrijd (11 oktober 2026; in build 3, door Gerd-Jan bekeken)**: coach- en scheidsrechterscherm zetten de schermvergrendeling uit
  zolang ze open zijn (`ScreenAwake`, via SkipUI ook op Android). Backlog voor de volgende
  test en de launch: `docs/backlog-personas-2026-10-11.md`.
- **Lichte modus bijgewerkt na de eerste test (11 oktober 2026)**: de serveerder (de
  laatste scoorder) krijgt in licht de volle spelerskleur en de ander een verzachte, in
  plaats van zwart (`ServerHighlight`). Lichte variant van het logo bovenin het beginscherm
  van de app (`home-logo-light`). Het app-icoon zelf blijft altijd donker (besluit Gerd-Jan,
  11 oktober; een lichte iOS-variant is geprobeerd en weer weggehaald). Tagline van de stickers *Scheidsen · Coachen · Delen*
  bovenin de app en in de hero van de website.
- **Lichte modus in de apps, rondleiding, delen en feedback (11 oktober 2026; in build 3, door Gerd-Jan bekeken)**: Instellingen →
  *Weergave* (Systeem / Licht / Donker, standaard Donker; `AppAppearance`, `AppTheme`).
  Elke kleur in `SharedColors` heeft een donkere waarde (ongewijzigd) en een warme lichte
  (`docs/style/tokens.json` → `themes.light`); functionele kleuren hebben donkerdere lichte
  varianten met minstens 4,5:1 contrast (servermarkering 3,8:1). Vaste wit- en zwartwaarden
  in de schermen zijn `tint`/`line`/`ink`/`onAccent` geworden. iOS zet de keuze op het
  venster (alle covers en sheets, statusbalk), Android op `PresentationRoot` en de
  systeembalken (`MainActivity`); `UIUserInterfaceStyle = Dark` is uit `Info.plist`. De
  deelafbeelding van een uitslag blijft donker. Rondleiding van zes schermen
  (`SharedOnboardingView`, `Onboarding`) bij de eerste start, ook één keer voor wie de app
  al had (versie 1), en via Instellingen → *Over de app* → *Rondleiding opnieuw bekijken*;
  daar ook *Deel de app* (Play Store en App Store) en *Feedback sturen* (mail met versie).
  Releasenote: "Nieuw: lichte weergave (Instellingen → Weergave), een korte rondleiding,
  en de app delen of feedback sturen vanuit Instellingen."
- **Ontwerp lichte modus (10 oktober 2026, alleen documentatie)**: warm licht
  toegevoegd aan de stijlkaart, stijlgids en ontwerptokens. Implementatie voor
  iOS, Android, website en live kijkpagina’s staat in `docs/style/BACKLOG.md`.
  De apps en gepubliceerde website zijn hiermee nog niet gewijzigd; geen
  gebruikersreleasenote totdat de implementatie klaar is.
- **Lichte modus op website en livepagina's (11 oktober 2026)**: alle pagina's in
  `website/` en de kijkpagina's in `server/live-worker/public/` hebben onderaan de keuze
  *Weergave* (Systeem / Licht / Donker), bewaard in `localStorage` (`sa-theme`),
  standaard Donker; een klein script in `<head>` zet het thema vóór de eerste weergave.
  Kleuren in `website/style.css` zijn variabelen (`:root[data-theme="light"]`), gedeeld
  script `website/theme.js`. Op licht afwijkend van de tokens: tertiaire tekst #776C61
  (4,6:1) en liverood #C62A2F (wit label 5,6:1). Livepagina's gaan mee met de push naar
  `main`; de website is nog niet gepubliceerd. De apps volgen apart.

- **Spelersprofiel (9 oktober 2026; in build 3, door Gerd-Jan bekeken)**: op
  het badgescherm van een speler staat bovenaan *Profiel* (iOS en Android, gedeeld scherm
  `SharedPlayerTrendView`, berekening in Core `PlayerTrend`). Kaarten: Vorm (laatste 10
  uitslagen), Winners en fouten per game als lijnen met "van … naar …" vanaf 4
  coachwedstrijden, Slagen (top 3 en meest gemaakte fout), Baan (`ZoneProfileTable` over
  de periode), Tempo (gemiddelde rallyduur gewonnen/verloren), Tegenstanders (top 3 met
  stand). Eén periodekeuze voor het hele scherm (laatste 10, 25, alles) in plaats van per
  kaart. Alleen wedstrijden met de speler via Kies speler; scheidsrechterwedstrijden geven
  alleen de uitslag. "Meest gemaakte fout" is de soort fout (Down, Out, ...): een unforced
  error heeft geen slag. iOS laadt bij `refereeMatch(id:)` nu ook de speler-id's.
  Handleidingstuk `#profiel` (iPhone en Android) staat in git, website nog niet
  gepubliceerd. Releasenote: "Nieuw: Profiel per speler, met vorm, winners en fouten over
  de wedstrijden, slagen, baan, tempo en tegenstanders."
- **Kleine punten uit de core-review (9 oktober 2026)**: *Sneltrein* is ook in de
  scheidsrechtermodus te verdienen en heeft geen label Coach meer (besluit Gerd-Jan; ook
  op `website/badges/`, de website moet nog gepubliceerd worden). Een live-partij die
  één keer "pagina bestaat niet" (404) kreeg, stuurt weer zodra de wedstrijd opnieuw aan
  de partij gekoppeld wordt (`TeamLive.bind`). De Start-tik en de rallyklok gebruiken de
  klok van de game (`Game.now`), zoals de punten.
- **Live-pagina kent de volgorde van games zonder score (9 oktober 2026)**: een partij op
  de live-pagina draagt `order` mee (per game: 0 = met score, 1/2 = zonder score, gewonnen
  door thuis/uit); de Worker bewaart het alleen als het klopt met de games. Een
  teamgenoot ziet zo "–, 8-11, 11-3, 11-0" in dezelfde volgorde. Van een oudere app
  (zonder `order`) blijven de games van een opgave achteraan.
- **Teambestand en volgorde van games (9 oktober 2026, uit de core-review, nog niet op
  een telefoon geprobeerd)**: het teambestand wordt alleen als leeg gezien als het er
  niet is; kan het niet gelezen worden, dan meldt de app dat en slaat er niets overheen
  (`TeamMatchFileError.readFailed`). Een back-up neemt een onleesbaar teambestand niet
  mee als "geen teamwedstrijden" (`teamMatches` blijft leeg), zodat "Vervang alles" op
  een andere telefoon niets wist. Een gekoppelde partij houdt bij *Vernieuwen* de
  volgorde van de wedstrijd: games van vóór het meetellen eerst
  (`MatchHistorySummary.player1GamesBefore`, iOS en Android). Een partij van de
  live-pagina met opgave of niet verschenen houdt de games van dat einde achteraan, zodat
  het terugdraaien precies die games weghaalt. Releasenote: "Teamwedstrijden: games
  staan na Vernieuwen in de goede volgorde, en een teambestand dat niet te lezen is wordt
  nooit overschreven."
- **Mijn team makkelijker vinden (8 oktober 2026, gebouwd, door Gerd-Jan op
  een telefoon geprobeerd op 9 oktober)**: zonder teamlink staat op het beginscherm (iOS en Android) een
  kaart "Speel je competitie bij SBN?" met *Teamlink invullen* (opent Instellingen),
  *Waar vind ik die?* en *Sluiten* (de kaart komt dan niet terug;
  `teamPromptDismissed`). Bij het veld in Instellingen staat *Waar vind ik mijn
  teamlink?*. Beide linken naar `handleiding/{iphone,android}.html#teamlink-vinden`
  (`UserManual.iPhoneTeamLink` en `androidTeamLink`). Dat stuk staat live op de website (gecontroleerd 9 oktober 2026). Geen zoektool voor teamlinks: SBN's robots.txt verbiedt crawlen van /league/ (besluit 8 oktober 2026); wie de pagina niet vindt mailt info@squashanalyzer.com (staat in het handleidingstuk). Tekst door Gerd-Jan nog te controleren
  (de stappen op sbn.toernooi.nl zijn niet door mij nagelopen).
- **Teamleden uit Mijn team in Spelers (8 oktober 2026, gebouwd, door Gerd-Jan op
  een telefoon geprobeerd op 9 oktober)**: zodra de app het team uit Mijn team (de SBN-teampagina
  uit Instellingen) kent, komen de spelers van die pagina automatisch onder
  Spelers en krijgen ze meteen *In mijn team* (`TeamRosterSync`). Eenmalig per
  teamlink: bij het invullen van de link, of bij de eerste start met een link
  zonder dat dit eerder is gedaan. Een naam die al bij Spelers staat krijgt
  alleen het vinkje (hoofdletterongevoelig; verder blijft de speler zoals hij
  is). Een bewust verwijderde speler komt niet terug zolang de link gelijk blijft.
- **Kleine fix (testmelding 8 oktober 2026)**: in de kop van het teamwedstrijdscherm brak
  COMPETITIEPUNTEN af ("COMPETITIEPUNTE / N", iOS en Android); het label schaalt nu mee op één regel.
- **Uitnodiging voor een avond die je al hebt (8 oktober 2026, gebouwd, nog
  niet op een telefoon geprobeerd)**: bij *Deelnemen* zoekt de app of je
  dezelfde avond (zelfde dag, zelfde twee teams) al zelf hebt aangemaakt
  (`TeamMatch.twin`). Geen tweede kopie meer:
  - nog niets ingevuld: je eigen wedstrijd krijgt zonder vragen de livepagina
    (GEDEELD); id, jouw kant en de fixture blijven;
  - al partijen ingevuld: keuze *Partijen van mijn teamgenoot overnemen* (jouw
    ingevulde partijen gaan verloren, de tekst zegt dat) of *Annuleren*;
  - jouw wedstrijd heeft al een andere livepagina: foutmelding;
  - de kant (`ownSide`) van de deler wordt nooit overgenomen.

## 3.0 build 2 (geüpload 8 oktober 2026)

- **Teamwedstrijd: eigen of gedeeld, en delen op één plek (8 oktober 2026;
  in build 3, door Gerd-Jan bekeken)**: zie
  `docs/plan-teamwedstrijd-eenvoudiger-bouw.md`. Iedere teamwedstrijd draagt
  het label GEDEELD (oranje, heeft een livepagina) of EIGEN (grijs, alleen deze
  telefoon): in de lijst van Competitie (met de kopjes "Gedeeld met mijn team"
  en "Alleen op mijn telefoon" als beide bestaan), bovenaan het
  teamwedstrijdscherm in een banner, in de partij en bij *Onderdeel van een
  teamwedstrijd* in de setup. Verder:
  - **Nieuwe teamwedstrijd** heeft de schakelaar *Deel met mijn team* (standaard
    aan). Aan: de livepagina wordt meteen gemaakt en het deelscherm opent. Lukt
    dat niet (geen internet), dan blijft de wedstrijd EIGEN en zegt het scherm dat.
  - **Eén knop** *Deel met team en supporters* in plaats van *Deel kijkerslink*
    en *Nodig teamgenoten uit*; hij opent het nieuwe deelscherm met twee
    groepen: *Voor supporters* (alleen de kijkerslink) en *Voor teamleden* (de
    uitnodiging met link en code). Supporters krijgen zo de schrijfsleutel niet.
    *Live delen* heet nu *Deel met mijn team*.
  - **Partij**: bovenaan de regel of je in de gedeelde of eigen teamwedstrijd
    werkt; *Coach* en *Scheidsrechter* staan nu direct als knoppen onder *Nieuwe
    wedstrijd starten*, naast *Eerder getelde wedstrijd koppelen* en de
    handmatige games.
  - **Meedoen**: wie meedoet en nog niets van zichzelf heeft ingevuld, ziet in
    de banner "Tik op jouw partij en zet er een wedstrijd op."
  - Banner gedeeld: "N van 4 partijen komen van teamgenoten" (geteld uit de
    partijen van de livepagina, geen telefoonaantal).
  - Niet gedaan: een label in het scoringsscherm zelf van coach en
    scheidsrechter (de schermen zijn krap, eerst op een telefoon beoordelen).

  Releasenote: *Teamwedstrijd delen is eenvoudiger. Je ziet bij elke
  teamwedstrijd of hij met je team gedeeld is of alleen op je telefoon staat.
  Eén knop deelt de kijkerslink met supporters en de uitnodiging met
  teamleden, en bij een nieuwe teamwedstrijd kun je meteen delen.*

  **Handleiding op de website nog niet aangepast** (hij beschrijft de
  testversie die live staat): bij het uitrollen in `website/handleiding/iphone.html`
  en `android.html` (Competitie, de punten *Live meekijken* en *Teamgenoten laten
  meedoen*) en `website/testen.html` *Live delen* vervangen door *Deel met mijn
  team* en *Deel met team en supporters*, en publiceren met `npx wrangler deploy
  -c server/website-worker/wrangler.jsonc`.
- **Woordmerk zoals op de sticker** (7 oktober 2026): in de kop van het
  beginscherm (iOS en Android, `HomeMenuHeader`) en in de hero van de website
  staat "Squash" in de tekstkleur en "Analyzer" in het merkoranje (#F28C26).
  Website gepubliceerd op 7 oktober 2026.
- **Competitielink met een oudere app (testmelding 7 oktober 2026)**: wie een
  uitnodiging kreeg met een app van vóór 3.0 zag niets gebeuren (Android: de
  webpagina, waarna "Open in SquashAnalyzer" niets deed). Een oude app kunnen we
  niet meer veranderen; nu:
  - de uitnodigingstekst eindigt op "Gebeurt er niets? Je hebt een nieuwere
    (test)versie van SquashAnalyzer nodig." (werkt ook voor oude apps);
  - de webpagina `/team/` zegt hetzelfde, met Google Play voor Android
    (alleen website, gepubliceerd 7 oktober);
  - de app zelf meldt voortaan bij een link van squashanalyzer.com die hij niet
    kan openen "Link niet te openen" met die tekst en een knop naar de App
    Store of Google Play, in plaats van niets te doen (`CardInbox.needsNewerApp`).
    Dat helpt vanaf deze versie bij elk volgend nieuw linktype.

  Op de iPhone staat de hele app nu op donker (`UIUserInterfaceStyle` = Dark):
  in lichte modus waren systeemmeldingen en keuzemenu's wit, zoals deze melding.

  Releasenote: *Opent een link van een teamgenoot niet? Dan zegt de app nu dat
  je een nieuwere versie nodig hebt, in plaats van niets te doen.*
- **Technische opruiming (7 oktober 2026, niet voor de releasenotes)**: de
  restpunten "Laag" uit `docs/backlog-code-analyse-2026-10-06.md`. Spelersfoto's
  op Android één keer decoderen (`PhotoBitmapCache`); het Competitie-bestand
  buiten de main thread en één bewerking tegelijk (iOS en Android
  `BackgroundTeamMatchStore`); iCloud-map zoeken buiten de main thread; geen
  lek meer via `saver.onExit`; payload-`version` 4; losse systeemkleuren weg
  (plus lintregel); Worker geeft de plek vrij vóór het opruimen. Gebruikers
  merken hooguit dat lijsten met foto's op Android vlotter scrollen.
- **Gedeelde bouwstenen (7 oktober 2026)**: lettertypes via `SharedFonts`,
  `SectionHeader`, `TagChip` en één gedeelde sluitknop. Zichtbaar voor de
  gebruiker: op Android hebben de sheets nu ook "✕ Sluiten"/"✕ Annuleren" zoals
  op de iPhone, en "Annuleer" heet overal "Annuleren" (ook de knop onder de
  slagkeuze in het coachscherm, 7 oktober).
- **Live meekijken: één verzendlaag (7 oktober 2026, techniek)**: `LiveShare` en
  `TeamLive` delen het versturen (`LiveSender.swift`); gedrag ongewijzigd.
- **Tests (7 oktober 2026)**: Compose-schermtest voor Competitie
  (`CompetitionScreenTest`) en Room-terugspoeltests voor de stappen 6→7 en 7→8.

## 3.0 build 1, 6 oktober 2026 (geüpload)

Nieuwe nummering sinds 6 oktober 2026 (`docs/opleveren-en-hosting.md`,
"Versienummers"): 3.0 build 1 is de eerste upload op iOS en Android onder dit
schema (versionCode 3000100). De release-notes heten
`release-notes/3.0-1.md` en `release-notes/android-3.0-1.md`.

Vergeleken met iOS 2.2 (18) en Android 0.5 (5), 5 oktober 2026. Planning van
de builds in de testperiode (twee beoogde uploads, elk hooguit één feature):
`docs/buildplanning-testperiode.md`: testperiode twaalf dagen, twee builds
(rond 10 en 15 oktober). Productie aanvragen voor Android kan pas na de
vereiste testduur en bevestiging in de Play Console. Build 19
krijgt de competitiekoppeling (besluit Gerd-Jan, 5 oktober); de
badgevoortgang schuift door. Hosting:
`docs/archief/hosting-verhuizing.md`.

### Competitie: teamwedstrijden (de feature van build 19)

Tekst voor de releasenotes (gebruikerstaal):

> **Nieuw: Competitie.** Op het beginscherm staat een rij Competitie. Daar
> maak je een teamwedstrijd van de SBN-competitie aan (uit het programma van
> Mijn team, of zelf ingevuld) met de vier partijen E1 tot en met E4. Hield
> je een partij bij als coach of scheidsrechter? Koppel die, dan komen de
> games vanzelf mee. De rest vul je in met de game-standen, of alleen wie
> won. De app telt de games, de bonuspunten en de winnaar volgens het
> SBN-reglement (meeste partijen; gelijk: volledig team; dan games, dan
> rallypunten, dan wie E1 won; winnaar krijgt 3 bonuspunten, behalve een
> team zonder volledige opstelling) en maakt één verslag van de
> avond om in de groepsapp te delen, als Scorekaart, Verslag of Plaatje,
> net als bij een wedstrijd. Speel je op een dag dat je team een wedstrijd
> heeft, dan vraagt de app na een coach- of scheidsrechterwedstrijd of hij
> erbij hoort en bij welke partij. Een partij kun je ook meteen bijhouden:
> kies bij de partij een nieuwe coach- of scheidsrechterwedstrijd; de
> thuisspeler is Speler 1, en de uitslag komt vanzelf in de partij.
> Bij Spelers zet je met **In mijn team** aan wie bij je team hoort; die
> spelers staan bovenaan als je een partij invult. Teamwedstrijden en die
> teamvlag zitten ook in de back-up.

**Live teamwedstrijd** (ook build 19), tekst voor de releasenotes:

> **Teamwedstrijd live meekijken.** In een teamwedstrijd staat nu een kaart
> Live. Tik op Live delen en deel de kijkerslink in de groepsapp: iedereen
> ziet de stand van de hele avond en per partij de games, ook punt voor
> punt. Teamgenoten kunnen meedoen: stuur ze de uitnodiging (link of code),
> ze kiezen hun team en zetten hun eigen partij erop. Start je een coach- of
> scheidsrechterwedstrijd, kies dan in het beginscherm Onderdeel van een
> teamwedstrijd, dan gaat de stand van die partij vanzelf mee. Alleen
> teamnamen, voornamen en de stand gaan mee; zonder namen staat er de
> teamnaam met de partij erachter, bijvoorbeeld Delft 7 E1. Twee uur na de
> laatste update wordt alles gewist.

Techniek: Worker `TeamSession` (Durable Object), pagina `/t/<id>`, `TeamLive`
en `TeamInvite` in Core, schermen `TeamLiveCard` en `SharedTeamJoinView`.
Getest tussen iOS-simulator en Android-emulator (aanmaken, deelnemen met
de uitnodiging, partij invullen en terugzien op de andere telefoon en op de
pagina, punt voor punt vanuit een gekoppelde coachwedstrijd). Worker 21,
Core 201 (Skip), Android 66 en iOS-tests groen. De NAS-server heeft geen
teamendpoints (alleen reserve).

Na de code-analyse van 6 oktober (`docs/backlog-code-analyse-2026-10-06.md`) is de live
teamwedstrijd aangescherpt, nog zonder nieuwe releasenote omdat de feature zelf nieuw is:
de uitnodiging schrijft partijen, alleen de telefoon die Live startte kan de pagina stoppen
(een deelnemer krijgt "Live verlaten"), Deelnemen controleert de code, een geweigerde code of
ontbrekende verbinding staat op de livekaart, de uitnodigingscode is zichtbaar, een stille
verbindingsfout wist de sleutel niet meer, en een geleegde partij gaat ook van de pagina. De
website roept geen Google Fonts meer aan en de deep links raken de teamzip-links niet meer.

Deel verslag als **Plaatje** toont onder de stand een rustig lijstje per partij: wie tegen wie
(thuisspeler eerst), de stand in games en de games zelf; de winnaar van de partij in zijn kleur.
In Core is dat `ResultCard.Row` (`ResultCard.rows`, gevuld door `ResultCard.from(_ teamMatch:)`
en getekend door `ResultCardImage` (iOS), `ResultCardPreview` (gedeeld) en `ResultImage.kt`
(Android-canvas)); de chips per partij zijn daarvoor vervallen.

Bugfix binnen dezelfde feature (6 oktober): een bijgehouden wedstrijd voor
een partij raakte de koppeling kwijt als je hem verliet en later hervatte;
die staat nu in de teamwedstrijd (`trackingMatchId`) en komt terug bij
Hervatten. Geen aparte releasenote nodig (de feature is nieuw).

Opgave en niet verschenen (6 oktober, B14): in een partij kies je "Opgave"
(optioneel met de stand van de lopende game: alle resterende punten gaan naar
de tegenstander, de game is voor hem en de games die nog nodig zijn zijn 11-0)
of "Niet verschenen" (3 keer 11-0, alleen bij een partij zonder games). Dat
staat zo in het verslag en op het plaatje ("opgave", "niet verschenen") en reist
mee over de live-pagina. Bron: reglement regulier, bijlage 1 (incompleet team =
3 keer 11-0) en art. 23 van het Algemeen competitiereglement; voor de opgave
zelf zwijgt het reglement, dat is het besluit van Gerd-Jan. Oude bestanden en
build 17/18 blijven werken (de games staan gewoon in de partij; alleen het
etiket "opgave" gaat verloren). Het teamverschil "beide teams onvolledig" heeft
geen regel in het reglement: dan geen winnaar (gelijkspel, elk de games).

Back-up: sinds 6 oktober (besluit Gerd-Jan) schrijven de apps de lijsten
scheidsrechterwedstrijden, teamwedstrijden en teamvlag altijd, ook leeg, en dus
altijd formaat 4. Zo weet "Vervang alles" dat een bron zonder die wedstrijden
ze ook echt niet heeft; alleen een bestand van een oudere app laat ze staan.
Gevolg: testers met build 17 of 18 kunnen geen nieuwe back-up meer terugzetten
(zoals bij formaat 3, nu voor elk bestand). De teamvlag is een lijst
ids in de instellingen (`TeamRoster`), geen SwiftData- of Room-kolom.

Techniek (niet voor de releasenotes): `TeamMatch` in Core met tests (12),
opslag in één JSON-bestand per telefoon (`JSONFileTeamMatchStore`, geen
SwiftData- of Room-migratie), gedeelde schermen `SharedTeamMatchesView`,
`SharedTeamMatchView`, `TeamPartijEditor` en `TeamMatchLinkPrompt` in
SquashAnalyzerUI. Live per teamwedstrijd staat hierboven. Nog niet: vergelijken met de SBN-uitslag,
badgecategorie Teamspeler. Getest op simulator en emulator (aanmaken uit het programma,
partij invullen, koppelen vanuit Afgeronde wedstrijden, vraag na een
scheidsrechterwedstrijd, verslag delen, opslag na herinstallatie).

### Live meekijken en website: nieuwe hosting

Tekst voor de releasenotes (gebruikerstaal):

> **Live meekijken en de website draaien nu bij Cloudflare.** Tot nu toe
> stonden de livepagina en squashanalyzer.com op een eigen server thuis.
> Vanaf nu draaien ze op het wereldwijde netwerk van Cloudflare: sneller,
> altijd bereikbaar (ook als een thuisverbinding hapert) en elke
> livewedstrijd krijgt zijn eigen stukje server, dus drukte bij de ene
> wedstrijd raakt de andere niet. Voor jou verandert er niets: dezelfde
> links, dezelfde app. De live-dienst bewaart voornamen,
> de stand en eventuele kleine spelersfoto's tijdelijk bij Cloudflare.
> Twee uur na de laatste stand-update wordt de sessie-inhoud verwijderd.
>
> **Op de livepagina** krijgt elke gewonnen game de kleur van de winnaar en
> staan de scores netjes onder elkaar.

Techniek (niet voor de releasenotes): `live.squashanalyzer.com` en
`squashanalyzer.com` zijn sinds 5 oktober Cloudflare Workers
(`server/live-worker`, `server/website-worker`); de NAS is reserve, zie
`docs/archief/hosting-verhuizing.md`. Getest op de iPhone met een scheidsrechter- en
een coachwedstrijd, foto's, WhatsApp-link en vliegtuigstand: "werkt super
soepel". De schakelaar Alfa/Beta uit de testbranch is weer verwijderd
(nooit in een build geweest).

### Gemeld door testers
(wat · wie · platform · nu / volgende / later)

## iOS 2.2 build 18 en Android 0.5 (5), 5 oktober 2026 (geüpload)

Android 0.5 (5) staat op internal, alpha en Google Group testers
(`scripts/play_upload.py`), de Play-listing is bijgewerkt. iOS 2.2 (18) is
vanaf de Mac geüpload (`xcodebuild -exportArchive`, archief in
`output/build-18/`) en via `scripts/testflight_distribute.py` van notes
voorzien en ingediend voor beta review. Website gepubliceerd (stack 85).
Zie `release-notes/2.2-18.md` en `release-notes/android-0.5-5.md`. Getest op
de iPhone 17 Pro Max-simulator en de Android-emulator (API 36.1); alle suites
groen (zie `docs/android-port.md`, "Badges met treden"). Vergeleken met iOS
2.2 (17) en Android 0.4 (4), 3 oktober 2026.

### Opgelost tijdens het testen (5 oktober)
- **iOS Instellingen, TERUGZETTEN** opende geen bestandskiezer (twee
  `.fileImporter`s op één view); nu elk op zijn eigen rij.
- **iOS Spelers:** het getal bij de medaille telt een badge met treden één
  keer, zoals Android en "x van 37".
- **Strip "Badges verdiend":** de tekst krimpt bij vijf medaillons; op Android
  stond er "Bombardino · 5" in plaats van "· 5 badges".
- De oude imagesets zonder trede zijn verwijderd (71 imagesets over).

### Opgelost
- **Grote systeemtekst:** de tegel "SCHEIDSRECHTER" brak op Android al bij
  Samsung "groot" (1,3×) midden in het woord; tegeltitels, de naam
  SquashAnalyzer, "Sluiten", "Stop", Links/Rechts, "TIK = PUNT" en de filtertabs
  blijven nu op één regel en worden zo nodig iets kleiner.
- **Scoreschermen op Android:** Coach en Scheidsrechter scoren volgen de
  systeemtekst tot 1,3× (`FontScaleCap`), zodat ze bij 2× niet meer uitlopen.
- **Wedstrijdklok na hervatten:** een gestopte scheidsrechterwedstrijd telde de
  uren met de app dicht mee (bijv. 970:54 de volgende dag). Bij hervatten
  lopen match- en gameklok nu verder vanaf het laatste opslaan.

### Mijn team
- **Je eigen team valt op** in de stand: een oranje band met naam, positie en
  punten in oranje. Op de iPhone nu hetzelfde teamscherm als op Android.
- **Minder verkeer naar sbn.toernooi.nl:** de app toont de bewaarde stand en haalt
  alleen opnieuw op als er iets kan zijn veranderd (`LeagueTeamRefresh`): elk uur
  zolang een gespeelde wedstrijd van je team (laatste 2 weken) nog geen uitslag
  heeft, elke 6 uur als niet elk team in de poule even vaak heeft gespeeld, en
  anders eens per week. Eerst haalde de app het team op bij elk beginscherm.
- **Vernieuwen**-knop onderaan het teamscherm om meteen op te halen.

### Badges
- **Treden brons, zilver en goud** voor zeventien badges; de rand van de badge
  laat de trede zien en het getal in de badge is de drempel. 5 points in a row
  5/7/10 (goud is de oude Perfect ten), slagbadges 4/6/8 per game, Front row
  king en Back from the dead 5/7/9, Endurance 60/90/120 s, Iron man 60/75/90
  min, Hat trick 3/5/7, Nemesis 5/10/20, Ten out of ten 10/25/50, Centurion
  100/500/1000, Veteran 25/50/100. Wie de drempel van goud haalt, krijgt in die
  wedstrijd alle drie de treden; al verdiende badges blijven brons.
- **Zeven nieuwe badges:** Rock solid (wedstrijd zonder unforced error, coach),
  Back wall boss (5 winners achterin, coach), Sneltrein (game in minder dan 6
  minuten, coach), Vette winst (tegenstander in geen game boven de 5),
  Clubicoon (10 verschillende tegenstanders, één keer), Rivalen (10 wedstrijden
  tegen dezelfde tegenstander) en Hand-out held (5 rally's op rij gewonnen op
  de service van de ander). Daarmee zijn er 37 badges (71 met treden).
- **Schermen:** de catalogus toont per badge de drie treden naast elkaar met de
  drempels; het spelersscherm, de badgekaart (app en website) en de strip na de
  wedstrijd tonen per badge de hoogste trede. Bij de momenten staat de trede
  erbij ("Goud · Tegen …").
- Artwork van Codex (`docs/style/badge-artwork-overdracht-claude-code.md`); de
  oude imagesets van de zeventien omgezette badges en `perfect-ten` zijn op
  5 oktober verwijderd.

### Probeer vooral
- Zet de tekst groot (Samsung: Lettergrootte max; iPhone: Tekstgrootte) en loop
  beginscherm, Coach, Scheidsrechter en Afgeronde wedstrijden door.
- Stop een scheidsrechterwedstrijd, wacht even en hervat: loopt de klok verder
  waar hij was?
- Speel in coachmodus een game met 6 of 8 drops en kijk of zilver/goud op de
  strip, het spelersscherm en de gedeelde kaart verschijnen; open "Alle badges"
  voor de treden en de zeven nieuwe badges.

## Backlog

- [x] **Badges op 0 bij de productierelease 3.0** (zit in 3.0, live sinds 27 oktober; afgesproken 18 oktober;
      op `main` sinds 18 oktober, getest op de Mac (suites, ook met een start in
      het verleden, en op simulator en emulator); startdatum vrijdag
      23 oktober 2026, 00:00, zie ARCHITECTURE.md "Badgereset"). Een vaste startdatum `BadgeSeason.start` in Core. Awards van
      daarvoor worden verborgen, niet gewist (collectie, tellers, kaart,
      `website/kaart/`). Carrièrebadges en eenmalige badges tellen alleen
      wedstrijden en awards vanaf die datum, en een wedstrijd van daarvoor geeft
      geen nieuwe awards (aanvullen, undo). Kaartlinks en back-ups van oude
      builds kunnen zo niets terugzetten. Gerd-Jan zette de datum op 18 oktober
      voorlopig op vrijdag 23 oktober en schoof hem op 19 oktober naar woensdag
      28 oktober (de Play-productieaanvraag duurt tot 7 dagen); op 20 oktober keurde Play
      productie goed en ging hij terug naar vrijdag 23 oktober; schuift de release, dan de datum vóór de
      volgende upload aanpassen (app én `website/kaart/`, en de website publiceren). Testers krijgen
      de badge Pionier; omschrijving en artwork (klaar) staan in
      `docs/style/badge-prompt-pioneer.md`.
- [x] **Testgegevens opruimen bij de eerste start van 3.0** (zit in 3.0; afgesproken 18
      oktober; op `main` sinds 18 oktober en getest op simulator en emulator;
      zie ARCHITECTURE.md). Eén vraag met een vinkje per groep, alle drie
      standaard aan: wedstrijden met de voorbeeldspelers, onvolledige én
      gepauzeerde wedstrijden ("Bewaar en ga later verder"), en
      competitiewedstrijden. Alleen wedstrijden van vóór `seasonStart`, en de
      vraag komt alleen als er iets op te ruimen is. Eerst een volledige
      back-up. "Bewaren" laat ze in geschiedenis en analyse staan; voor badges
      tellen ze toch niet meer mee. De voorbeeldspelers zijn alleen aan de naam
      te herkennen; na een nieuwe naam moet de app de oude namen (Bombardino,
      Whiskey) ook herkennen.
- [x] **Voorbeeldspelers een andere naam en foto geven vóór 3.0** (idee
      Gerd-Jan, 18 oktober; gedaan: Bob en Wim, zie Volgende build). Bombardino en Whiskey zijn allebei drankjes en de
      foto's tonen alcohol (een likeurglas en een whiskyfles), terwijl de
      leeftijdsvragen in App Store Connect en Google Play nu "geen alcohol"
      zeggen. Nieuwe namen en foto's in `voorbeeldspelers.zip`
      (SquashAnalyzerUI), plus de handleidingen (`website/handleiding/`) en
      `docs/team-import/README.md`. Bestaande installaties krijgen ze niet
      opnieuw (`samplePlayersAdded`).
- [x] **SquashLevels-profiel bij een speler** (gebouwd 3 november 2026, in 3.2 build 2; koppeling opruimen bij het verwijderen van een speler 7 november; afgesproken 6 oktober,
      nog niet gebouwd; kandidaat voor de definitieve 3.0). Bij Spelers een optioneel
      speler-ID of een profiellink per opgeslagen speler vastleggen (niet in
      algemene Instellingen), met **Bekijk op SquashLevels**
      het profiel openen in de standaardbrowser. Geen automatische
      rankingverzoeken. Inclusief wijzigen/verwijderen, lokale validatie,
      opslag en back-up op iOS en Android. Een optionele
      `squashLevelsProfileURL` per speler in `team.json` wordt meegenomen
      bij teamimport uit zip of via link. Uitwerking en acceptatiecriteria:
      [plan-squashlevels-profiel.md](plan-squashlevels-profiel.md).

- [x] **Spelers van Mijn team in één keer importeren** (gedaan, anders dan hieronder: de teamleden komen vanzelf bij Spelers zodra Mijn team is ingesteld, `TeamRoster`; idee Gerd-Jan,
      7 oktober, nog niet gebouwd; kandidaat voor de definitieve 3.0). Wie bij Instellingen de SBN-teamlink heeft
      ingevuld, krijgt bij Spelers een knop "Importeer Mijn team" die alle
      spelers van de teampagina als opgeslagen speler toevoegt. De app leest
      de spelers al in: `LeagueTeamPage.team` vult `LeagueTeamSnapshot.players`
      (`LeaguePlayer`: naam, SBN-spelerpad, record) in
      `Packages/SquashAnalyzerCore/Sources/SquashAnalyzerCore/LeagueTeam.swift`.
      Te doen: een lijst met vinkjes (iedereen standaard aan, jezelf herkennen),
      matchen op naam zoals de team-zip-import (hoofdletterongevoelig, bijwerken
      in plaats van dubbel), het SBN-spelerpad per speler bewaren voor latere
      koppelingen (opstelling E1–E4, SBN-vergelijking), geen foto's (die staan
      niet op de SBN-pagina). Besloten 7 oktober: **invallers niet meenemen**;
      kunnen we ze op de teampagina niet van vaste spelers onderscheiden, dan
      gaan ze toch mee. **Spelers die van de teampagina verdwijnen** laten we
      met rust (niet verwijderen, niet markeren); pas bij een nieuw seizoen
      synchroniseren we opnieuw.

- [x] **Meldingen bij live meekijken** (gedaan in 3.0: volgen op het vergrendelscherm en in de meldingen met APNs en FCM, met een melding bij een gewonnen game, een besliste partij en de einduitslag, zie `scoreAlert` en `teamAlert` in `server/live-worker/src/push.js`; op 10 november 2026 van de 4.0-lijst gehaald omdat het er al was; idee Gerd-Jan, 7 oktober; **3.1 of
      later**, niet voor 3.0: te ingrijpend, eerst releasen). Gekozen route:
      **2, pushmeldingen in de app**. Wie een live wedstrijd of live teamwedstrijd volgt, krijgt
      een melding op de telefoon bij een gewonnen game, een gewonnen partij en
      de einduitslag van de teamwedstrijd. Nu is er geen pushinfrastructuur:
      kijkers volgen via de webpagina op `live.squashanalyzer.com` (SSE), de
      app heeft geen push-registratie meer. De twee routes die zijn bekeken:
      1. **Web Push op de kijkpagina** (knop "Meldingen aan"): werkt zonder
         app-wijziging, de Worker stuurt de melding (VAPID-sleutels, abonnement
         per sessie in de Durable Object). Beperking: op iPhone alleen als de
         pagina aan het beginscherm is toegevoegd (iOS 16.4+).
      2. **Pushmeldingen in de app** (gekozen) (APNs en Firebase Cloud Messaging): een
         "Volg"-knop in de app, de Worker stuurt bij een gamewissel. Meer werk
         (sleutels, entitlements, privacylabel, Skip/Android-kant), wel de
         beste ervaring.
      Aandachtspunten: alleen melden bij game/partij/einduitslag (niet per
      punt), abonnement verloopt met de sessie, en de privacytekst bijwerken.

- [ ] **Testbuilds vanuit de cloud (GitHub Actions): keuzes die nog gemaakt
      moeten worden** (voor later, niet voor 3.0; besloten 7 oktober). Een cloudsessie kan geen Xcode draaien, GitHub wel (de
      repo is publiek, dus de macOS-runners zijn gratis). Het idee uit een
      cloudsessie van 5 oktober (verwijderde branch `claude/great-pasteur-eyskxy`,
      commits `46a8607` en `9b55182`, besluit Gerd-Jan 6 oktober: niet
      overnemen maar opnieuw kiezen, meteen op de nieuwe nummering): een
      workflow met de hand starten die iOS archiveert en uploadt (App Store
      Connect API-sleutel, `-allowProvisioningUpdates`) en Android bundelt en
      uploadt (`play_upload.py`). Te kiezen:
      1. **Wel of niet doen?** Winst: een testbuild zonder de Mac, vanuit de
         cloud. Kosten: eenmalig ongeveer een uur secrets zetten in GitHub
         (Apple Distribution-certificaat als .p12 met wachtwoord, API-sleutel
         `AuthKey_…p8`, Android-keystore met twee wachtwoorden, Play-serviceaccount-
         JSON) en het certificaat jaarlijks vernieuwen.
      2. **Goedkeuring.** Een GitHub-omgeving `release` met jou als verplichte
         reviewer maakt dat er niets wordt geüpload zonder jouw klik: dat
         vervangt de afspraak "niets uploaden zonder dat Gerd-Jan het zegt"
         (en dan zijn de secrets alleen na die klik beschikbaar).
      3. **Volgorde.** Eerst alleen Android naar internal testing (minste
         signing-risico), daarna iOS. Mogelijk alleen uploaden zonder groep en
         zonder beta-review, zodat jij na een blik op een toestel zelf doorzet.
      4. **Aansluiting op de nummering** (3.1 build 4, intern 4.1): de workflow
         moet versie en build uit het project lezen via `scripts/version.py`
         (niet met `grep`/`sed` op `versionCode`), nooit zelf een `upload`
         doen (jij of de cloudsessie commit het nummer), nooit een interne
         build uploaden, en de notities lezen uit
         `release-notes/<versie>-<build>.md` en `android-<versie>-<build>.md`.
         `testflight_distribute.py` kan al zonder `--version/--build`; nog te
         doen is `--groups` zonder namen = alleen uploaden.
      5. **Alternatieven:** Xcode Cloud (alleen iOS, 25 gratis uur per maand,
         dan toch Actions voor Android), fastlane match (meer gereedschap dan
         nodig voor één ontwikkelaar), of zo laten en vanaf de Mac uploaden.
      6. **Beveiliging van `main`:** pull request verplicht en groene CI
         voordat een build vertrekt (optioneel).

- [x] **Wedstrijd koppelen aan een competitiewedstrijd** (gebouwd 5 oktober voor build 19, zie hierboven; live teamwedstrijden ook gebouwd op 6 oktober, SBN-vergelijking nog niet).
      Een SBN-teamwedstrijd = 4 partijen (E1–E4, singles, best of 5 tot 11).
      Uitslag = gewonnen games over de 4 partijen; competitiepunten = games + 3
      bonuspunten voor de winnaar. Winnaar (6 oktober aangepast aan het
      Algemeen competitiereglement SBN, art. 23): meeste gewonnen partijen;
      gelijk → het team met een volledige opstelling; beide volledig → meeste
      games; gelijk → meeste rallypunten; gelijk → wie E1 won. Wint een team
      zonder volledige opstelling, dan geen bonuspunten (23.8). Idee: als een coach- of
      scheidsrechterwedstrijd op de dag van een wedstrijd van Mijn team valt,
      vragen of hij erbij hoort en welke partij (E1–E4). Dan: de teamwedstrijd als
      geheel (4 partijen, stand in games), één verslag van de avond, live
      meekijken per teamwedstrijd, en vergelijken met de SBN-uitslag.
      Ook partijen die je niet hebt bijgehouden met de hand invullen (de
      game-standen, zoals bij Later instappen / Uitslag aanvullen) of later
      importeren. Voorbeeld: speelvolgorde 4-2-1-3; je speelt zelf E4 (niet
      bijgehouden, achteraf invullen), coacht daarna E2 en E1 en fluit E3: samen
      één complete teamwedstrijd.

- [x] **Badges met treden (brons, zilver, goud)** (gekozen: idee B). De huidige
      badge wordt brons; zwaardere treden erboven, bijv. 5 op een rij 5/7/10
      (goud = Perfect ten), slagbadges 4/6/8 per game, Ten out of ten 10/25/50,
      Centurion 100/500/1000, Veteran 25/50/100. Al verdiende badges blijven brons.
      Rand bepaalt de trede. Artwork: Codex, prompt in `docs/style/badge-prompt-codex.md`.
      Gebouwd voor de volgende build (zie hierboven).
- [x] **Nieuwe badges:** Rock solid (wedstrijd zonder unforced errors), Back wall
      boss (5 winners achterin), Sneltrein (game < 6 min), Vette winst
      (tegenstander in geen game boven 5), Clubicoon (10 verschillende
      tegenstanders), Rivalen (10× dezelfde tegenstander), Hand-out held (5 rally's
      op rij bij serve van de ander). Gebouwd voor de volgende build.
- [ ] **Badgecategorie voor competitiewedstrijden** (o.a. Teamspeler;
      kandidaat voor de definitieve 3.0).
- [x] **Spelersprofiel met trend over wedstrijden** (voorgesteld 5 oktober,
      gebouwd 9 oktober 2026, zie "Volgende build" bovenaan).
      *Waarom:* de analyse kijkt nu per wedstrijd (dashboard, heatmap, slagen,
      soorten fouten); een coach ziet niet of een speler vooruitgaat. Het
      profiel laat dat zien over de laatste wedstrijden, zonder nieuwe invoer.
      *Wat de gebruiker ziet:* vanuit Spelers (naast Badges) een scherm
      "Profiel" met bovenaan foto, naam, aantal wedstrijden en winstpercentage,
      en daaronder kaarten in de huisstijl:
      - **Vorm:** de laatste 10 beslissingen als rij bolletjes (W/V, oranje en
        gedempt) met de uitslag in games eronder; coach- én
        scheidsrechterwedstrijden tellen mee.
      - **Winners tegenover unforced errors** per game, als twee lijnen over
        de laatste 10 coachwedstrijden, met het gemiddelde van de eerste en
        de laatste 5 ("van 3,1 naar 2,4 fouten per game"). Alleen coachmodus
        heeft punttypes; staat er niets, dan toont de kaart dat.
      - **Slagen:** winnende slag met het hoogste aandeel over de periode
        (`Game.pointsWon(by:with:)`), top 3 met percentage, en de slag die het
        vaakst een unforced error opleverde.
      - **Baan:** winners en eigen fouten per rij en kant (`AreaTally`,
        `dominantRow`/`dominantSide`), als dezelfde baanweergave als in de
        analyse; sterkste en zwakste vak in één zin.
      - **Tempo:** gemiddelde rallyduur gewonnen tegenover verloren
        (`averageDurationWon/Lost`), met de trend over de wedstrijden.
      - **Tegenstanders:** top 3 met stand onderling, uit dezelfde
        geschiedenis als de carrièrebadges (`BadgeAwarder.history`,
        `BadgeAwardStore.careerHistory`).
      Elke kaart heeft een periode-keuze: laatste 10, laatste 25, alles.
      *Hoe te bouwen:* een pure `PlayerTrend` in SquashAnalyzerCore die uit een
      lijst opgeslagen coachwedstrijden (`Match`) en scheidsrechterwedstrijden
      (`RefereeMatch`) per speler-id een `PlayerTrendSummary` maakt (per
      wedstrijd: datum, gewonnen, games, winners, unforced errors, slagen per
      type, `AreaTally` winners en fouten, rallyduur), met tests zoals
      `BadgeEngineTests`. Daarbovenop één gedeeld scherm `SharedPlayerTrendView`
      in SquashAnalyzerUI (rijen van kaarten, geen LazyVGrid, getallen met
      `.0` voor Skip) dat beide platformen gebruiken; de stores leveren de
      wedstrijden al (`CoachMatchStore.history`, `RefereeMatchStore.history`,
      iOS `SavedMatch`/`SavedRefereeMatch`). Lijnen tekenen met `Path` zoals de
      heatmap, geen Charts-framework (Skip kent het niet). Een speler zonder
      coachwedstrijden krijgt alleen Vorm en Tegenstanders.
      *Buiten scope (later):* vergelijken van twee spelers en AI Coach-advies over de trend (beide 4.0, besluit
      Gerd-Jan 7 november 2026), export als plaatje (die kan de `PlayerTrendSummary` dan als
      invoer krijgen).
      *Klaar wanneer:* Core-tests voor de berekeningen (ook met wedstrijden
      zonder punttypes en met "later instappen"), het scherm op iPhone en
      Android gelijk, standaard en 1,3× tekst gecontroleerd, en een regel in de
      handleiding op de website.

Vroege ideeën, nog niet uitgewerkt en zonder build (7 oktober overgenomen uit
`stand-van-zaken-2026-10-06.md` en `buildplanning-testperiode.md`):

- [x] Voortgang naar de volgende badgetrede tonen (bijv. "nog 2 tot zilver"); in 3.2 build 2.
- [x] Onderlinge stand bij Kies speler; in 3.2 build 2.
- [ ] Vergelijken met de officiële SBN-uitslag van een teamwedstrijd (na 4.0, [roadmap](roadmap.md); *Uitslag van SBN ophalen* in 3.1 build 7 is een eerste stap).
- [x] Trainingsmodus (Oefenpartij); in 3.1.
- [ ] Clubranglijst (eerste stap: het clubscherm, [voorstel](voorstel-clubscherm.md)); het clubscherm loopt parallel aan 4.0.

Notities van Gerd-Jan van 21 oktober (namen aanpassen in een lopende wedstrijd,
geavanceerde coachmodus, businessmodel): `backlog-2026-10-21.md`.

## iOS 2.2 build 17 en Android 0.4 (4), 3 oktober 2026 (geüpload)

Vergeleken met iOS 2.2 (16) en Android 0.3 (3), beide 1 oktober 2026. Stand: `main` (`b694cf5`), 3 oktober.
De live-server met foto's draait al in productie; de privacytekst staat online.

### Nieuw voor de gebruiker
- **Homepagina vernieuwd** (Clubhuis-stijl, Codex): logo, naam SquashAnalyzer en
  tagline bovenaan, Mijn team-kaart, twee gelijke tegels Coach en
  Scheidsrechter, daaronder Afgeronde wedstrijden, Spelers en Badges.
- **Stijl gelijkgetrokken:** echt zwarte schermen, dezelfde tekst- en oranjetinten
  overal, paginatitels 20 pt in gewone schrijfwijze (Coach, Scheidsrechter,
  Wedstrijden, Spelers, Instellingen...). Op Android staat de titel compact naast
  de terugpijl en staat "Spelers" niet meer dubbel.
- **Soort fout bij een unforced error:** eerst Unforced error, dan DOWN, OUT,
  SERVICE of GROND (of "Weet niet"), in tegels met uitleg. Service kan alleen bij
  de serveerder. In de analyse en het advies zie je de soorten terug.
  "Servicefout tegenstander" heet nu zo.
- **START GAME bij de eerste service:** inspelen en pauze tellen niet meer mee in
  de lengte van de eerste rally.
- **Live meekijken:** LIVE-knop bij Coach en Scheidsrechter. Grijs tot er een
  link is, rood als de wedstrijd live is. Link delen in de WhatsApp-groep;
  kijkers volgen de stand in de browser. Uit te zetten in Instellingen
  (standaard aan). De eindstand blijft 2 uur zichtbaar en wordt dan gewist;
  zonder netwerk gaat de eindstand alsnog mee zodra er weer verbinding is.
- **Foto's op de livepagina:** staat er een foto bij een speler, dan ziet wie
  meekijkt die naast de naam (een kleine versie, alleen zolang de wedstrijd live
  is). Uit te zetten in Instellingen: "Foto's van de spelers meesturen".
- **Deel score:** drie keuzes, Scorekaart, Verslag of Plaatje, met één knop
  Delen. Het plaatje heeft de spelersfoto's in de cirkels. De optie "Kort" is
  weg.
- **Badges:** ook bij "Nieuw in deze wedstrijd" tik je op een badge voor de uitleg.
  Tien op tien en Veteraan worden ook toegekend als de teller er al voorbij was.
- **Sluitknoppen:** overal dezelfde "✕ Sluiten" (zoals bij Spelers).
- **Back-up:** scheidsrechterwedstrijden gaan nu mee (iOS en Android).
  "Voeg toe" maakt geen dubbele spelers of wedstrijden meer.
- **Kaartlinks:** openen ook als de app nog niet draaide (iOS); op Android openen
  links van squashanalyzer.com direct in de app (assetlinks).

### Anders op de iPhone (door T20, gelijk aan Android)
- Coach en Scheidsrechter vragen zelf "Wedstrijd hervatten?" en hebben de
  gedeelde wedstrijdstart; een lopende wedstrijd staat niet meer in Afgeronde
  wedstrijden (de tegel biedt hem aan).
- Badges per speler en de badgecatalogus zijn de gedeelde schermen.
- Afgeronde wedstrijden: de gedeelde lijst; losse games van vroeger staan nog in
  de back-up maar niet in de lijst. Back-up maken, terugzetten, delen en een
  wedstrijd importeren staan nu in Instellingen.
- Bij "Kies speler" in de wedstrijdstart kan op de iPhone nog geen foto worden
  gekozen (dat kan in Spelers).

### Opgelost
- Scheidsrechter: de STROKE-banner verschijnt weer; Sluiten wacht tot er is
  opgeslagen; na Undo komt het eindvenster weer terug als de game opnieuw wordt
  uitgespeeld.
- Na het hervatten klopt de serveerkant (box) weer.
- Live meekijken werkte niet op Android.
- Android: een afgesloten of weggegooide wedstrijd kon terugkomen als er net nog
  een punt werd opgeslagen; afsluiten wacht nu op die opslag.
- Het deelplaatje had een doorzichtige rand.
- iPhone: de wekelijkse iCloud-back-up schrijft op de achtergrond (met extra tijd
  van iOS) in plaats van de app even te laten haperen bij wegschakelen.
- iPhone: lukt het bewaren van de API key niet, dan zegt de app dat (in plaats van
  "Opgeslagen!"); "Nieuwe wedstrijd" meldt het als de oude niet kon worden
  opgeslagen; een beschadigd bestand van een lopende scheidsrechterwedstrijd wordt
  opgeruimd; exportbestanden krijgen een veilige naam (ook met / of : in een naam).
- Android: het deelplaatje en de badgekaart worden buiten de hoofdthread
  gemaakt (geen hapering bij Delen); een weigerende Keystore laat de app niet
  meer crashen bij het bewaren van de API key; een wedstrijd en zijn badges
  worden samen in één keer opgeslagen.
- Android-back-up via Google laat de versleutelde API key en tijdelijke
  plaatjes buiten de back-up (die werkt op een ander toestel toch niet).
- VoiceOver/TalkBack: iconen worden niet meer als "chevron.right" voorgelezen;
  STROKE-knoppen noemen de speler, de uitslag wordt als één
  zin voorgelezen, de verborgen L/R-keuze van de ontvanger wordt overgeslagen.

### Onder de motorkap
- Automatische tests op GitHub bij elke push (projectregels, live-server, Core
  in Swift en Kotlin, iOS, Android) en `scripts/lint.sh` (T23).
- Extra tests voor deelteksten, Stop, AI-modelkeuze, live, herstel en import (T25).
- Taal: alleen Nederlands, squashtermen blijven Engels (T24).
- SwiftData V7 (`SavedPoint.errorKind`), Room 9. Back-upformaat 3 alleen als er
  scheidsrechterwedstrijden in zitten, anders 2 zoals voorheen.
- Serviceregel en wedstrijdstand op één plek in Core (`ScoringEngine`).
- Live-server (`live.squashanalyzer.com`) met limieten per IP en op kijkers.
- Kaartlinks begrensd op lengte en uitpaklimiet (bescherming tegen zip-bombs).
- Opruiming: dode code, lege bestanden en publieke tuples weg (T15, T16).
- Scoreschermen tekenen niet meer elke seconde helemaal opnieuw (alleen de klok
  tikt); badges één keer berekend; spelerslijst telt badges in één keer (T18).
- Eén geteste opslaglogica voor coach en scheidsrechter (`SessionSaver`, T19).
- iPhone draait coach, scheidsrechter, analyse en Afgeronde wedstrijden nu op
  dezelfde gedeelde schermen als Android (T20); ruim 4.000 regels iPhone-code weg.
  De back-upknoppen (iCloud, terugzetten, delen, importeren) staan in Instellingen.
- Knoppen overal gelijk (één `ActionButton`: gevuld, met rand of alleen tekst) (T17).
- Alle kleuren uit één bron (`SharedColors`, volgens de stijlgids); oude
  LED-/hardware-onderdelen weg (T17). Zichtbaar: het blauw in de analyse is iets
  lichter, gedempte tekst op badges/dashboard een fractie donkerder.

### Nog doen vóór de upload
- [x] Testen op Gerd-Jans iPhone en de Android-telefoon (ook met vergrote tekst).
- [x] Screenshots App Store en Play, en de handleiding op de website.
- [x] Releasenotes schrijven uit dit overzicht (`release-notes/`); `concept-volgende-build.md` is verouderd.
- [x] Privacytekst (live meekijken: 2 uur bewaren, foto's) gepubliceerd (3 okt).
- [x] Website bijwerken (homepage, nieuws).
- [x] Google Play Gegevensveiligheid: Naam en Foto's toegevoegd (3 okt, via de API).

## Backlog (gemeld door Gerd-Jan, 3 oktober)

- [x] Livepagina: bij een lange naam (Bombardino) is "rechts" niet meer te lezen.
      Een lange naam mag over 2 regels; daaronder in klein lettertype een
      bolletje voor wie serveert en aan welke kant. Klaar 3 okt (server, geen
      nieuwe build nodig), samen met de huisstijl op de livepagina.

Verder na build 17 (alleen website en server, geen app-build):
- Website en livepagina in de huisstijl Clubhuis; Material-iconen zoals in de app.
- Oude TestFlight-builds verlopen automatisch (`scripts/testflight_expire_old.py`).

## iOS 2.2 build 16 en Android 0.3 (3), 1 oktober 2026

Zie `release-notes/2.2-16.md` en `release-notes/android-0.3-3.md`.
