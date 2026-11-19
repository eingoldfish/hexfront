# ADR 0023 – Sieg, Niederlage und Aufbau einer Partie

- **Status:** Angenommen
- **Datum:** 2026-11-18
- **Entschieden von:** Philipp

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


## Entscheidung

Philipp hat am 2026-11-18 entschieden. Wo er von der Empfehlung abweicht, steht es dabei. Die Fragen oben zeigen den Stand des Vorschlags, es gilt diese Tabelle.

| Frage | Entscheidung |
| --- | --- |
| A. Sieg | **Abweichend von der Empfehlung:** zwei Spielmodi. Klassisch: Man gewinnt, wenn man die Hauptstädte aller Gegner hält. Dominanz: Man gewinnt, wenn man alle besetzten Städte eingenommen hat. Neutrale Städte zählen nicht, Städte von Bündnispartnern schon. |
| B. Ausscheiden | Option 1: wenn ein Spieler keine Stadt mehr hat. |
| C. Mensch scheidet aus | Option 1: Die Partie endet. |
| D. Hauptmenü | **Erweitert:** Fortsetzen. Alte Partien weiterspielen. Neue Partie mit Kartengröße, Zahl der Bots, Schwierigkeitsstufe der Bots und automatischem oder eigenem Seed. |
| E. Speichern | **Abweichend von der Empfehlung:** Mehrere Partien bleiben gespeichert und lassen sich weiterspielen. Jede wird automatisch gesichert. |
| F. Bots | Zahl nach Kartengröße wie in ADR 0005. **Abweichend von der Empfehlung:** Es gibt verschiedene Schwierigkeitsstufen. |
| G. Rundenlimit | Option 1: keines. |

Noch offen:

- **Der Hebel der Schwierigkeitsstufen.** Vorschlag: Ertrag und Vorsicht des Bots je Stufe (ADR 0024).
- **Bündnisse und Sieg im klassischen Modus:** ob man auch die Hauptstädte der Partner halten muss. Wichtig wird das mit der Diplomatie in Phase 4.

## Folgen

- Der Stand jedes Spielers (aktiv, ausgeschieden) und der Sieger stehen im `GameState`. Geprüft wird nach jedem Command, der Städte verändert.
- `main` wird aufgeteilt: Hauptmenü, Partie, Gefecht. Das stand ohnehin aus (Architekturprüfung nach Phase 1).
- Der Spielstand wächst um Städte, Vorrat, Forschung und Sieger. Die Version bleibt 1 bis zum ersten Release.
- Ein Test spielt 100 Bot-Partien ohne Absturz durch (Abnahme der Roadmap).

Durch die Entscheidung kommt dazu:

- Der Spielmodus gehört zu den Einstellungen einer Partie und steht im Spielstand.
- Es gibt eine Liste gespeicherter Partien. Wie viele es höchstens sind und wie man eine löscht, ist ein Detail der Oberfläche.

## Nachtrag 2026-11-19: Umsetzung von Sieg und Niederlage (Schritt 8, erster Teil)

So ist es umgesetzt:

| Thema | Regel |
| --- | --- |
| Ausscheiden | Wer keine Stadt mehr hat, ist ausgeschieden. Seine Armeen verschwinden, seine Züge werden übersprungen. |
| Klassisch | Es gewinnt, wer die Hauptstädte aller Gegner hält. Eine Hauptstadt bleibt die Hauptstadt ihres ersten Besitzers, auch wenn sie erobert ist oder ihr Besitzer ausgeschieden ist. Hält ein Dritter eine davon, ist die Partie noch nicht entschieden. |
| Dominanz | Es gewinnt, wer alle Städte hält, die einem Spieler gehören. Neutrale Städte zählen nicht. |
| Letzter Spieler | Wer als Einziger übrig ist, hat in beiden Modi gewonnen. |
| Mensch scheidet aus | Die Partie endet mit „Niederlage“. Die Bots spielen nicht zu Ende. |
| Nach dem Ende | Kein Befehl ist mehr gültig. |

Der Modus steht im Spielstand. Bis es das Hauptmenü gibt (zweiter Teil von Schritt 8), startet jede Partie im klassischen Modus.

Weiter offen: ob man im klassischen Modus auch die Hauptstädte von Bündnispartnern halten muss. Das wird mit der Diplomatie in Phase 4 entschieden; bis dahin gibt es keine Bündnisse.

## Nachtrag 2026-11-19: Hauptmenü und Spielstände (Schritt 8, zweiter Teil)

So ist es umgesetzt:

| Thema | Regel |
| --- | --- |
| Start | Das Spiel beginnt im Hauptmenü: „Fortsetzen“, „Gespeicherte Partien“, „Neue Partie“. |
| Neue Partie | Kartengröße (Klein, Mittel, Groß), Zahl der Bots (so viele, wie die Kartengröße nach ADR 0005 zulässt), Spielmodus, Schwierigkeit, Seed. Ein leeres Seed-Feld heißt Zufall. Als Seed gilt nur eine Zahl. |
| Speichern | Jede Partie hat ihren eigenen Spielstand. Er wird geschrieben, wenn der Zug des Menschen beginnt, wenn die Partie endet, beim Wechsel ins Menü und wenn die App in den Hintergrund geht. Es gibt keinen Knopf „Speichern“. |
| Fortsetzen | Öffnet die zuletzt gespeicherte Partie, die noch nicht beendet ist. |
| Liste | Zeigt alle Partien, neueste zuerst, mit Runde, Kartengröße, Zahl der Bots, Modus, Schwierigkeit und Zeit. Jede lässt sich laden oder löschen. Beendete Partien stehen mit „gewonnen“ oder „verloren“ darin. |
| Grenze | Es bleiben die 20 neuesten Partien. Ältere werden gelöscht, wenn eine neue beginnt. |
| Zurück | Im Spiel führt „Menü“ oben rechts ins Hauptmenü, ebenso der Knopf am Ende einer Partie. |

Die Schwierigkeit wird gewählt und gespeichert, wirkt aber erst mit dem Bot für Phase 3 (ADR 0024). Womit sich die Stufen unterscheiden, ist dort noch zu entscheiden.

Zum Spielstand-Format (ADR 0003): Es bleibt Version 1. Seit Phase 3 sind Städte, Bauten, Vorräte, Forschung, Modus, Schwierigkeit und Sieger dazugekommen. Das ist vor dem ersten Release erlaubt; alte Spielstände aus früheren Test-Builds lassen sich nicht mehr laden und erscheinen in der Liste als „nicht lesbar“.
