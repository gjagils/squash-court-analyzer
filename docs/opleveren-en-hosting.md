# Opleveren en hosting (opzet van 6 oktober 2026; stand van de releases bijgewerkt op 10 november 2026)

Dit is het document voor iedereen (mens, Claude Code, Codex) die iets moet
bouwen, testen, uitrollen of opleveren. Het is bijgewerkt na de verhuizing van
de NAS naar Cloudflare (5 oktober 2026) en na het bouwen van live
teamwedstrijden (6 oktober). Wat er in de app gebeurt staat in
`ARCHITECTURE.md`; de lopende wijzigingen per build in
`docs/wijzigingen-builds.md`.

## 1. Wie draait wat

| Onderdeel | Waar het draait | Code | Uitrollen |
| --- | --- | --- | --- |
| Live meekijken (wedstrijd en teamwedstrijd) `live.squashanalyzer.com` (alias `beta.squashanalyzer.com`) | Cloudflare Worker `squash-live-beta` met Durable Objects `LiveSession`, `LiveLimiter` en `TeamSession` (SQLite) | `server/live-worker` | Automatisch bij een push naar `main` die `server/live-worker/**` raakt (`.github/workflows/deploy-live-beta.yml`), of met de hand: `cd server/live-worker && npx wrangler deploy` |
| Website `squashanalyzer.com` en `www` | Cloudflare Worker met statische assets `squashanalyzer-site` | `website/` + `server/website-worker/wrangler.jsonc` | **Met de hand vanaf de Mac**, vanuit de repo-root: `npx wrangler deploy -c server/website-worker/wrangler.jsonc` |
| Apps | TestFlight (iOS), Google Play testtracks (Android) | `SquashAnalyzer/`, `Android/`, `Packages/` | Scripts in `scripts/`, zie 4 |
| NAS (Portainer-stacks 85 = website, 109 = live Node-server) | Draait nog, **alleen als reserve**; van buiten niet meer bereikbaar (tunnel-hostnames en DNS-records zijn weg) | `deploy/website-nginx.conf`, `server/live` | Niet meer bijhouden; de NAS-kopie van de website is verouderd |

Gevolgen van de verhuizing:

- **De website wordt niet meer via Portainer gepubliceerd.** Actuele
  instructies gebruiken de `wrangler deploy` hierboven. Verwijzingen naar
  Portainer in historische plannen beschrijven de vroegere situatie.
