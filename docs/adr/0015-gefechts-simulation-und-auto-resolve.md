# ADR 0015 – Gefechts-Simulation und Auto-Resolve

- **Status:** Angenommen
- **Datum:** 2026-11-17
- **Entschieden von:** Philipp

## Kontext

Dieses ADR ersetzt das zurückgezogene ADR 0010. Es legt fest, wie das gespielte Gefecht
simuliert wird und wie Auto-Resolve rechnet.

**Entscheidung von Philipp (2026-11-17):** Auto-Resolve muss das Gefecht nicht durchsimulieren.
Es reicht eine einfache Rechnung aus Zahl, Stärken und Schwächen der Truppen mit etwas Zufall,
weil man das berechnete Gefecht ohnehin nicht sieht.

Das ändert **Architekturregel 5** („Eine Kampfformel … Keine zweite, abweichende Berechnung“)
und den entsprechenden Satz in ADR 0002. Abschnitt A schlägt die neue Fassung vor.

Neu gegenüber dem ersten Prototyp:

- **Figuren bewegen sich einzeln.** Im ersten Prototyp war eine Truppe für die Regeln ein einziger Körper, die Figuren waren nur Darstellung. Jetzt ist jede Figur ein eigener Teil der Simulation mit eigenem Verhalten (ADR 0017).
- Die Umgebung ist größer und hat Hindernisse, Hochflächen und Aufgänge (ADR 0014).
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

Entschieden ist: eine einfache Rechnung mit Zufall, keine Simulation. Offen sind vier Einzelheiten.

**A1. Form der Rechnung**

1. **Ein Vergleich.** Jede Seite bekommt eine Gesamtstärke. Der Zufall entscheidet nach dem Verhältnis, wer gewinnt. Die Verluste des Siegers folgen aus dem Verhältnis. Sehr einfach, aber es ist unklar, welche Truppe wie viele Figuren verliert.
2. **Wenige Runden.** In jeder Runde fügt jede Seite der anderen Schaden zu: Summe über ihre Truppen aus Figuren × Stärke × Vorteil gegen die gegnerischen Truppen, mal ein kleiner Zufallswert. Der Schaden wird auf die gegnerischen Truppen verteilt und kostet Figuren. Das läuft, bis eine Seite keine Figuren mehr hat. Das sind höchstens einige Dutzend Rechenschritte.

**Empfehlung: Option 2.** Sie ist immer noch eine kurze Gleichung, liefert aber von selbst die
Überlebenden je Truppe, die der `BattleResolvedCommand` braucht (ADR 0012). Stärken und
Schwächen wirken, weil der Vorteil je Paarung eingerechnet wird.

**A2. Woher kommen Stärke und Schwäche?**

1. **Eigene Werte je Truppenart** nur für Auto-Resolve. Frei einstellbar, aber jede neue Truppe braucht zusätzliche Zahlen, und sie können den Werten im Gefecht widersprechen.
2. **Abgeleitet aus den Gefechtswerten.** Die Stärke einer Figur ergibt sich aus Lebenspunkten und Schaden pro Zeit ihres Angriffs, der Vorteil aus der Wirkung gegen die Merkmale des Ziels (ADR 0016). Eine neue Truppe braucht keine zusätzliche Zahl.
3. **Abgeleitet, mit einem Korrekturwert je Truppenart in den Daten** (Startwert 100 %).

**Empfehlung: Option 3.** Die Rechnung bleibt an denselben Daten wie das gespielte Gefecht.
Der Korrekturwert fängt auf, was die Ableitung nicht sieht, zum Beispiel Tempo oder Reichweite.

**A3. Gelände**

1. **Zählt nicht.**
2. **Ein Bonus für den Verteidiger** je nach Kartenfeld: Wald, Hügel, Fluss an der überschrittenen Kante. Die Prozentwerte stehen in `data/`.

**Empfehlung: Option 2.** Sonst wäre Gelände für Bots und für berechnete Gefechte wertlos.

**A4. Ende eines berechneten Gefechts**

1. **Immer bis zur Vernichtung einer Seite.**
2. **Der Angreifer bricht ab,** wenn seine Stärke unter einen Anteil der gegnerischen fällt, und zieht sich zurück (ADR 0012, Frage C).

**Empfehlung: Option 1 für den Prototyp.** Option 2 ist später eine Zeile mehr und ein Wert in den Daten.

**Zufall:** Er kommt aus dem Gefechts-Seed (ADR 0012). Gleicher Seed, gleiches Ergebnis. Die
Streuung ist ein Wert in `data/` (Startwert etwa ±15 % je Runde).

**Neue Fassung von Architekturregel 5 (Vorschlag):**

> **Eine Quelle für Kampfwerte.** Das gespielte Gefecht und Auto-Resolve lesen dieselben
> Einheitenwerte und Geländemodifikatoren aus `data/`. Das gespielte Gefecht simuliert sie,
> Auto-Resolve verrechnet sie in einer einfachen Formel in `src/sim/combat/`. Auto-Resolve
> bekommt keine eigenen, unabhängigen Truppenwerte.

Was das bedeutet, damit es keine Überraschung wird:

- Gespieltes und berechnetes Gefecht können bei derselben Aufstellung deutlich verschieden ausgehen. Das ist gewollt und wird nicht getestet.
- Hochflächen, Aufgänge und das Verhalten der Figuren kommen in der Rechnung nicht vor, nur als pauschaler Bonus.
- Der Vergleich „Auto-Resolve weicht kaum vom gespielten Ergebnis ab“ aus der Roadmap entfällt als Abnahmekriterium.
- Bot gegen Bot kostet praktisch keine Rechenzeit mehr.

