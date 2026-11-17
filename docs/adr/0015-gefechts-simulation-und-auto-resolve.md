# ADR 0015 – Gefechts-Simulation und Auto-Resolve

- **Status:** Vorgeschlagen
- **Datum:** 2026-11-17

## Kontext

Architekturregel 5 verlangt eine einzige Kampfformel für das gespielte Gefecht und für
Auto-Resolve. Dieses ADR ersetzt das zurückgezogene ADR 0010.

Neu gegenüber dem ersten Prototyp:

- **Figuren bewegen sich einzeln.** Im ersten Prototyp war eine Truppe für die Regeln ein einziger Körper, die Figuren waren nur Darstellung. Jetzt ist jede Figur ein eigener Teil der Simulation mit eigenem Verhalten (ADR 0017).
- Die Umgebung ist größer und hat Hindernisse (ADR 0014).
- Fähigkeiten und Verhalten sind Bausteine (ADR 0016).
- Kein feines Balancing und keine engen Balance-Tests.

## Begriffe

| Deutsch | Code | Bedeutung |
| --- | --- | --- |
| Truppe | `Unit` | Eintrag in der Armee, im Gefecht eine Gruppe von Figuren |
| Figur | `BattleFigure` | ein selbstständig handelndes Element: ein Soldat, ein Reiter mit Pferd, ein Geschütz mit Mannschaft |
| Befehl | `BattleOrder` | Anweisung des Spielers an Figuren (ADR 0013) |

Die Einträge kommen ins Glossar der `CLAUDE.md`, sobald das ADR angenommen ist.

## Offene Fragen

### A. Wie rechnet Auto-Resolve?

1. **Geschlossene Formel.** Sehr schnell, aber eine zweite Berechnung neben dem Gefecht. Sie läuft mit jeder neuen Truppe und jeder neuen Fähigkeit auseinander.
2. **Dieselbe Simulation ohne Bild.** Auto-Resolve lässt das Gefecht durchlaufen, nur ohne Darstellung und so schnell wie möglich.
3. **Dieselbe Simulation, aber gröber** (Truppen als ein Körper). Schneller, aber wieder zwei Regelwerke.

**Empfehlung: Option 2.** Weil Figuren selbstständig handeln, ist der Unterschied sehr klein:
**Auto-Resolve ist ein Gefecht, in dem niemand Befehle gibt.** Ein gespieltes Gefecht ohne
einen einzigen Befehl muss dasselbe Ergebnis liefern wie das berechnete. Das prüft ein Test und
sichert damit Architekturregel 5.

### B. Ablauf der Simulation

Vorschlag ohne Alternativen, weil er aus den Architekturregeln folgt:

- Feste Schritte, 10 pro Sekunde. Die Ansicht bewegt die Figuren dazwischen weich. Beim Vorspulen laufen mehr Schritte pro Sekunde.
- Alle Werte sind ganze Zahlen, auch Positionen (in Zentimetern). Kein `float` in der Simulation.
- Figuren werden immer in derselben Reihenfolge abgearbeitet. Zufall kommt nur aus dem Gefechts-Seed (ADR 0012).
- Gleicher Seed und gleiche Befehle zum gleichen Schritt ergeben dasselbe Gefecht. Gespeichert wird trotzdem nur das Ergebnis (ADR 0002).
- Die Simulation kennt keine Truppennamen. Sie führt nur aus, was Fähigkeiten und Verhalten aus den Daten vorgeben (ADR 0016, 0017).

Ein Schritt besteht aus: Befehle übernehmen, Figuren entscheiden lassen, bewegen, Fähigkeiten
ausführen, Wirkungen anwenden, Ende prüfen.

### C. Was zählt als Figur?

1. **Jeder Mensch und jedes Pferd einzeln.** Ein Geschütz hätte drei oder vier Figuren Mannschaft, die getrennt herumlaufen könnten.
2. **Ein selbstständig handelndes Element.** Ein Soldat, ein Reiter mit Pferd, ein Geschütz mit Mannschaft sind je eine Figur. Wie viele Menschen die Darstellung zeigt, ist ihre Sache.

**Empfehlung: Option 2.** Die Zahl der Figuren je Truppe ist ein Wert der Truppenart. Startwerte
zum Beispiel: Infanterie 8, Kavallerie 5, Artillerie 2 Geschütze. Die Zahlen sind nicht
festgelegt und stehen in `data/units/`.