- **De map `website/screenshots/` staat buiten git.** Een deploy moet dus vanaf een checkout waar die map staat (de
  hoofdcheckout van Gerd-Jan), of kopieer hem eerst naar je worktree. Daarom staat de GitHub-workflow voor de website
  (`deploy-website.yml`) bewust uit (alleen met de hand te starten): hij zou een site zonder screenshots uploaden.
  `website/teams/` (teamzips met namen en foto's) is sinds 7 november 2026 niet meer nodig: de teamimport is uit de code.
  Een deploy zonder die map haalt de oude zips offline; de map blijft in `.gitignore` en mag nooit gecommit worden.
- **De live-server is losgekoppeld van app-builds.** Hij gaat live zodra een
  wijziging op `main` staat, ook als er nog geen nieuwe build is. Houd de API
  daarom **achterwaarts compatibel** met de builds die testers hebben
  (iOS 2.2 (18), Android 0.5 (5), later 3.0 build N): nieuwe endpoints erbij is veilig,
  bestaande aanpassen niet. De teamendpoints (`/api/team…`, pagina `/t/<id>`)
  zijn nieuw en worden door oudere builds simpelweg niet gebruikt.
- **De app wijst alleen nog naar `https://live.squashanalyzer.com`.** De
  schakelaar Alfa/Beta is uit de app gehaald voordat hij in een build zat;
  `LiveShare.serverKey` bestaat nog maar wordt niet gelezen.
- **De Node-server (`server/live`) heeft geen teamendpoints.** Vallen we terug
  op de NAS, dan werkt live meekijken per partij wel, live teamwedstrijden niet.
- **Terugvallen op de NAS** = custom domain van de Worker af en in Cloudflare
  Zero Trust de public hostname opnieuw toevoegen (tunnel
  `2b05ba07-fadb-4248-a867-6df79718ae59`; website → `http://192.168.68.120:3001`,
  live → `http://192.168.68.120:3002`). Details en geschiedenis:
  `docs/archief/hosting-verhuizing.md`. Of de NAS ooit helemaal weg mag, beslist
  Gerd-Jan.
- **Een Worker terugdraaien**: `npx wrangler rollback` (of de commit
  terugdraaien en laten deployen).

Cloudflare-account: login `gerdjanvangils@gmail.com`; `wrangler` is op de Mac
via OAuth ingelogd (`npx wrangler whoami`). De GitHub-secrets
`CLOUDFLARE_API_TOKEN` en `CLOUDFLARE_ACCOUNT_ID` staan in de repo. Valkuilen
bij Cloudflare:

- Fout 10063 "You need a workers.dev subdomain": één keer Workers & Pages in
  het dashboard openen, daarna opnieuw deployen.
- Fout 100117 bij een custom domain op een naam die al een (tunnel-)record
  heeft: eerst dat DNS-record verwijderen.
- Direct na een deploy kan `/health` een paar seconden een 500 geven (eerste
  aanroep van het limiter-object).
- Logs: dashboard → Worker → Observability (alleen methode, pad en status).
- `wrangler pages project create` maakt geen pages.dev-project meer maar een
  Worker; daarom bestaat `server/website-worker/wrangler.jsonc`.
- **DNS-wijzigingen en deploys doet Gerd-Jan zelf of buiten de automodus van
  Claude Code**: de classifier weigert ze als "Production Deploy".

## 2. Live meekijken in het kort

- Per wedstrijd: `LiveSession` (stand, foto's, schrijfsleutel, twee uur
  idle-alarm), kijkpagina `/l/<id>`.
- Per teamwedstrijd (nieuw): `TeamSession`, API `/api/team…`, kijkpagina
  `/t/<id>`. Eén gedeelde schrijfsleutel per teamwedstrijd; de uitnodiging is
  `id.key` (de **uitnodigingssleutel**; de startende telefoon houdt daarnaast een
  **eigenaarssleutel** voor stoppen en de teamnamen) als link (`https://squashanalyzer.com/team/#<id>.<key>`), als code of
  als `squashanalyzer://team#…`. De app werkt de gekozen partij bij; de
  gedeelde sleutel geeft technisch schrijfrecht op alle partijen. Lege namen blijven leeg op de server; pagina en app tonen dan de
  teamnaam met de partij erachter ("Delft 7 E1"). Alles wordt twee uur na de
  laatste update gewist. Ontwerp en beslissingen:
  `docs/plan-live-teamwedstrijd.md`; codepad: sectie Competitie in
  `ARCHITECTURE.md`.
- Opslag: live-inhoud staat tijdelijk in persistente Durable Object-opslag
  (SQLite); het alarm verwijdert de sessie-inhoud na twee uur zonder
  stand-update. De limiter bewaart apart technische aanmaakadministratie.
- Privacy: teamnamen, datum, voornamen, stand en (bij losse wedstrijden
  optioneel) kleine spelersfoto's gaan naar de server; de tekst staat in `website/privacy.html`.
  Wijzig je wat er verstuurd wordt, pas die tekst dan ook aan.

## 3. Bouwen en testen

Alles draait lokaal op de Mac. Eisen: Xcode, Skip, Android Studio.

| Wat | Commando |
| --- | --- |
| Core (incl. Skip-transpilatie en de Kotlin-tests) | `cd Packages/SquashAnalyzerCore && swift test` (ook: `skip test --project Packages/SquashAnalyzerCore`, niet `--package-path`) |
| iOS-tests | `xcodebuild test -project SquashAnalyzer.xcodeproj -scheme SquashAnalyzer -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -only-testing:SquashAnalyzerTests` |
| Android unit-tests en debug-APK | `cd Android && export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home" ANDROID_HOME=$HOME/Library/Android/sdk && ./gradlew testDebugUnitTest assembleDebug` |
| Mijn team tegen de echte SBN-site (alleen op verzoek; één teampagina en zijn poule) | `cd Packages/SquashAnalyzerCore && SBN_LIVE_TEAM=1 swift test --filter TeamLinkLiveTests` (of `SBN_LIVE_TEAM=<teamlink>`); zonder die variabele wordt hij overgeslagen |
| Worker | `cd server/live-worker && npm test` (21 tests) |
| Node-reserve | `cd server/live && node --test` |
| Lint (incl. versiecontrole iOS/Android en `scripts/test_version.py`) | `scripts/lint.sh` |
| Teamwedstrijd op twee nagebootste telefoons (starten, vanzelf meedoen, tellen, hervatten, weggooien, verwijderen, opnieuw meedoen, herinstallatie), tegen de account- en live-Worker lokaal op de Mac; geen schermen en geen pushbezorging | `scripts/team-scenarios.sh` (start en stopt de Workers zelf; in de gewone `swift test` wordt hij overgeslagen) |

Regels voor tests op toestellen:

- **Nooit `connectedDebugAndroidTest` met de Samsung A13 (serienummer
  `RF8W10L1P6N`) aangesloten**: Gradle verwijdert de app en daarmee de data
  van Gerd-Jan. Zet `ANDROID_SERIAL=emulator-5554` en geef bij `adb` altijd
  `-s <serienummer>` mee. Een nieuwe build op de telefoon: `adb -s RF8W10L1P6N
  install -r Android/app/build/outputs/apk/debug/app-debug.apk`. Raak
  systeemdialogen op zijn telefoon niet aan. Het toestel moet met dezelfde
  debug-sleutel zijn geïnstalleerd; zit er een Play-versie op, dan is
  verwijderen (en dus data kwijt) de enige weg: vraag eerst.
- iPhone 16 Pro (UDID `00008140-0002683C0CE2801C`): bouwen met
  `xcodebuild build -configuration Debug -destination 'id=<udid>' -allowProvisioningUpdates`
  en installeren met `xcrun devicectl device install app`.
- SwiftData-schema V7 is bevroren (staat op de telefoon van Gerd-Jan); een
  modelwijziging betekent V8 met migratie. Competitie bewaart zijn data
  daarom in een JSON-bestand (`JSONFileTeamMatchStore`) en niet in
  SwiftData of Room.
- Skip-valkuilen (geen `CharacterSet`-splitsen, geen `lastIndex(of:)`,
  `Double` wordt als `1.79E12` gecodeerd dus gebruik `Int64`, alleen
  SF Symbols met een Android-mapping in `AppSymbol.swift`, enzovoort): zie
  `docs/android-port.md`.
- Ontwerp: het scheidsrechtersscherm is de visuele referentie (vlak, omlijnd,
  getint; geen glanzende `HardwareButton`s). Zie `docs/style/README.md`.

## 4. Opleveren naar testers

**Er wordt niets geüpload naar TestFlight of Google Play zonder dat
Gerd-Jan dat zegt.** Stand 30 november 2026: **4.1 (build 4) staat in de App Store en Google Play** (App Store sinds 29 november 19:34, Play-pagina toont 4.1 (4)); homepage nl/en en testen.html zeggen "in de stores". Eerder, 29 november 2026 (middag): **4.1 build 4 is de productiebuild en is ingediend.** Gerd-Jan stopte eerst het indienen van build 3 om de beveiligingsfix mee te nemen; die zit in de account-Worker (teamsleutel hoogstens eens per dag wisselen, migratie 0009, beide die ochtend live), in de app is sinds build 3 alleen de testersknop erbij. Apple: build 4 aan versie 4.1 gekoppeld en ingediend (`asc_version.py --version 4.1 --build 4 --submit`, WAITING_FOR_REVIEW, automatisch vrijgeven na goedkeuring; teksten uit `release-notes/store-4.1/`, schermafbeeldingen van 4.0 meegekomen); build 4 staat ook in TestFlight (Squashteam, bètareview, `--keep-old`). Google: versionCode 4010400 in de testtracks en uitgerold naar productie, alle landen (`play_upload.py --production`, notitie `release-notes/android-4.1-production.md`), Google beoordeelt hem; Play-listing met de nieuwe eerste regel. Vooraf: toestellentest geslaagd op build 4 (Android 16 en 17, 0 lay-outpunten, 0 mislukte stappen; het script gebruikt sinds die dag alleen zijn eigen AVD en probeert installeren opnieuw). Website: homepage nl/en "Nieuw: versie 4.1, ingediend", testen.html "testronde afgerond". Eerder, 23 november 2026: **4.0 (build 8) staat in de App Store en Google Play**; homepage, nieuwsblok en testen.html zijn op "in de stores" gezet. Eerder, 22 november 2026: **4.0 build 8 is de productiebuild en is ingediend.** Apple: build 8 aan versie 4.0 gekoppeld en ingediend (`asc_version.py --version 4.0 --build 8 --submit`, review submission WAITING_FOR_REVIEW, automatisch vrijgeven na goedkeuring); Google: versionCode 4000800 uitgerold naar productie, alle landen (`play_upload.py --production`), Google beoordeelt hem. Vooraf: toestellentest geslaagd (Android 16 en 17, 0 lay-outpunten, 0 mislukte stappen; de route in `scripts/android_devices.py` kende de vraag naar de partij en de rij *Volg een andere wedstrijd* nog niet), `WhatsNew.perBuild` op `false`, privacylabel gepubliceerd (vijf typen, gekoppeld aan de gebruiker, geen tracking), testaccount voor App Review aangemaakt, teksten en 8 iPhone-schermafbeeldingen (met `team-match`) in ASC, Play-tekst bijgewerkt (Play-screenshots zijn nog die van 2 november). iOS-archief met `scripts/ios_archive.py --upload`. Website: testblok 4.0 van de homepage, `testen.html` zegt dat de testronde is afgerond. **Na goedkeuring nog te doen:** homepage en `testen.html` op "in de stores" (nieuwsblok), de Engelse handleiding en badgepagina controleren, Android-schermafbeeldingen voor Play, `testflight_expire_old.py` niet nodig. Eerdere stand 21 november 2026, 14:15: **4.0 build 7** is geüpload naar TestFlight (Squashteam, wacht op de bètareview, met `--keep-old`) en naar de Play-testtracks internal, alpha en Google Group (versionCode 4000700); website gepubliceerd; de account-Worker draait met migratie 0008 (`push_tokens.start`). Build 7 is een testbuild (een van de laatste vóór productie): `WhatsNew.perBuild` staat nog aan en de toestellentest is niet gedraaid. Let op bij Android: na Swift-wijzigingen faalt Gradle soms op `LiveNames.isLetter ... internal`; dat is half bijgewerkte Skip-uitvoer, op te lossen met `rm -rf Packages/SquashAnalyzerUI/.build/plugins/outputs/squashanalyzerui Packages/SquashAnalyzerUI/.build/plugins/outputs/squashanalyzercore Packages/SquashAnalyzerUI/.build/gradle-skip-stamp` en opnieuw bouwen. Eerder die dag: **4.0 build 6** is geüpload naar TestFlight (Squashteam, wacht op de bètareview, met `--keep-old`) en naar de Play-testtracks internal, alpha en Google Group (versionCode 4000600); website gepubliceerd; de account-Worker draait met migratie 0007 (pushtokens voor *Je team is begonnen*). Let op bij bouwen: op 21 november was de Gradle-cache (`~/.gradle/caches`) tussendoor gewist en liep de Mac tot onder 4 GB vrij; een daemon die naar de oude cache wijst geeft "android_jar-snapshot.bin (No such file)": `gradle --stop` en opnieuw. Stand 18 november 2026: **4.0 build 5** is geüpload naar TestFlight (groep Squashteam, wacht op de bètareview; met `--keep-old`, want zonder vervalt ook 3.2 (4), de build die in de App Store staat) en naar de Play-testtracks internal, alpha en Google Group (versionCode 4000500); website gepubliceerd. In productie staat nog 3.2 (build 4). `bundleRelease` liep op R8 vast met de 2 GB heap uit `Android/gradle.properties`; met `-Dorg.gradle.jvmargs=-Xmx8g` op de regel ging het goed, en sinds 18 november staat `-Xmx8g -XX:MaxMetaspaceSize=1g` in `Android/gradle.properties`. Stand 9 november 2026: **in productie staat 3.2 (build 4) op iOS en Android** (App Store
en Google Play; de App Store zette hem op 8 november live, Google Play stond er op 9 november mee). 4.0 build 1 wacht in TestFlight op de bètareview van Apple.
Stand 8 november 2026 (later): **4.0 build 1** staat in TestFlight (Squashteam) en de Play-testtracks, met het spelersaccount aan. Stand 8 november 2026: **3.2 (build 4) is ingediend** bij de App Store
(`scripts/asc_version.py --version 3.2 --build 4 --submit`, na `scripts/upload_screenshots.py --version 3.2`)
en uitgerold in Google Play-productie (`scripts/play_upload.py --production`, Google beoordeelt hem); tot de
goedkeuring staat 3.1 in de stores. Daarna door naar 4.0. Stand 2 november 2026: **in productie staat 3.1 (build 9) op iOS en
Android** (App Store en Google Play, ingediend op 1 november met `scripts/asc_version.py
--version 3.1 --build 9 --submit` en `scripts/play_upload.py --production`, beide binnen een dag
goedgekeurd). De volgende testronde begint met `scripts/version.py set 3.2` en `upload` voor build
1. De oudere stand hieronder blijft staan als geschiedenis. Stand 23 oktober 2026: in productie staat **iOS 3.0**
(App Store, versie 3.0 zichtbaar op de storepagina op 23 oktober; dat is 3.0
build 6 van 22 oktober). **Android heeft nog niets in productie**: 3.0 build 6
staat in de Play-testtracks (internal, alpha, Google Group testers), de
productietoegang is op 20 oktober toegekend en de productierelease (volledige
uitrol, alle landen) is op 22 oktober om 15:55 ingediend; op 23 oktober staat
die op "Wordt beoordeeld" en bestaat de publieke Play-pagina nog niet. Wat hierna komt is
een nieuwe testronde **3.1 build 1** of een bugfix op 3.0 (nummering
hieronder).

### Versienummers (besluit Gerd-Jan, 6 oktober 2026)

Sinds 2 december 2026 geldt hetzelfde schema voor al Gerd-Jans apps, met drie vaste
termen: **Productie** (App Store en Google Play), **Test** (TestFlight en de
Play-testtracks) en **Lokaal** (eigen telefoon). De regels, een uitgewerkt voorbeeld en de
git-tags per laag (`test/4.2-1`, `productie/4.1-4`) staan in [versies.md](versies.md);
hieronder wat er voor SquashAnalyzer bij hoort. Wat hier "intern" heet, is Lokaal.

```
3.1 build 4      de 4e upload naar testers (TestFlight / Google Play) van versie 3.1
3.1 build 4.1    de 1e interne uitlevering daarna (eigen iPhone of Android-telefoon)
```

- **Versie** (3.1) is op iOS en Android gelijk. Een nieuwe testronde is een
  nieuwe versie; een productierelease is een hele versie: na de testperiode
  gaat 3.0 naar de App Store en Google Play (de laatst geteste build, dus de
  testbuilds van nu zijn 3.0 build 1, 2, …), daarna begint 3.1 met build 1.
  Een 2.2 komt niet meer: die staat alleen als concept in App Store Connect.
- **Build** begint bij elke versie opnieuw bij 1 en gaat bij elke upload naar
  testers met 1 omhoog. **Intern** is de teller achter de build (4.1, 4.2, …);
  die telt alleen lokaal en komt nooit in een store.
- Wat in git staat is de **laatste upload** (`3.0 build 0` = nog niets
  geüpload). Het script `scripts/version.py` beheert de nummers en houdt iOS
  en Android gelijk; verander ze niet met de hand:

| Commando | Doet |
| --- | --- |
| `scripts/version.py show` | Productie, Test en Lokaal op een rij |
| `scripts/version.py tag` | git-tag `test/4.2-1` op de geüploade commit; met `--productie` de tag `productie/4.2-1` zodra die build live staat |
| `scripts/version.py set 3.1` | nieuwe versie, build 0 |
| `scripts/version.py upload` | build + 1, vlak voor een upload (daarna committen) |
| `scripts/version.py internal --new` | telt een interne uitlevering (4.1, 4.2, …); niets om te committen (`.internal-build` is lokaal) |
| `xcodebuild … $(scripts/version.py internal --xcode)` | iOS-build voor je eigen telefoon met dat nummer |
| `./gradlew assembleDebug $(../scripts/version.py internal --gradle)` | Android-build met dat nummer (vanuit `Android/`) |

- **iOS** laat `CURRENT_PROJECT_VERSION` met punten toe (`4.1`, tot drie
  getallen) en eist alleen dat het binnen één versie oploopt. **Android**
  eist een geheel getal dat altijd oploopt en nooit opnieuw begint; daarom is
  `versionCode = 1.000.000 × hoofdversie + 10.000 × tweede getal + 100 ×
  build + intern` (3.1 build 4 = 3010400, 3.1 build 4.1 = 3010401). De
  `versionName` is `3.1 (4)` of `3.1 (4.1)`. Alle drie de waarden zijn groter
  dan de laatste Play-upload (versionCode 5).
- De upload-scripts lezen de nummers uit het project: `testflight_distribute.py`
  neemt versie en build zelf en weigert een build 0 of een interne build;
  `play_upload.py` gebruikt `3.1 (4)` als releasenaam.

Volgorde bij een externe build:

1. Alles op `main` en groen (CI, plus lokaal de suites uit 3). De live-Worker
   wordt bij de push automatisch uitgerold; controleer `/health` op
   `https://live.squashanalyzer.com`.
   De toestellentest (`scripts/android_devices.py release`, ongeveer 30 minuten,
   [uitleg](toestellentest.md)) hoort sinds 10 november 2026 alleen vóór een **productierelease**,
   niet bij elke testbuild (Gerd-Jan). Zonder geslaagde run stoppen `play_upload.py --production(-draft)`
   en `asc_version.py --submit`.
2. `scripts/version.py upload` (build + 1 voor beide platforms), committen en
   `scripts/version.py tag` (tag `test/<versie>-<build>`; daarna `git push --tags`).
   Een nieuwe testronde begint met `scripts/version.py set 3.1`, daarna
   `upload` voor build 1.
3. Releasenotes in het Nederlands: `release-notes/<versie>-<build>.md` (iOS,
   bijvoorbeeld `3.0-1.md`, geen emoji, App Store Connect weigert ze) en
   `release-notes/android-<versie>-<build>.md` (maximaal 500 tekens). De tekst staat voorbereid in `docs/wijzigingen-builds.md`,
   inclusief het stuk over de nieuwe hosting.
4. iOS: `scripts/ios_archive.py` (archiveert Release met de Firebase-sleutel uit
   `~/.android-keys/google-services.json` op de xcodebuild-regel en weigert door te gaan als de sleutel
   niet in het archief zit; zonder argument uploadt het niets, met `--upload` exporteert het naar
   App Store Connect met `destination upload`), daarna
   `scripts/testflight_distribute.py --notes release-notes/X-N.md`
   (zet de notities, voegt toe aan groep Squashteam, dient in voor
   bèta-review en laat oude builds vervallen; draai
   `scripts/testflight_expire_old.py` nogmaals na goedkeuring).
5. Android: `cd Android && ./gradlew :app:bundleRelease`, dan
   `PLAY_KEY_PATH=~/.android-keys/squash-analyzer-954a9b0e1ad9.json scripts/play_upload.py --aab Android/app/build/outputs/bundle/release/app-release.aab --notes <bestand>`
   (de sleutel expliciet: in `~/.android-keys` staan sinds 16 oktober ook de
   Firebase-bestanden; het script uploadt ook de R8-mapping)
   (internal, alpha en de Google Group-track tegelijk; `--check` toont de
   tracks). Testers van gesloten tracks zijn alleen in de console te wijzigen.
6. Schermafbeeldingen vernieuwen: `scripts/screenshots.sh`, bekijk de PNG's
   (geen rondleiding erop, het nieuwe beginscherm), dan
   `scripts/upload_screenshots.py --yes` (probeer eerst `--dry-run`); Play-listing
   met `scripts/play_listing.py` (draai die vanuit de hoofdcheckout: de
   Play-screenshots staan buiten git).
7. De website bijwerken voor de testers, alles in dezelfde ronde
   (Gerd-Jan, 16 oktober 2026):
   - **`website/testen.html`** ("Wat valt er te testen?", waar de
     Play-releasenote naar linkt): het buildnummer en de datum bovenaan, het
     blok "Nieuw in deze versie" met de nieuwe features en "Probeer vooral"
     (de tekst van de releasenotes, uitgebreider), en het blok van de vorige
     build schuift door naar "Nieuw in build N" / "Uit eerdere versies";
   - **`website/index.html`** (en `en/index.html`): alleen als de feature op de homepage hoort;
   - **de handleiding** (`website/handleiding/iphone.html` en `android.html`,
     per tegel één sectie) en, als er gegevens bij komen, **`privacy.html`**;
   - dan publiceren met `npx wrangler deploy -c server/website-worker/wrangler.jsonc`
     **vanuit de hoofdcheckout** na `git pull --ff-only` (daar staan
     `website/screenshots/`, die buiten git valt), en
     controleren op squashanalyzer.com. In het rapport vermelden wat er
     veranderd is.
8. **Nieuw in … (carrousel, `WhatsNew` in `Onboarding.swift`):** tijdens een testronde komt hij bij elke
   nieuwe build één keer terug (`WhatsNew.perBuild = true`; Gerd-Jan, 10 november 2026). Kijk vóór elke
   upload of de pagina's nog kloppen. **Voor de build die naar productie gaat** zet je `perBuild` op
   `false` (staat sinds 22 november 2026 op `false`): dan zien gebruikers hem één keer per versie, zoals Nieuw in 3.2. Bij een nieuwe versie
   `currentVersion` ophogen en de pagina's vervangen.
9. `docs/wijzigingen-builds.md`: het blok "Volgende build" krijgt de kop met
   het nummer (bijvoorbeeld "3.0 build 1") en "(geüpload)".

### Vóór de upload van 3.0 build 4: live score op je vergrendelscherm (klaargezet 16 oktober 2026)

Met deze build stuurt de app voor het eerst een push-token naar de live-server
en gaan er per teampartij foto's mee (`docs/plan-live-vergrendelscherm.md`).
Wat Gerd-Jan met de hand moet doen, naast de volgorde hierboven:

Stand 10 november 2026: deze lijst is geschiedenis. 3.0 build 4 is op 16 oktober geüpload en
3.0, 3.1 en 3.2 staan sindsdien in de stores, met live volgen erin. De open vinkjes hieronder
zijn op 10 november niet één voor één nagekeken in App Store Connect en de Play Console, behalve
waar het erbij staat.

- [x] **Productie-Worker**: de geheimen `APNS_KEY`, `APNS_KEY_ID`, `APNS_TEAM_ID`
      en `FCM_SERVICE_ACCOUNT` staan sinds 16 oktober 2026 op `squash-live-beta`
      (zie `server/live-worker/README.md`); `/api/push` geeft `{"ios":true,"android":true}`.
- [ ] **App Store Connect, App-privacy (privacylabel)**: controleren dat
      *Naam*, *Foto's of video's* en *Overige gebruikersinhoud* (App-functionaliteit,
      niet gekoppeld aan de identiteit, geen tracking) erin staan, zoals
      `SquashAnalyzer/PrivacyInfo.xcprivacy` al declareert; foto's gaan nu ook per
      teampartij mee. Het APNs-pushtoken is geen apparaat-ID in de zin van
      Apple's lijst (niet gecontroleerd in de Apple-documentatie: twijfel je,
      kijk dan bij *Identifiers → Device ID*).
