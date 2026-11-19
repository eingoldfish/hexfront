# ADR 0021 – Entwicklungsbaum

- **Status:** Angenommen
- **Datum:** 2026-11-18
- **Entschieden von:** Philipp

## Kontext

ADR 0011 hat festgelegt: ein Baum innerhalb des einen Zeitalters, rund 20 Technologien in drei
Zweigen (Militär, Wirtschaft, Infrastruktur und Seefahrt), eine Partie auf der mittleren Karte
dauert 60 bis 90 Minuten bei etwa 50 bis 60 Runden. Dampfschiffe setzen Segelschiffe voraus.
Offen ist, wie man forscht und was im Baum steht.

Fragen, die du schon beantwortet hast, stehen trotzdem hier, mit dem Vermerk **(schon entschieden, bitte bestätigen)**. Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Umfang und Zweige (schon entschieden, bitte bestätigen)

1. **Rund 20 Technologien in drei Zweigen:** Militär, Wirtschaft, Infrastruktur und Seefahrt.
2. **Kleiner:** rund 12 Technologien.
3. **Größer:** 30 und mehr.

**Empfehlung: Option 1.**


### B. Womit forscht man?

1. **Mit Gold.** Kein fünfter Rohstoff, wie bei Polytopia mit den Sternen.
2. **Mit eigenen Forschungspunkten,** die Städte jede Runde liefern. Das wäre faktisch ein fünfter Rohstoff.
3. **Nur mit Zeit:** Jede Technologie dauert eine feste Zahl Runden.

**Empfehlung: Option 1.** Sie hält die Zahl der Rohstoffe bei vier und stellt jede Runde die Frage „Truppen oder Forschung“.

### C. Wie läuft eine Forschung ab?

1. **Sofort beim Bezahlen.**
2. **Eine Technologie zur Zeit, bezahlt beim Beginn, fertig nach einigen Runden** (2 bis 5 je nach Stufe).
3. **Mehrere gleichzeitig.**

**Empfehlung: Option 2.** Das passt zu den Ausbildungszeiten und macht Planung wichtig.

### D. Werden Technologien mit mehr Städten teurer?

1. **Nein.** Feste Preise.
2. **Ja,** wie bei Polytopia. Bremst große Reiche.

**Empfehlung: Option 1.** Einfacher zu verstehen; ob große Reiche zu schnell davonziehen, ist eine Balance-Frage für später.

### E. Wie viel vom Baum kommt in Phase 3?

1. **Der ganze Baum.**
2. **Etwa die Hälfte:** alles, was mit den Mechaniken von Phase 3 schon wirkt. Der Rest folgt mit Seefahrt und Eisenbahn in Phase 5 und mit der Diplomatie.
3. **Nur vier oder fünf Technologien** als Beweis, dass es funktioniert.

**Empfehlung: Option 2.**


### F. Was steht im Baum?

1. **Der Vorschlag unten.**
2. **Du gibst eine eigene Liste vor.**

**Empfehlung: Option 1 als Ausgangspunkt.** Änderungen an der Liste sind Daten und brauchen kein neues ADR.

### Vorschlag für den Baum

In Phase 3 (wirkt mit den Mechaniken dieser Phase):

| Zweig | Technologie | Wirkung | Setzt voraus |
| --- | --- | --- | --- |
| Militär | Reiterei | Kavallerie ausbilden | – |
| Militär | Geschützguss | Artillerie ausbilden | Bergbau |
| Militär | Gebirgsjäger | Gebirgsinfanterie ausbilden | – |
| Militär | Stabswesen | Armeen mit 6 Truppen | Reiterei |
| Militär | Generalstab | Armeen mit 8 Truppen | Stabswesen |
| Wirtschaft | Forstwirtschaft | mehr Holz aus Wald | – |
| Wirtschaft | Bergbau | mehr Eisen aus Hügeln und Gebirge | – |
| Wirtschaft | Fruchtwechsel | mehr Nahrung aus Grasland und Ebene | – |
| Wirtschaft | Stadtrecht | Städte auf Stufe 2 ausbauen | – |
| Wirtschaft | Manufakturen | Städte auf Stufe 3 ausbauen | Stadtrecht |
| Infrastruktur | Brückenbau | Wege über Flüsse | – |
| Seefahrt | Segelschiffe | Armeen fahren über flaches Wasser | – |
| Seefahrt | Hochseefahrt | Armeen fahren über tiefes Wasser | Segelschiffe |

