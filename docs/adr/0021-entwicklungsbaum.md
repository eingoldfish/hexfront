# ADR 0021 – Entwicklungsbaum

- **Status:** Vorgeschlagen
- **Datum:** 2026-11-17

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

## Folgen

- Technologien sind Ressourcen in `data/techs/` mit Preis, Dauer, Voraussetzungen und Wirkungen. Wirkungen sind Bausteine (Truppenart freischalten, Ertrag erhöhen, Armeegröße erhöhen, Wasser befahrbar machen).
- Jeder Spieler hat im `GameState` seine erforschten Technologien und die laufende Forschung.
- Neuer Command: Forschung beginnen. Bots forschen mit demselben Command.
- Auf der Weltkarte: ein Bildschirm für den Baum.