### B. Ablauf der Simulation

Vorschlag ohne Alternativen, weil er aus den Architekturregeln folgt:

- Feste Schritte, 10 pro Sekunde. Die Ansicht bewegt die Figuren dazwischen weich. Beim Vorspulen laufen mehr Schritte pro Sekunde.
- Alle Werte sind ganze Zahlen, auch Positionen (in Zentimetern). Kein `float` in der Simulation.
- Figuren werden immer in derselben Reihenfolge abgearbeitet. Zufall kommt nur aus dem Gefechts-Seed (ADR 0012).
- Gleicher Seed und gleiche Befehle zum gleichen Schritt ergeben dasselbe Gefecht. Das hält Gefechte testbar. Gespeichert wird trotzdem nur das Ergebnis (ADR 0002).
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
- Direkter Beschuss braucht freie Sicht. Wald versperrt sie (ADR 0011, Frage g). Ob Höhe den Beschuss beeinflusst, steht in ADR 0014, Frage D3.
- Eigene Figuren werden nicht getroffen und versperren die Sicht nicht.
- Sturmangriff, Karree und Moral gibt es jetzt nicht (ADR 0011, Frage f). Sie wären später neue Bausteine nach ADR 0016.
- Alle Zahlen stehen in `data/`. Änderungen an Zahlen brauchen kein ADR, Änderungen an diesem Ablauf schon.

### E. Bewegung einzelner Figuren

1. **Luftlinie zum Ziel.** Figuren bleiben an Hindernissen und am Fluss hängen.
2. **Wegsuche auf dem Raster plus Ausweichen.** Für jedes Ziel wird einmal ein Wegefeld auf dem Raster der Umgebung berechnet. Alle Figuren mit diesem Ziel folgen ihm. Wände sind gesperrt, Aufgänge sind Durchgänge (ADR 0014). Figuren halten Abstand zueinander und stehen nicht ineinander.
3. **Godots Navigation.** Sie gehört zum Szenenbaum, rechnet mit Fließkommazahlen und ist in der Simulation nicht erlaubt (Architekturregel 1).

**Empfehlung: Option 2.** Das Raster im Gefecht ist ein Quadratraster. Die Hex-Pfadsuche der
Weltkarte lässt sich dafür nicht direkt verwenden.

### F. Rechenzeit im gespielten Gefecht

Weil Auto-Resolve nicht mehr simuliert, zählt nur noch das gespielte Gefecht. Bei vier Truppen
je Seite sind es etwa 50 Figuren und 10 Schritte pro Sekunde, beim Vorspulen 40.

1. **Jede Figur entscheidet in jedem Schritt neu.** Am einfachsten.
2. **Figuren entscheiden nur alle paar Schritte, zeitlich versetzt.** Bewegung und Angriffe laufen weiter in jedem Schritt. Ein Suchraster hält die Suche nach Zielen in der Nähe billig.

**Empfehlung: Option 2.** Das ist wenig Mehraufwand und lässt Luft für größere Armeen und für
das Vorspulen. Gemessen wird früh auf dem Handy: Das Gefecht soll bei 4-fachem Tempo flüssig bleiben.

## Entscheidung

Philipp hat am 2026-11-17 alle Empfehlungen angenommen:

| Frage | Entscheidung |
| --- | --- |
| A. Auto-Resolve | Einfache Rechnung mit Zufall, keine Simulation. A1: wenige Runden. A2: Stärken aus den Gefechtswerten abgeleitet, mit Korrekturwert. A3: Bonus für den Verteidiger je Gelände. A4: bis zur Vernichtung. |
| Architekturregel 5 | neue Fassung wie vorgeschlagen, steht in der `CLAUDE.md` |
| B. Ablauf | wie vorgeschlagen: feste Schritte, ganze Zahlen |
| C. Figur | Option 2: ein selbstständig handelndes Element. |
| D. Angriff | Option 2: Trefferwurf je Angriff. |
| E. Bewegung | Option 2: Wegsuche auf dem Raster plus Ausweichen. |
| F. Rechenzeit | Option 2: versetzte Entscheidungen. |

## Folgen

- `src/sim/combat/` enthält zwei Teile: die Simulation für das gespielte Gefecht und die Rechnung für Auto-Resolve. Beide laufen ohne Szene und sind in der CI testbar.
- Wird das ADR angenommen, ändere ich Regel 5 in der `CLAUDE.md` und ergänze ADR 0002 um einen Nachtrag.
- Tests für die Simulation prüfen nur Grundsätzliches: Ein Gefecht ohne Befehle endet. Gleicher Seed ergibt dasselbe Ergebnis. Tote Figuren handeln nicht mehr.
- Tests für Auto-Resolve: Gleicher Seed ergibt dasselbe Ergebnis. Es überleben nie mehr Figuren als vorher. Eine klar überlegene Armee gewinnt fast immer. Eine erfundene Truppenart aus Testdaten lässt sich verrechnen.
- Es gibt keine Tests mit engen Grenzen für Siegquoten oder Dauer und keinen Abgleich zwischen gespieltem und berechnetem Gefecht.
- Seegefechte wären später dieselbe Rechnung mit Schiffen und, wenn sie spielbar werden, dieselbe Simulation mit einer anderen Umgebung (ADR 0011).