### D. Wie wird ein Angriff berechnet?

1. **Fester Schaden je Angriff.** Gleiche Gefechte verlaufen immer gleich.
2. **Trefferwurf je Angriff.** Trefferchance = Grundwert × Deckung des Ziels × Abzug bei großer Entfernung. Ein Treffer macht Schaden = Grundwert × Wirkung gegen die Merkmale des Ziels. Der Schaden geht auf die Lebenspunkte der getroffenen Figur.

**Empfehlung: Option 2,** wie im ersten Prototyp, jetzt je Figur statt je Truppe. Weiter gilt:

- Nahkampf ist keine eigene Regel, sondern ein Angriff mit sehr kurzer Reichweite (ADR 0011, Frage f).
- Direkter Beschuss braucht freie Sicht. Wald und Felsgruppen versperren sie (ADR 0011, Frage g, und ADR 0014).
- Eigene Figuren werden nicht getroffen und versperren die Sicht nicht.
- Sturmangriff, Karree und Moral gibt es jetzt nicht (ADR 0011, Frage f). Sie wären später neue Bausteine nach ADR 0016.
- Alle Zahlen stehen in `data/`. Änderungen an Zahlen brauchen kein ADR, Änderungen an diesem Ablauf schon.

### E. Bewegung einzelner Figuren

1. **Luftlinie zum Ziel.** Figuren bleiben an Hindernissen und am Fluss hängen.
2. **Wegsuche auf dem Raster plus Ausweichen.** Für jedes Ziel wird einmal ein Wegefeld auf dem Raster der Umgebung berechnet. Alle Figuren mit diesem Ziel folgen ihm. Figuren halten Abstand zueinander und stehen nicht ineinander.
3. **Godots Navigation.** Sie gehört zum Szenenbaum, rechnet mit Fließkommazahlen und ist in der Simulation nicht erlaubt (Architekturregel 1).

**Empfehlung: Option 2.** Die Wegsuche nutzt die vorhandene Mathematik soweit möglich, ist aber
ein Quadratraster und kein Hexraster.

### F. Rechenzeit

Einzelne Figuren kosten mehr Rechenzeit als acht Truppen-Körper. Bei vier Truppen je Seite sind
es etwa 50 Figuren im Gefecht. Ein berechnetes Gefecht von drei Minuten hat 1.800 Schritte.

1. **Jede Figur entscheidet in jedem Schritt neu.** Am einfachsten, aber am teuersten.
2. **Figuren entscheiden nur alle paar Schritte, zeitlich versetzt.** Bewegung und Angriffe laufen weiter in jedem Schritt. Ein Suchraster hält die Suche nach Zielen in der Nähe billig. Das gilt im gespielten und im berechneten Gefecht gleich.
3. **Auto-Resolve mit gröberen Schritten.** Schneller, aber dann rechnet Auto-Resolve nicht mehr dasselbe.

**Empfehlung: Option 2,** mit einem festen Ziel: Ein berechnetes Gefecht dauert auf einem
Android-Mittelklasse-Gerät höchstens etwa eine halbe Sekunde. Das wird früh gemessen, bevor
die Ansicht entsteht. Berechnete Gefechte laufen wie die Bot-Züge in Scheiben über mehrere
Frames, damit das Spiel nicht stockt.

**Das ist das größte technische Risiko dieses Neustarts.** Wird das Ziel verfehlt, komme ich
mit Messwerten und Optionen zurück, bevor ich die Regeln ändere.

## Folgen

- `src/sim/combat/` enthält die Simulation. Sie läuft ohne Szene und ist in der CI testbar.
- Tests prüfen nur Grundsätzliches: Ein Gefecht endet. Gleicher Seed ergibt dasselbe Ergebnis. Ein gespieltes Gefecht ohne Befehle ergibt dasselbe wie Auto-Resolve. Tote Figuren handeln nicht mehr. Es gibt keine Tests mit engen Grenzen für Siegquoten oder Dauer.
- Technische Obergrenze für berechnete Gefechte: Nach einer festen Zahl von Schritten zählt das Gefecht als Rückzug des Angreifers (ADR 0012).
- Seegefechte wären später dieselbe Simulation mit anderen Figuren und einer anderen Umgebung (ADR 0011).
