# Voorstel: coachen afgestemd op het toestel (Android)

Status: **de code staat klaar op de branch `claude/coachen-per-toestel`, niet op `main`; niets is
gecompileerd, gebouwd of getest** (29 december 2026, cloudsessie zonder Swift, emulator of telefoon). De
grenzen hieronder komen uit de code, de eerdere metingen in `docs/toestellentest.md` en openbare cijfers;
wat geschat is staat erbij. Er is in deze sessie niets op een toestel gemeten. De vier open vragen zijn
dezelfde dag door Gerd-Jan beantwoord; zie "Besluiten". Wat er gebouwd is en wat je op de Mac moet draaien
staat onder "Wat er op de branch staat".

## Aanleiding

Testers melden dat coachen op oudere of kleinere Android-toestellen niet soepel werkt. Het risico: iemand
probeert Coach, raakt teleurgesteld en legt de hele app weg, terwijl Scheidsrechter en het delen van de
score met het team op hetzelfde toestel wel goed werken. Doel: op zo'n toestel de juiste manier van coachen
aanbieden of eerlijk waarschuwen, en de rest van de app ongemoeid laten.

## Wat er al is

- **Twee manieren van coachen** (`CoachInputMode`, 31 oktober 2026): *Uitgebreid* (wie, hoe, waar, welke
  slag: vier stappen per punt) en *Eenvoudig* (wie en waar: twee stappen). Standaard Uitgebreid; één keer
  gevraagd bij de eerste coachopzet (`CoachInputModePrompt`), daarna te wisselen in Instellingen en met de
  schakelaar *Invoer* op het coachscherm.
- **Compacte opzet op een kort scherm**: onder 705 dp beschikbare hoogte wordt het scorebord één regel
  (`CoachScoringView.compactEntryHeight`), onder 380 dp breed valt de titel weg (`narrowWidth`). De baan is
  minstens 300 dp hoog; past dat niet, dan scrollt het middendeel (`minimumCourtHeight`, `FitOrScroll`).
- **Android al lichter gemaakt na de A13** (3 november 2026): geen animatie tussen de stappen
  (`stepChange`), een vlakke baanvloer in plaats van twee verlopen (`CourtView.courtFloor`), en de
  tekstgrootte telt tot 1,3 (`FontScaleCap`).
- **Geen toestelgegevens**: de gebruikstelling stuurt bewust geen model of Android-versie mee
  (`docs/voorstel-gebruikstelling-app.md`). Eigen cijfers over welke toestellen gebruikers hebben zijn er dus
  niet in de repo.

## Twee verschillende problemen

"Oud of klein" zijn twee assen die elkaar niet dekken:

1. **Ruimte** (schermhoogte in dp, na aftrek van de systeembalken). Hangt af van het scherm én van
   schermzoom en tekstgrootte. Een nieuwe Galaxy A57 met schermzoom heeft minder ruimte (701 dp) dan de
   oude A13 (784 dp op de emulator).