- [ ] **Google Play, Gegevensveiligheid (Data safety)**: *Apparaat- of andere
      ID's* aanvinken (het FCM-registratietoken van Firebase Cloud Messaging):
      verzameld, niet gedeeld, doel *App-functionaliteit*, versleuteld verzonden
      (HTTPS), optioneel (alleen als je een wedstrijd volgt), verwijderbaar
      (Stoppen; anders weg met de wedstrijd, 2 uur na de laatste stand). Ook
      *Naam* en *Foto's* (live meekijken, optioneel, App-functionaliteit) als
      die er nog niet staan.
- [ ] **Ondertekening iOS**: push (`aps-environment`) en de App Group
      `group.com.squashanalyzer.app` regelt automatische ondertekening bij het
      archiveren (`-allowProvisioningUpdates`), maar de App Group en de App ID
      `com.squashanalyzer.app.LiveActivity` moeten bij Apple bestaan. Vanaf de
      command line lukte dat op 16 oktober niet (zie "Nog open" in het plan):
      eenmaal in Xcode inloggen en een build voor de iPhone maken, of beide in
      het Developer-portaal aanmaken.
- [x] **Android-release** (het bestand staat er, gezien op 10 november 2026): `~/.android-keys/google-services.json` moet er zijn,
      anders bouwt de app wel, maar zegt Volgen "Deze server kan de stand nog niet
      naar je telefoon sturen" (`FirebaseConfig.isAvailable` is dan false).
