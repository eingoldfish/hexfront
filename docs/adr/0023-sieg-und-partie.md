# ADR 0023 – Sieg, Niederlage und Aufbau einer Partie

- **Status:** Vorgeschlagen
- **Datum:** 2026-11-17

## Kontext

Die Roadmap verlangt für Phase 3: Siegbedingung, Hauptmenü, Spielstand. Abnahme ist eine komplette
Partie gegen zwei Bots auf der kleinen Karte, die man gewinnen und verlieren kann. Heute startet
das Spiel sofort eine Partie mit einem Menschen und zwei Bots auf der mittleren Karte, lädt nichts
und endet nie. Das Speicherformat und seine Prüfung gibt es schon (ADR 0003).

Fragen, die du schon beantwortet hast, stehen trotzdem hier, mit dem Vermerk **(schon entschieden, bitte bestätigen)**. Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Wann hat man gewonnen?

1. **Eroberung:** Man ist der letzte Spieler mit einer Stadt.
2. **Hauptstädte:** Man hält die Hauptstädte aller Gegner. Schneller als 1, weil man nicht jede Kleinstadt jagen muss.
3. **Punkte nach einer festen Rundenzahl.**
4. **Hauptstädte, dazu ein Rundenlimit mit Punkten** als Notbremse.

**Empfehlung: Option 2.** Sie passt zum Ziel von 60 bis 90 Minuten.

### B. Wann scheidet ein Spieler aus?

1. **Wenn er keine Stadt mehr hat.** Seine restlichen Armeen verschwinden.
2. **Wenn er keine Stadt und keine Armee mehr hat.** Er kann mit einer letzten Armee zurückkommen.
3. **Wenn seine Hauptstadt fällt.** Seine übrigen Städte gehen an den Eroberer.

**Empfehlung: Option 1.** Bei Option 3 kippen Partien sehr plötzlich.

### C. Was passiert, wenn der Mensch ausscheidet?

1. **Die Partie endet** mit einem Bildschirm „Niederlage“.
2. **Er kann zusehen,** wie die Bots zu Ende spielen.

**Empfehlung: Option 1.**


### D. Was bietet das Hauptmenü?

1. **Fortsetzen und Neue Partie.** Neue Partie fragt nach Kartengröße, Zahl der Bots und optional einem Seed.
2. **Dazu Einstellungen** (Ton, Sprache) und eine Anleitung.

**Empfehlung: Option 1 in Phase 3.** Einstellungen und Einführung gehören laut Roadmap zu Phase 6.

### E. Wie wird gespeichert?

1. **Automatisch, eine laufende Partie:** bei jedem Rundenwechsel und wenn die App in den Hintergrund geht. „Fortsetzen“ lädt sie.
2. **Dazu mehrere Spielstände von Hand.**

**Empfehlung: Option 1.**


### F. Wie viele Bots, wie stark?

1. **Nach Kartengröße wie in ADR 0005** (klein 2 bis 3 Spieler, mittel 3 bis 5, groß 5 bis 8), eine Stärke.
2. **Dazu drei Schwierigkeitsgrade.**

**Empfehlung: Option 1.** Schwierigkeitsgrade kommen, wenn der Bot gut genug ist, dass sie etwas bedeuten.

### G. Gibt es ein Rundenlimit?

1. **Nein.**
2. **Ja,** danach gewinnt, wer die meisten Städte hat.

**Empfehlung: Option 1.**


## Folgen

- Der Stand jedes Spielers (aktiv, ausgeschieden) und der Sieger stehen im `GameState`. Geprüft wird nach jedem Command, der Städte verändert.
- `main` wird aufgeteilt: Hauptmenü, Partie, Gefecht. Das stand ohnehin aus (Architekturprüfung nach Phase 1).
- Der Spielstand wächst um Städte, Vorrat, Forschung und Sieger. Die Version bleibt 1 bis zum ersten Release.
- Ein Test spielt 100 Bot-Partien ohne Absturz durch (Abnahme der Roadmap).