Später (Phase 4 und 5): Dampfschiff (setzt Hochseefahrt voraus), Eisenbahn, Kriegsschiffe,
Küstenbeschuss, Haubitze (Bogenschuss), Handelsrecht, Befestigungen.

## Entscheidung

Philipp hat am 2026-11-18 entschieden. Wo er von der Empfehlung abweicht, steht es dabei. Die Fragen oben zeigen den Stand des Vorschlags, es gilt diese Tabelle.

| Frage | Entscheidung |
| --- | --- |
| A. Umfang und Zweige | **Abweichend von der Empfehlung und von ADR 0011:** sechs Zweige, die sich mehrfach teilen: Infanterie, Kavallerie, Artillerie, Seefahrt, Anbau und Städte, Bergbau und Schmiede. Deutlich mehr als 20 Technologien, weil auch Spezialtruppen dazukommen. |
| B. Womit | Option 1: mit Gold. |
| C. Ablauf | Option 2, **geändert:** eine Technologie zur Zeit, bezahlt beim Beginn. Am Anfang dauert eine Technologie eine Runde, später etwa drei. |
| D. Preis nach Städten | **Abweichend von der Empfehlung:** Option 2. Technologien werden mit mehr Städten teurer, aber nicht im Verhältnis 1 zu 1. Ein größeres Reich forscht insgesamt mehr. |
| E. Umfang in Phase 3 | Option 2: erste Vorschläge, die mit den Mechaniken von Phase 3 wirken. Der Baum wächst mit neuen Funktionen. |
| F. Inhalt | Option 1 als Ausgangspunkt, auf die sechs Zweige verteilt (unten). |
| Spezialisierung | **Zusatz:** Die Grundlagen kann jeder erforschen. Am Anfang und in der Mitte der Partie muss man sich spezialisieren. Im Endspiel kann ein großes Reich vielleicht alles erreichen. |

Der Vorschlag von oben, auf die sechs Zweige verteilt. Das ist ein Ausgangspunkt in den Daten:

| Zweig | Technologien für Phase 3 | Später |
| --- | --- | --- |
| Infanterie | Gebirgsjäger, Stabswesen (6 Truppen), Generalstab (8 Truppen) | Spezialtruppen |
| Kavallerie | Reiterei | Spezialtruppen |
| Artillerie | Geschützguss (setzt die Schmiede voraus) | Haubitze |
| Seefahrt | Hafen und Segelschiffe, Hochseefahrt | große Schiffe, Dampfschiff |
| Anbau und Städte | Fruchtwechsel, Forstwirtschaft, Stadtrecht, Manufakturen | Befestigungen |
| Bergbau und Schmiede | Bergbau, Schmiede, Brückenbau | Eisenbahn |

Der Küstenbeschuss aus der Liste „Später“ entfällt vorerst (ADR 0022).

## Folgen

- Technologien sind Ressourcen in `data/techs/` mit Preis, Dauer, Voraussetzungen und Wirkungen. Wirkungen sind Bausteine (Truppenart freischalten, Ertrag erhöhen, Armeegröße erhöhen, Wasser befahrbar machen).
- Jeder Spieler hat im `GameState` seine erforschten Technologien und die laufende Forschung.
- Neuer Command: Forschung beginnen. Bots forschen mit demselben Command.
- Auf der Weltkarte: ein Bildschirm für den Baum.

Durch die Entscheidung kommt dazu:

- Der Preis einer Technologie hängt von der Zahl der Städte ab. Die Formel und ihre Werte stehen in `data/rules/`.
- Der Baum ist ein Graph mit Voraussetzungen, kein fester Satz von drei Zweigen. Der Bildschirm muss mit einem wachsenden Baum zurechtkommen.

## Nachtrag 2026-11-19: Der Baum, wie er mit Schritt 6 ins Spiel kommt

Umgesetzt sind neun Technologien in fünf der sechs Zweige. Alle Werte sind Startwerte in `data/techs/`.