- [x] **Privacybeleid** (`website/privacy.html`, bijgewerkt op 16 oktober; de
      gepubliceerde pagina is op 10 november 2026 gelijk aan `main`) en de handleiding (sectie *Wedstrijd volgen*) publiceren
      met de `wrangler deploy` uit 1.
- [ ] **Schermafbeeldingen voor de handleiding** (`website/handleiding/img/…`,
      414 × 900 jpg, staan in git): nog te maken, de sectie *Wedstrijd volgen*
      heeft er nu geen. Nodig: iPhone `volgen-vergrendelscherm.jpg` (losse
      wedstrijd, GAMEBAL), `volgen-team.jpg` (teamwedstrijd) en eventueel
      `volgen-island.jpg`; Android `volgen-melding.jpg` (uitgeklapte melding)
      en `volgen-team.jpg`. Zonder andere meldingen in beeld (de
      simulatorshots van 16 oktober tonen nog meldingen van het systeem).

Sleutels en geheimen staan **nooit** in de repo: App Store Connect-sleutel in
`~/.appstoreconnect/private_keys/` (sleutel- en issuer-id staan als
standaardwaarde in `scripts/asc_api.py`, te overschrijven met `ASC_KEY_ID`,
`ASC_ISSUER_ID` en `ASC_KEY_PATH`), Play-serviceaccount en uploadsleutel in
`~/.android-keys/` (wachtwoorden in `~/.gradle/gradle.properties`,
`PLAY_KEY_PATH` overschrijft), Cloudflare via `wrangler login` en de
GitHub-secrets.