2. **Snelheid** (processor en geheugen). De Samsung Galaxy A13 is hier het ijkpunt: groot scherm, maar een
   Exynos 850 met alleen zuinige Cortex-A55-kernen en 3, 4 of 6 GB werkgeheugen
   ([GSMArena](https://www.gsmarena.com/samsung_galaxy_a13-11402.php)).

**De Android-versie is geen goede maat.** De A13 draait Android 14 en is toch traag; een OnePlus 6 of
Galaxy Note 9 blijft op Android 10 of 11 hangen en is snel genoeg. Ter indicatie de verdeling wereldwijd
(oktober 2026, Google Play via Android Studio, volgens
[Android Authority](https://androidauthority.com/android-distribution-numbers-october-2026-3729798)): Android 16
25,4%, 14 15,3%, 15 14,7%, 13 11,8%, 11 10,5%, 12 9,6%, 17 1%; de rest (10 en ouder) is dan ongeveer 12%.
De app ondersteunt vanaf Android 9 (`minSdk = 28`); dat kan zo blijven.

## Besluiten (Gerd-Jan, 29 december 2026)

- **De klacht**: testers melden dat Coach op Android traag reageert op een tik. Ze zijn nog aan het tikken
  terwijl de volgende rally al loopt en houden het niet bij. Het gaat om oudere, kleinere toestellen; types
  en Android-versies zijn niet bekend. Gerd-Jan krijgt het op zijn eigen, vrij nieuwe Android-toestel
  niet nagebootst; op de iPhone speelt het niet.
- **Minimaal**: alleen Eenvoudig, met de melding dat Uitgebreid op dit type toestel niet beschikbaar is.
- **Werkgeheugen**: de grens ligt voorlopig alleen bij 3 GB en minder. 4 GB krijgt geen melding.
- **Alleen Android**, niet op de iPhone SE.

## Voorstel: drie niveaus

Bepaald bij het openen van Coach, op Android. Het zwaarste niveau waar een regel voor geldt telt.

| Niveau | Wanneer | Wat de gebruiker merkt |
| --- | --- | --- |
| **Volledig** | Hoogte 705 dp of meer **en** meer dan 3 GB werkgeheugen | Niets verandert |
| **Beperkt** | Hoogte 600 tot 705 dp | Eenvoudig is de standaard en staat als *Aanbevolen op dit toestel* in de keuze; Uitgebreid kan nog, met één regel uitleg |
| **Minimaal** | Hoogte onder 600 dp, **of** 3 GB werkgeheugen of minder, **of** Android meldt een toestel met weinig geheugen | Alleen Eenvoudig; Uitgebreid is niet beschikbaar op dit type toestel |

Toelichting bij de grenzen:

- **705 dp** is de bestaande grens van de compacte opzet; die is op 7 november 2026 gemeten. Geen nieuwe
  grens erbij, dan blijft het één verhaal.
- **600 dp** is geschat uit de code: boven en onder de baan staat ongeveer 220 tot 260 dp aan vaste
  onderdelen (kop, scorebalk, instructieregel, knoppen), de baan met *Annuleren* vraagt minstens 350 dp.
  Daaronder moet je scrollen om de baan te raken, in beide invoerstanden. Een oud 16:9-toestel van
  360 x 640 dp houdt ongeveer 568 dp over en valt hieronder; het profiel *Klein* (360 x 740, 668 dp
  beschikbaar) valt in Beperkt. **Na te meten** met een extra profiel 360 x 640 in
  `scripts/android_devices.py`.
- **Breedte telt niet mee.** Een OnePlus Nord 3 op grote weergave is 354 dp breed maar snel en hoog genoeg;
  daar valt alleen de titel weg. Een waarschuwing op breedte zou dat toestel onterecht raken.
- **Werkgeheugen** als maat voor snelheid: in het budgetsegment gaan weinig geheugen en een trage processor
  samen (A12, A13, A14). Android geeft het via `ActivityManager.MemoryInfo.totalMem` en
  `ActivityManager.isLowRamDevice`. Een toestel van "3 GB" meldt iets minder en een van "4 GB" ook; reken
  daarom met onder 3,5 GB (Minimaal). Dit is een benadering, geen meting van snelheid.
- **Android-versie** staat er bewust niet in (zie boven). Wil je toch een versiegrens: Android 11 en lager
  als Beperkt. Dat raakt wereldwijd ruim een vijfde van de toestellen, waarvan een deel snel genoeg is.
- **Media Performance Class** (Android 12+, `Build.VERSION.MEDIA_PERFORMANCE_CLASS`,
  [uitleg van Google](https://developer.android.com/topic/performance/performance-class)) is niet bruikbaar
  als grens: veel toestellen melden 0 (niet opgegeven), ook snelle.

Waar bekende toestellen dan landen (afgeleid, niet gemeten): Galaxy A13 met 3 GB in Minimaal, met 4 GB in
Volledig (dat toestel is wel traag: de grens bij 3 GB vangt het niet); Galaxy A57 met schermzoom in Beperkt
(701 dp); OnePlus Nord 3 en Pixel in Volledig.

## Waarom waarschuwen en niet overal blokkeren

- De herkenning is een benadering. Wie op een toestel van 4 GB wel tevreden is met Uitgebreid, moet dat
  kunnen blijven doen.
- Alleen waar het scherm echt tekortschiet of het toestel erg licht is (Minimaal) is één manier van
  coachen eerlijker dan een keuze die tegenvalt.
- **Aanname die eerst bevestigd moet worden:** Eenvoudig is op een traag toestel merkbaar soepeler. Het
  slaat twee van de vier schermwissels per punt over (de lijst met punttypes en de slagkeuze), maar de baan
  wordt in beide standen getekend. Is het verschil op de A13 klein, dan lost dit voorstel het
  snelheidsprobleem niet op en moet het coachscherm zelf lichter.

## Teksten (voorstel, Nederlands; Engels volgt bij de bouw)

- In *Hoe wil je coachen?* bij Eenvoudig: **Aanbevolen op dit toestel**.
- Beperkt, onder de keuze: *Op dit scherm werkt Eenvoudig het prettigst. Uitgebreid kan, maar past krap.*
  (Beperkt hangt sinds het besluit over het werkgeheugen alleen nog van de schermhoogte af, dus de tekst
  gaat over ruimte en niet over snelheid.)
- Minimaal, in plaats van de keuze: *Uitgebreid coachen is niet beschikbaar op dit type toestel. Eenvoudig
  werkt wel: wie scoort en waar.*
- Bij beide één keer: *Scheidsrechter, Live delen en de teamwedstrijd werken op dit toestel volledig.*
- Engels staat in `Localizable.xcstrings` (Detailed, Simple, Referee, Live sharing).

Scheidsrechter, delen, Competitie en de teamwedstrijd krijgen geen melding en geen beperking.

## Wat er op de branch staat (29 december 2026, ongetest)

- **Core** `DeviceProfile.swift`: `CoachSupportLevel` (`full`, `limited`, `minimal`), `DeviceProfile.shared`
  (werkgeheugen in MB, weinig-geheugenvlag, `levelsOn`, `forcedLevel`, laatst gemeten hoogte),
  `level(availableHeight:)` met de grenzen 705, 600 en 3584 MB, en `entryMode(stored:level:keepsDetailed:)`.
  Tests: `DeviceProfileTests` (grenzen en de toestellen uit de tabel).
- **Android** `MainActivity.fillDeviceProfile()`: werkgeheugen (`advertisedMem` vanaf Android 14, anders
  `totalMem`) en `isLowRamDevice`, één keer bij het starten. **Het geheugen van een emulator telt niet mee**
  (een AVD heeft vaak 2 GB en zou anders altijd Minimaal zijn, ook in de tests en de toestellentest); de
  hoogte telt daar wel. Een debug-build neemt een niveau aan met
  `./gradlew assembleDebug -PsquashCoachLevel=minimal` (of `limited`, `full`); een release-build negeert dat.
- **Coachopzet** (`CoachSessionView`): de hoogte wordt één keer gemeten achter de wedstrijdopzet.
  *Hoe wil je coachen?* toont op Beperkt *Aanbevolen op dit toestel* bij Eenvoudig en de twee regels uitleg,
  op Minimaal alleen Eenvoudig. Wie al eerder koos, krijgt per niveau één keer *Coachen op dit toestel*
  (`CoachDeviceNotice`, sleutel `coachDeviceNoticeLevel`).
- **Coachscherm** (`CoachScoringView`): op Minimaal wordt elk punt Eenvoudig ingevoerd, wat er ook is
  ingesteld, en staat op de plek van de schakelaar *Invoer* de melding. De instelling zelf blijft bewaard.
  Een wedstrijd die al in Uitgebreid liep, houdt de schakelaar en gaat verder zoals hij was. Op Beperkt
  staat onder de schakelaar de regel uitleg zolang Uitgebreid gekozen is.
- **Instellingen → Coachen** (`CoachInputModePicker`, ook op iOS gebruikt, daar altijd Volledig): op Minimaal
  alleen Eenvoudig met de melding, op Beperkt de regel uitleg erbij.

Afwijkingen van het plan hieronder en bekende gaten:

- "De standaard is Eenvoudig zolang er nog niet gekozen is" is niet apart gebouwd: wie nog niet koos, krijgt
  eerst *Hoe wil je coachen?* en kiest daar zelf, met Eenvoudig als aanbevolen.
- Instellingen kent de hoogte pas nadat een coachscherm hem gemeten heeft (per start van de app). Daarvoor
  telt in Instellingen alleen het werkgeheugen; het coachscherm zelf dwingt Minimaal altijd af.
- Het niveau wordt per scherm één keer bepaald; schermzoom wijzigen terwijl Coach open staat verandert het
  niveau pas bij de volgende keer openen.
- De toestellentest heeft nog geen profiel 360 x 640 en geen stap voor de niveaus; Nieuw in en de
  handleiding zijn niet bijgewerkt.
- De iOS-app gebruikt hetzelfde scherm; `levelsOn` staat daar uit, dus er hoort niets te veranderen. Niet
  gecontroleerd.

Controleren op de Mac (zie ook de testtabel in `docs/opleveren-en-hosting.md`):

```bash
git fetch origin && git worktree add ../squash-coachen-per-toestel origin/claude/coachen-per-toestel
cd ../squash-coachen-per-toestel
scripts/lint.sh
(cd Packages/SquashAnalyzerCore && swift test)
skip test --project Packages/SquashAnalyzerCore
xcodebuild test -project SquashAnalyzer.xcodeproj -scheme SquashAnalyzer -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -only-testing:SquashAnalyzerTests
cd Android && export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home" ANDROID_HOME=$HOME/Library/Android/sdk
./gradlew testDebugUnitTest assembleDebug
./gradlew assembleDebug -PsquashCoachLevel=limited   # daarna ook minimal, op de emulator bekijken
```

## Bouw (het oorspronkelijke plan)

1. **Core** (`SquashAnalyzerCore`): `DeviceProfile` (beschikbare hoogte, werkgeheugen, weinig-geheugenvlag)
   en een functie die het niveau geeft; tests op de grenzen en op de toestellen uit de tabel. Zonder
   gegevens (iOS, tests) is het niveau Volledig.
2. **Android** (`MainActivity`): werkgeheugen en de vlag één keer bij het starten invullen. Een
   Gradle-eigenschap of debugschakelaar om een niveau af te dwingen, zodat de emulator alle drie kan tonen.
3. **Gedeelde schermen**: `CoachInputModePrompt` (aanbevolen, uitleg), de standaard van
   `CoachInputMode.storageKey` zolang er nog niet gekozen is, de schakelaar *Invoer* op het coachscherm en
   `CoachInputModePicker` in Instellingen (Minimaal: alleen Eenvoudig). De hoogte komt uit de
   `GeometryReader` die er al staat.
4. **Bestaande gebruikers**: wie al bewust Uitgebreid koos, houdt dat op Beperkt en krijgt één keer de
   regel uitleg. Op Minimaal wordt de volgende wedstrijd Eenvoudig; een lopende wedstrijd gaat verder zoals
   hij was (`Match.lastInputMode`).
5. **Toestellentest**: profiel 360 x 640 erbij en de drie niveaus in de route; `docs/wijzigingen-builds.md`,
   Nieuw in en de handleiding bijwerken.

iOS: de regel op hoogte zou via de gedeelde code ook een iPhone SE raken. De niveaus gaan alleen op Android
aan (besluit: op de SE werkt het goed genoeg).

## Ook de snelheid zelf aanpakken

De klacht is traag reageren, dus minder tikken (Eenvoudig) vermindert de last maar neemt de oorzaak niet
weg. Twee dingen om na te gaan, beide nog niet onderzocht op een toestel:

- **Baseline profile**: de release-build gebruikt R8 (`isMinifyEnabled`), maar in `Android/app/build.gradle.kts`
  staat geen baseline profile of `profileinstaller`. Zonder zo'n profiel draait een Compose-app de eerste
  tijd na installatie of update deels onvertaald, wat juist op trage toestellen merkbaar is. Of dat hier de
  oorzaak is, moet een meting uitwijzen.
- **Het coachscherm**: per tik wordt het hele scherm opnieuw opgebouwd (`GeometryReader`, `FitOrScroll`, de
  baan). Meten met `gfxinfo` (zie hieronder) laat zien welke stap het langst duurt.

Grootte: M (een dag), exclusief het meten hieronder.

## Eerst meten (op de Mac, met de A13)

1. `adb shell wm size` en `adb shell wm density` op de A13: de dichtheid in de toestellentest is nog geschat
   (450; het scherm is 1080 x 2408 op ongeveer 400 ppi volgens GSMArena).
2. `adb shell dumpsys meminfo | head` of Instellingen → Over de telefoon: heeft deze A13 3, 4 of 6 GB?
3. Tien punten coachen in Uitgebreid en tien in Eenvoudig, met ervoor `adb shell dumpsys gfxinfo
   com.squashanalyzer.android reset` en erna `adb shell dumpsys gfxinfo com.squashanalyzer.android`: het
   aandeel trage beelden (*Janky frames*) per stand naast elkaar.
4. Play Console → Android vitals → trage weergave per toestelmodel, en Statistieken → Android-versie en
   toestel: dat zijn de enige echte cijfers over de toestellen van gebruikers.

## Nog open

- Welke toestellen en Android-versies hebben de testers die dit melden? Met het type is te zien in welk
  niveau ze vallen en of de grens bij 3 GB hen wel raakt.

## Later, als de benadering te grof blijkt

De app kan zelf meten hoe lang een stap in Coach duurt en na een paar trage punten *Loopt het stroef?
Probeer Eenvoudig* tonen. Dat volgt het echte gedrag in plaats van de specificaties, maar is meer werk en
vraagt een meting op echte toestellen om de grens te kiezen.
