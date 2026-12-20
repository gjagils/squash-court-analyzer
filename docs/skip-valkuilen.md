# Skip-valkuilen (Swift → Kotlin) in een lijst

`Packages/SquashAnalyzerCore` en `Packages/SquashAnalyzerUI` worden met Skip naar
Kotlin/Compose getranspileerd. Dit is de korte lijst van wat er misgaat, met de
oplossing; het uitgebreide logboek met de achtergrond per geval staat in
`docs/android-port.md` (zoek op de trefwoorden). `scripts/lint.sh` bewaakt een
paar van deze regels. Bij een nieuwe valkuil: voeg hem hier toe.

## Taal en typen

- **Geen keypath-literals (`\.naam`) en geen `$0`/`$1` in geneste closures**:
  schrijf een closure met een naam (`{ point in point.scorer }`). Ook een gebonden
  method reference (`kinds.contains`) wordt `{ kind in kinds.contains(kind) }`.
  (lint-regel)
- **Gehele getallen in een `Double`-context krijgen een `.0`**: `?? 0.0`,
  `60.0 * 60.0`, en in een ternaire `Double`-waarde op beide takken
  (`flag ? 8.0 : 9.0`). Een `Double` wordt als `1.79E12` gecodeerd: gebruik
  `Int64` voor tijden in JSON (`TeamLiveHeader.date`).
- **Geen tuples in publieke API** en geen benoemde tuples in `ForEach`; maak een
  struct (`PlayerRun`, `ServiceState`).
- **Kotlin-sleutelwoorden als naam vermijden**: `out`, `in`, `is`, `object`, `fun`,
  `val`, `when` (geen enum-case `out`; lint-regel).
- **`open` als naam van een `CodingKey`** (dus ook als property van een `Codable`-struct)
  breekt de Kotlin-enum van de sleutels ("Expecting ';' after the last enum entry", 27
  oktober, `AppUsageReport`): noem de property anders en zet de JSON-naam in een eigen
  `CodingKeys` (`case opened = "open"`).
- **`entries` als `CodingKey`** (een property van een `Codable`-struct) botst met Kotlins
  `Enum.entries` ("Conflicting declarations: the enum entry 'entries'", 31 oktober,
  `AccountOutboxFile`): kies een andere naam.
- **`to` of `from` als property van een `Codable`-struct** wordt in Kotlin verborgen door de
  parameter van `encode(to:)` / `init(from:)` (ClassCastException `JSONEncoderImpl cannot be
  cast to Encodable`, 31 oktober, `AccountSubmission`): noem de property anders en zet de
  JSON-naam in `CodingKeys` (`case recipient = "to"`).
- **Een property en een methode `set<Naam>` botsen** op JVM-niveau
  (`startingServer` ↔ `setStartingServer`).
- **Een argumentlabel gelijk aan een property verbergt die property**
  (`func start(matchId id:)`): schrijf `self.` voor de property.
- **Twee gelijke argumentlabels in één functie** (`text(for tag:, in:, for player:)`) worden in Kotlin
  twee parameters `for_` ("Conflicting declarations", 4 november 2026, `FocusInsights`): Skip gebruikt het
  label als parameternaam. Geef één van beide een ander label of laat het weg (`line(_ tag:, in:, for:)`).
- **Statics worden van boven naar beneden geïnitialiseerd**: een
  `static let shared = X()` staat onder de statics die de init gebruikt.
- **`@Observable` vraagt `import Observation` in het bestand zelf.**
- **Geen `CharacterSet`-splitsen, geen `lastIndex(of:)`, geen range-subscripts op
  strings**: knip met een lus (`TeamInvite.parse`); `s += String(character)` in
  plaats van `s.append(character)`; `Character.isLetter` bestaat niet.
- **`optional.map { value in … value.rounded() }` wordt `optionalrounded`** in Kotlin
  (9 oktober, `SharedPlayerTrendView`): schrijf een `guard let` of `if let`.
- **`for x in stride(from: n, through: 0, by: -1)` met een gefilterde binnenlus** gaf in Kotlin
  een ander resultaat dan in Swift (coachkaart, 12 oktober). Schrijf een `while`-lus met een
  teller en een gewone `if … continue`.
- **Een `[String: String]` in een `Codable`-type kan Skip niet coderen** (`Tuple2 cannot be cast to
  Encodable`, 12 oktober, notities per game). Bewaar een lijst van structs (`[GameNote]`).