## 5. Open punten (voor wie verder wil)

- **Volg-knop op iOS direct naar de app (3 november 2026):** zet `/volg` en `/volg/*` in de AASA zodra de build met
  de `/volg`-link een tijdje in de App Store staat, en publiceer de website. Reden en stand: `docs/bewuste-keuzes.md`.
- **De feature freeze van 11 oktober 2026 is voorbij** (hij gold tot de productie-uitrol van 3.0).
  Nieuw werk gaat nu naar 4.0 (besluit Gerd-Jan, 7 november 2026; zie `docs/roadmap.md`).
- Notities van Gerd-Jan van 21 oktober 2026 (namen aanpassen in een wedstrijd vóór de release;
  geavanceerde coachmodus en businessmodel na de release): `docs/backlog-2026-10-21.md`.
- **Gebruikscijfers van live meekijken** (gebouwd 23 oktober 2026, zonder herleidbaarheid; zie
  `docs/voorstel-gebruikscijfers.md` en de README van de Worker): de Worker telt per dag; Gerd-Jan
  moet nog `npx wrangler secret put STATS_KEY` zetten om `/api/stats` te kunnen lezen. De app-kant
  (veld `platform`) staat op `main` (`LiveShare.swift`, `LivePlatformTests`); de branch
  `claude/gebruikscijfers-app` bevat dezelfde wijziging en is niet meer nodig (10 november 2026).
