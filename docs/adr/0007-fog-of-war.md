# ADR 0007 – Fog of War in zwei Stufen

- **Status:** Angenommen
- **Datum:** 2026-11-16
- **Entschieden von:** Philipp

## Kontext

Das Konzept legt fest: Die Karte ist zu Spielbeginn verdeckt und wird durch Truppen
aufgedeckt. Offen war, was ein Spieler in Gebieten sieht, die er schon erkundet hat, in denen
aber gerade keine eigenen Truppen oder Städte stehen. Die Antwort bestimmt, wie viel Wissen
Spieler und Bots haben (ADR 0002: Bots sehen nur, was ihr Spieler sehen darf).

## Optionen

1. **Eine Stufe (wie Polytopia):** Einmal erkundet ist dort alles sichtbar, auch fremde Armeen.
2. **Zwei Stufen (wie Civilization):** Erkundetes Gelände bleibt sichtbar, fremde Armeen nur in der aktuellen Sichtweite.

## Entscheidung

**Zwei Stufen.** Jedes Feld ist für jeden Spieler in genau einem von drei Zuständen:

| Zustand | Gelände | Fremde Armeen und Städte |
| --- | --- | --- |
| unerkundet | verdeckt | verdeckt |
| erkundet | sichtbar (Stand der Karte) | verdeckt |
| in Sicht | sichtbar | sichtbar |

- **Erkundet** ist dauerhaft. Diese Information gehört zum Spielstand.
- **In Sicht** ist alles innerhalb der Sichtweite einer eigenen Armee (und ab Phase 3 einer eigenen Stadt). Der Zustand wird aus den aktuellen Positionen berechnet und nicht gespeichert.
- Die **Sichtweite** ist ein Wert der Truppenart in `data/units/`. Eine Armee sieht so weit wie ihre Truppe mit der größten Sichtweite.
- Ob Gelände wie Gebirge die Sicht verdeckt, ist für Phase 1 nicht vorgesehen. Die Sichtweite ist ein einfacher Radius. Sichtlinien kommen frühestens mit der Kampfformel-Diskussion in Phase 2.
- **Verbündete teilen ihre Sicht** ab Phase 4 (Diplomatie). Bis dahin sieht jeder Spieler nur seine eigene.

## Folgen

- `GameState` speichert pro Spieler die erkundeten Felder.
- Jede Bewegung einer Armee deckt Felder auf. Das passiert im Bewegungs-Command, damit es deterministisch und für Bots gleich ist.
- Die Darstellung zeigt unerkundete Felder verdeckt und erkundete, aber nicht sichtbare Felder abgedunkelt. Fremde Armeen außerhalb der Sicht werden nicht gezeichnet.
- Bots bekommen ihre Weltsicht über dieselbe Sichtbarkeitsfunktion (ADR 0002). Damit wird verhindert, dass sie „schummeln“.

## Nachtrag 2026-11-17: Bewegung nach dem Wissen des Spielers (ADR 0012)

Entscheidung von Philipp mit dem Neustart von Phase 2:

- Ein Zug wird mit dem Wissen des Spielers geplant: erkundete Felder und fremde Armeen nur dort, wo er sie sieht.
- Ausgeführt wird gegen die Wahrheit. Trifft die Armee unterwegs auf eine bisher ungesehene Armee, hält sie davor an und behält ihre restlichen Bewegungspunkte.
- Ein Gefecht entsteht nur durch einen Zug auf eine sichtbare fremde Armee, nie aus Versehen.
- Spieler und Bots nutzen dafür dieselbe Funktion.
