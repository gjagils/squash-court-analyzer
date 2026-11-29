# Beveiligingscontrole (14 punten)

Draai deze controle vóór elke nieuwe versie. Zeg tegen de agent: **"Voer
docs/beveiligingscontrole.md uit."**

## Opdracht

Controleer deze app op de 14 punten hieronder. Lees de code, de routes, de
database-regels en de instellingen; voer geen aanvallen uit en verander niets.
Geef per punt: veilig, risico, onbekend of niet van toepassing, waar in de code,
en de kleinste fix. Begin met de punten met het meeste risico. Zet het verslag
als tabel (punt, oordeel, waar, kleinste fix) in je laatste bericht, in het
Nederlands. Lees `docs/beveiligingscontrole-open.md` pas nadat je verslag af is,
en zeg dan welke open punten nog open staan en wat er nieuw is.

1. Pagina's als /admin zonder controle op inloggen en rol, op de server.
2. Gegevens van een ander opvragen door een ID in de URL of het verzoek te veranderen.
3. Geheime sleutels in de code die naar de browser gaat.
4. Prijzen of totalen die uit de browser komen in plaats van de server.
5. Negatieve of absurde aantallen in de winkelmand.
6. Een bestelling als betaald markeren zonder bevestiging van de betaalprovider (webhook met handtekening).
7. Kortingscodes die vaker of gestapeld gebruikt kunnen worden.
8. Velden als rol of admin die je bij het aanmelden zelf kunt meesturen.
9. Inlogcodes en wachtwoorden zonder limiet op het aantal pogingen.
10. Een AI-chatbot die met een bericht zijn instructies kan laten vallen of acties kan doen die hij niet mag.
11. Invoer zoals een naam die als HTML of script in de pagina komt.
12. Uploads die niet controleren of het echt een afbeelding is.
13. Een .env of andere geheimen in Git of in de geschiedenis van de repo.
14. Databasevragen die invoer van de gebruiker rechtstreeks in de query plakken.

## Waar je kijkt

- `server/account-worker` (spelersaccount, D1, migraties, mail), `server/live-worker`
  (live meekijken, teamwedstrijd, clubscherm, statistieken), `server/website-worker`
  ("Stel een vraag" met Workers AI), `server/live` (Node-reserve).
- `website/` (onder meer `account/index.html` en `vraag.js`) en `server/live-worker/public/`.
- De wrangler-configs, `.gitignore` en de hele git-geschiedenis (`git log --all -p`).
- In de apps: sleutelopslag (`APIKeyManager.swift`, `KeystoreAPIKeyStore.kt`) en `AICoach.swift`.
- Lees vooraf `docs/bewuste-keuzes.md` en de paragraaf "Wat de server niet afdwingt"
  in `docs/voorstel-teamwedstrijd-vinden-4.0.md`: een bewuste afweging blijft een
  risico in de tabel, maar zeg erbij dat ze bekend is.

## Regels

Alleen lezen: geen bestanden wijzigen, niets committen, geen branch wisselen, geen
verzoeken naar de live servers. De testsuites draaien mag
(`npx vitest run` in account-worker en live-worker, `node --test test/` in website-worker).