- **Lege literals zonder type** (`[]`, `[:]`) laten het type soms niet afleiden:
  geef het type mee.
- **`Date.FormatStyle` bestaat niet**: gebruik `DateFormatter` met een vast patroon
  en locale.
- **Bytes in Core**: geen `Data([0xFF…])`, `data[0]` of `Data(repeating:)`; werk via
  base64. `Data.write(to:options:)` vraagt het volle type: `Data.WritingOptions.atomic`.
- **Een functie met alleen een optionele aanroep** (`func f() { hook?(x) }`) wordt in Kotlin
  een expressie-body die `Unit?` teruggeeft en compileert niet ("expected 'Unit', actual
  'Unit?'", 15 oktober, `LiveShareSync.endLocal`). Schrijf `guard let hook else { return }`
  en dan `hook(x)`.
- **Async-code in tests**: wacht op het eindresultaat, niet op een tussenstap
  (poll met een korte slaap en een limiet).

## Tests (SkipUnit)

- **Geen `XCTAssertThrowsError`**: `do { try …; XCTFail("…") } catch { }`.
- **Geen `String(decoding:as:)`**: `String(data:encoding: String.Encoding.utf8)`.
- Een testbestand dat `UUID`, `Date` of `TimeInterval` noemt, importeert `Foundation`.
- Een test die op de MainActor draait, krijgt `@MainActor` (let op bij het invoegen van
  een test vlak onder een bestaand attribuut: dat attribuut hoort dan bij de nieuwe test).
- Timing-tests met vaste slaaptijden zijn flaky: poll tot de toestand er is.

## UI

- **Geen `Image(systemName:)` in de gedeelde UI**: gebruik `AppSymbol` (alleen symbolen
  met een Android-mapping in `AppSymbol.swift`; lint-regel). Moet een icoon op beide
  platforms exact gelijk zijn, teken het dan als `Path` met `.stroke()` zoals
  `OutlineIcons.swift` (fluit, klembord, spelers, beker, delen, medaille): `move`, `addLine`,
  `addQuadCurve`, `addCurve`, `addArc`, `addEllipse` en `addRoundedRect` werken op Android,
  en `addArc(clockwise: false)` draait op het scherm met de klok mee, net als in SwiftUI.
- **Kleuren uit `SharedColors`**, geen `Color(red:…)` (lint-regel). Liever
  `.background(kleur)` + `.clipShape` dan `RoundedRectangle().fill`.
  Op Android gaf `.background(RoundedRectangle().fill(kleur))` in licht een lavendelzweem
  (#FAF8FE in plaats van warm wit, UI-check 12 oktober); alles is omgezet.
- **`ForEach(lijst.indices, id: \.self)` transpileert niet** ("Argument type mismatch: actual type is
  'Sequence<Int>'", 31 oktober, Mijn account): maak het element `Identifiable` en schrijf
  `ForEach(lijst) { item in … }`.
- **Een `Button` nooit conditioneel tussen twee takken splitsen**: één vaste knop met een
  optioneel aangeroepen closure.
- **Een `.alert` met alleen een `.cancel`-knop krijgt op Android twee knoppen**: geef de
  enige knop geen rol.
- **`.frame(maxWidth: 520)` als bovengrens werkt in Compose niet zo**: de inhoud werd breder
  dan het scherm en viel links weg (rondleiding, 11 oktober). Laat de grens weg op telefoonschermen.
- **`PresentationRoot(defaultColorScheme:)` in `MainActivity`** bepaalt de bovenbalk en Material-
  vlakken; het moet de keuze in de app volgen (`AppTheme`), niet alleen het systeem.
- **`.accessibilityElement(children:)` bestaat niet in SkipUI** (de macOS-voorbouw faalt al, 20 december 2026,
  scorebord): gebruik `.readAsOne(label)` uit `MatchResultOverlay.swift`.
- **Titels naast knoppen**: `.lineLimit(1)` + `.minimumScaleFactor(…)`.
- **iOS-only code**: `#if os(iOS) && !SKIP` (de Android-build draait eerst `swift build`
  voor macOS). `.keyboardType` bestaat in SkipUI: `#if os(iOS) || SKIP`.
- **`fullScreenCover` bestaat niet in de macOS-voorbouw**: gebruik `trackedCover`.
- **Een `Binding` die bij `false` gegevens wist als alert-patroon** werkt niet betrouwbaar op
  Android: sla de gegevens apart op.
- **Compose-hulpfuncties in `#if SKIP` (zoals `remember`) kunnen de hele build laten falen**
  met een fout in een ander bestand (`Cannot access … Tuple2.element`): bouw na zo'n
  wijziging meteen `assembleDebug`. Probeerde op 6 oktober `remember(photo)` in
  `PlayerPhotoView`; teruggedraaid.

## Build

- **"Enum types cannot be instantiated" of "Cannot access 'constructor(rawValue…)'"** bij een
  aanroep als `ServerSide(rawValue = …)` in gegenereerde Kotlin, terwijl de Swift niet
  veranderd is: de Skip-uitvoer van het UI-pakket is half bijgewerkt (7 oktober, na alleen
  commentaarwijzigingen). `gradlew clean` helpt niet. Wel:
  `rm -rf Packages/SquashAnalyzerUI/.build/plugins/outputs/squashanalyzerui Packages/SquashAnalyzerUI/.build/gradle-skip-stamp`
  en opnieuw bouwen.

- **Gradle in een worktree** vraagt `JAVA_HOME` (JBR van Android Studio) en
  `ANDROID_HOME`; `skip test --project Packages/SquashAnalyzerCore` (niet `--package-path`).
- **AGP 9 + KSP**: `android.builtInKotlin=false` en `android.newDsl=false` in
  `Android/gradle.properties`.
- **Room**: bij een nieuwe databaseversie de gegenereerde `schemas/<versie>.json`
  committen; de CI faalt als `git diff Android/app/schemas` niet leeg is.
- **R8 (release-build) en Skip**: Skip reflecteert op zijn eigen klassen en zoekt
  resources op via het pakketpad (`_ModuleBundleAccessor_`). Houd de keep-regels uit
  Skips projectsjabloon (`-keeppackagenames **`, `skip.**`, …) en de getranspileerde
  pakketten `squash.analyzer.**` in `Android/app/proguard-rules.pro`; test elke
  wijziging daaraan met de release-APK op de emulator (16 oktober).
- **Een `TimeInterval` met een geheel product (`2 * 60 * 60`) wordt in Kotlin een `Int`** en de
  Kotlin-build faalt met "expected 'Double', actual 'Int'" (iOS merkt niets). Schrijf
  `2.0 * 60.0 * 60.0` (`TeamMatch.liveIdleInterval`, 1 november 2026).
- **Autofill (Google Wachtwoordmanager) op Android** (14 november 2026, SkipUI 1.60, Compose UI 1.11.2): Compose meldt
  **elk** tekstveld bij Android-autofill, met of zonder `textContentType`, en de Compose-view zegt zelf altijd
  "belangrijk voor autofill" (`AndroidComposeView.getImportantForAutofill`). Een wachtwoordmanager gokt dan en biedt
  het accountwachtwoord aan op een naamveld. Alleen een ouder met `IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS`
  houdt een veld erbuiten, en een `.sheet` is een eigen venster. `AutofillGate.kt` zet dat daarom op de wortel van elk
  venster van de app (`WindowInspector`, Android 10+; op Android 9 alleen het hoofdvenster) en zet het uit zolang het
  inlogformulier van Mijn account zichtbaar is (`LoginAutofill.onLoginVisible`). `.textContentType(...)` gaat wel door
  naar Compose; `SecureField` zet zelf geen type, dus het wachtwoordveld krijgt expliciet `.password` of
  `.newPassword`. Het e-mailadresveld heeft `.username`, maar Android krijgt de hint `emailAddress` te zien (gemeten).
  **Gemeten op de emulator (Android 16) met de debug-service `AutofillProbeService`:** zonder de poort ziet autofill
  beide naamvelden van de wedstrijdopzet en komt het voorstel; met de poort nul velden in de wedstrijdopzet
  (hoofdvenster) en in Speler toevoegen (blad), en bij het inlogformulier precies e-mailadres en wachtwoord, ook na
  eerst een naamveld. **Niet gecontroleerd:** de echte Google Wachtwoordmanager met een bewaard wachtwoord (aanbieden
  bij inloggen, bewaren bij Account maken), en Android 9.
  Zelf meten: `adb shell settings put secure autofill_service <pakket>/com.squashanalyzer.android.AutofillProbeService`,
  een veld aantikken, `adb logcat -s AutofillProbe`; daarna de instelling terugzetten
  (`com.google.android.gms/.autofill.service.AutofillService`).
