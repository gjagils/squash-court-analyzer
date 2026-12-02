# Versies en builds

Besluit Gerd-Jan, 2 december 2026. Geldt voor al zijn apps (Hoeveelishet, Pibbles,
SquashAnalyzer en wat daarna komt); `scripts/version.py` en `scripts/test_version.py`
zijn in elke app hetzelfde bestand, alleen `scripts/version.json` verschilt.

## Drie lagen, drie termen

| Term | Waar | Wie ziet het | Nummer |
| --- | --- | --- | --- |
| **Productie** | App Store en Google Play | iedereen | `2.1 (3)`; de store toont `2.1` |
| **Test** | TestFlight en de testtracks van Google Play | testers | `2.2 (2)` |
| **Lokaal** | vanaf de Mac op je eigen iPhone of Android-telefoon | alleen jij | `2.2 (2.1)` |

Gebruik alleen deze drie woorden, in gesprekken, commits, release-notes en documentatie.

## Regels

- **Versie** is `X.Y` en op iOS en Android gelijk. Een nieuwe testronde is een nieuwe
  versie. Een derde getal (2.1.1) komt niet meer voor: een reparatie op wat live staat
  is gewoon de volgende versie.
- **Wat op Test staat, is wat Productie krijgt.** Is Test 2.2 (2) akkoord, dan gaat
  precies die build naar Productie en staat daar 2.2. Er wordt niet opnieuw gebouwd of
  genummerd. De volgende testronde is 2.3.
- **Build** begint bij elke versie bij 1 en gaat alleen omhoog bij een upload naar Test.
- **Lokaal** is de teller achter de build: `2.2 (2.1)` is de eerste build op je eigen
  telefoon na Test-build 2. Die teller staat in `.internal-build`, komt niet in git en
  nooit in een store. Een punt in de build betekent dus altijd Lokaal.
- **In git staat de laatste upload naar Test** (`build 0` = van deze versie is nog niets
  geüpload). Ophogen gebeurt alleen op `main`, vlak voor de upload, met het script en
  nooit met de hand.
- **Een git-tag per laag**: `test/2.2-2` op de commit die naar Test ging,
  `productie/2.2-2` zodra die build live staat. Zo is achteraf te zien welke code waar
  draait.
- **Android**: `versionCode` moet altijd oplopen en kan niet opnieuw beginnen, dus
  `1.000.000 × eerste getal + 10.000 × tweede getal + 100 × build + lokale teller`
  (2.2 build 2 = 2020200, lokaal 2.2 (2.1) = 2020201).

## Voorbeeld

| Stap | Wat je doet | Productie | Test | Lokaal |
| --- | --- | --- | --- | --- |
| 1 | 2.1 (3) staat live | 2.1 (3) | 2.1 (3) | |
| 2 | Nieuwe ronde: `scripts/version.py set 2.2` | 2.1 (3) | 2.1 (3) | |
| 3 | Eerst zelf zien: `internal --new` en bouwen | 2.1 (3) | 2.1 (3) | 2.2 (0.1) |
| 4 | Naar testers: `upload`, committen, `tag`, uploaden | 2.1 (3) | 2.2 (1) | 2.2 (0.1) |
| 5 | Tweede upload | 2.1 (3) | 2.2 (2) | 2.2 (0.1) |
| 6 | Verder werken en op je telefoon zetten | 2.1 (3) | 2.2 (2) | 2.2 (2.1) |
| 7 | Test akkoord: 2.2 (2) indienen, `tag --productie` | 2.2 (2) | 2.2 (2) | 2.2 (2.1) |

## Commando's

| Commando | Doet |
| --- | --- |
| `scripts/version.py show` | Productie, Test en Lokaal op een rij |
| `scripts/version.py check` | iOS en Android gelijk (draait in `scripts/lint.sh`) |
| `scripts/version.py set 2.2` | nieuwe testronde: versie 2.2, build 0 |
| `scripts/version.py upload` | build + 1, vlak voor een upload naar Test; daarna committen |
| `scripts/version.py tag` | tag `test/2.2-2` op de geüploade commit |
| `scripts/version.py tag --productie` | tag `productie/2.2-2`: deze build staat live |
| `scripts/version.py tag --productie --version 2.1 --build 3` | hetzelfde voor een eerdere build; zonder tag `test/2.1-3` met `--ref <commit>` |
| `scripts/version.py internal --new` | telt een lokale build (2.1, 2.2, …); niets om te committen |

Een upload naar Test:

```bash
scripts/version.py upload            # bijvoorbeeld 2.2 (2)
git commit -am "Versie 2.2 (2): …"   # met release-notes
scripts/version.py tag               # test/2.2-2
git push && git push --tags
```

De volledige volgorde van een upload (release-notes, TestFlight, Google Play) staat in
[opleveren-en-hosting.md](opleveren-en-hosting.md), hoofdstuk 4.

Een lokale build op je eigen telefoon:

```bash
scripts/version.py internal --new
xcodebuild build -project SquashAnalyzer.xcodeproj -scheme SquashAnalyzer -configuration Debug \
  -destination 'id=<udid>' -allowProvisioningUpdates $(scripts/version.py internal --xcode)
(cd Android && ./gradlew assembleDebug $(../scripts/version.py internal --gradle))
```

De knop Run in Xcode en Android Studio geeft dat nummer niet mee: zo'n build toont het
nummer van Test. Wie het verschil wil zien, bouwt met de commando's hierboven.

## Waar de nummers staan

- iOS: `MARKETING_VERSION` en `CURRENT_PROJECT_VERSION` in
  `SquashAnalyzer.xcodeproj/project.pbxproj`.
- Android: `squashVersion`, `squashBuild` en `squashCode` bovenaan
  `Android/app/build.gradle.kts`; een lokale build krijgt `-PsquashInternal=N`. Anders
  dan in de andere apps is `versionName` hier `4.1 (4)`, met de build erbij:
  `play_upload.py` gebruikt die als releasenaam.
- De upload-scripts lezen de nummers uit het project: `testflight_distribute.py` weigert
  een build 0 of een lokale build.

## Stand bij invoering

SquashAnalyzer werkte al sinds 6 oktober 2026 met deze nummers; nieuw op 2 december zijn
de drie termen, de git-tags per laag en het gedeelde script. In Productie staat 4.1 (4).