- **Weekrapport per mail** (sinds 23 oktober 2026): elke zaterdag 07:40 een geplande taak die
  `scripts/weekly-stats.py` draait en het rapport via Cirrux naar info@squashanalyzer.com
  stuurt; zie `docs/weekrapport.md` voor de twee sleutels die Gerd-Jan nog moet zetten.
- **3.0 stond live op iOS en Android** (stand 25 oktober 2026; inmiddels 3.2, zie 4): App Store sinds 23 oktober,
  Google Play publiek (`com.squashanalyzer.android`, gecontroleerd op 25 oktober). De releasehomepage
  is op 25 oktober `website/index.html` geworden (de map `website/beta/` is weg), met werkende
  Play-knoppen op de NL- en EN-homepage; `testen.html` verwijst nu eerst naar de stores. De gesloten
  test (Google Group testers) kan blijven voor 3.1.
- Live teamwedstrijd is getest tussen iOS-simulator en Android-emulator, en
  door Gerd-Jan op de iPhone en de A13 (9 oktober 2026).
- Vergelijken met de SBN-uitslag en een badgecategorie Teamspeler (zie
  `docs/competitie-vervolg.md`).
- De NAS-stacks 85 en 109 opruimen zodra Gerd-Jan de reserve niet meer wil.
- Testeraanmeldingen via Testers Community (Cirrux, aanmeldingen onder de
  naam "squashanalyzer") afhandelen: toevoegen aan de Google Group van de
  track "Google Group testers" en een antwoordmail sturen. Planning van de
  testperiode: `docs/buildplanning-testperiode.md`.
- Google's pre-launch report voor Squash Analyzer is nog niet gegenereerd (Pre-lanceringsrapport leeg; Gerd-Jan laat het gaan, 6 oktober).