| Zweig | Technologie | Kostet | Dauer | Wirkung | Setzt voraus |
| --- | --- | --- | --- | --- | --- |
| Infanterie | Gebirgsjäger | 8 Gold | 1 Runde | Gebirgsinfanterie ausbilden | – |
| Infanterie | Stabswesen | 20 Gold | 2 Runden | Armeen mit 6 Truppen | – |
| Infanterie | Generalstab | 40 Gold | 3 Runden | Armeen mit 8 Truppen | Stabswesen |
| Kavallerie | Reiterei | 10 Gold | 1 Runde | Kavallerie ausbilden | – |
| Artillerie | Geschützguss | 25 Gold | 3 Runden | Artillerie ausbilden | Bergbau |
| Anbau und Städte | Fruchtwechsel | 10 Gold | 1 Runde | jedes Feld +1 Nahrung | – |
| Anbau und Städte | Forstwirtschaft | 10 Gold | 1 Runde | jedes Sägewerk +1 Holz | – |
| Bergbau und Schmiede | Bergbau | 12 Gold | 2 Runden | jede Mine +1 Eisen | – |
| Bergbau und Schmiede | Brückenbau | 15 Gold | 2 Runden | Wege am Fluss ohne Aufpreis | Bergbau |

Jede weitere eigene Stadt macht Forschung 25 % teurer.

Abweichungen von der Tabelle in der Entscheidung oben, mit Grund:

- **Stadtrecht und Manufakturen entfallen.** Sie sollten den Ausbau der Städte auf Stufe 2 und 3 freischalten. Seit dem Nachtrag zu ADR 0018 wachsen Städte über ihre Bevölkerung und ohne Obergrenze; eine Sperre über den Baum würde dem widersprechen.
- **Die Schmiede entfällt vorerst.** Sie hätte keine eigene Wirkung gehabt. Der Geschützguss setzt direkt den Bergbau voraus.
- **Seefahrt** kommt mit dem Hafen und dem kleinen Schiff (ADR 0022). Der Zweig ist im Baum angelegt und noch leer.
- **Brückenbau** nimmt den Aufpreis für Wege an Flüssen weg. „Wege über Flüsse“ wie in der Tabelle gibt es als eigene Regel nicht: Wege liegen auf Feldern, nicht auf Kanten.

Offen und für später festgehalten: Bauten wie Sägewerk und Feld bekommen über den Baum mehrere Stufen, die man einzeln ausbaut (Philipps Idee vom 19.11.2026). Fruchtwechsel und Forstwirtschaft erhöhen vorerst den Ertrag aller Bauten einer Art auf einmal.

## Nachtrag 2026-11-19: Bauten werden einzeln ausgebaut

Entscheidung von Philipp: Eine Technologie für Minen, Sägewerke oder Felder wirkt nicht von selbst. Sie erlaubt eine weitere Stufe, und jeder Bau wird danach einzeln ausgebaut.

| Thema | Regel |
| --- | --- |
| Stufen | Jeder Bau beginnt auf Stufe 1. Jede erforschte Technologie für seine Art erlaubt eine Stufe mehr. Heute gibt es je Art eine, also höchstens Stufe 2. |
| Ausbau | Das Feld im eigenen Gebiet antippen, „… ausbauen“. Der Ausbau wird aus dem Vorrat bezahlt. |
| Kosten (Startwerte) | Feld 3 Holz, Sägewerk 3 Gold, Mine 3 Holz. |
| Ertrag | Ein Bau auf Stufe 2 bringt den Bonus der Technologie: Feld +1 Nahrung, Sägewerk +1 Holz, Mine +1 Eisen. |
| Je Feld und Zug | Der Ausbau zählt als die eine Sache, die auf einem Feld je Zug geht. |
| Eroberung | Die Stufe gehört zum Bau. Wird die Stadt eingenommen, behält er Stufe und Ertrag. Weiter ausbauen kann der neue Besitzer nur mit eigener Forschung. |

Damit ist der offene Punkt aus dem vorigen Nachtrag erledigt. Weitere Stufen entstehen ohne Code, indem der Baum eine weitere Technologie für dieselbe Art von Bau bekommt.
