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

## Nachtrag 2026-11-17: Bewegung nach Spielerwissen

**Status dieses Nachtrags:** Angenommen, entschieden von Philipp.

### Kontext

Die Markierung der erreichbaren Felder rechnet bisher mit allen Armeen, auch mit unsichtbaren.
Eine verdeckte fremde Armee verrät sich so, weil ihr Feld nicht leuchtet. Routen können außerdem
über unerkundete Felder führen. Der Bot hat dafür eine eigene Kostenrechnung, die nur sein Wissen
nutzt. Mit Gefechten kommt die Frage dazu, was passiert, wenn eine Armee auf einen Gegner trifft,
den ihr Besitzer nicht gesehen hat.

### Entscheidung: planen nach Wissen, ausführen nach Wahrheit

1. **Planung nur mit Spielerwissen.** Markierung und Route berücksichtigen nur erkundete Felder und fremde Armeen, die der Spieler gerade sieht.
2. **Ausführung Feld für Feld.** Steht auf dem nächsten Feld eine Armee, die bei der Planung nicht zu sehen war, bleibt die eigene Armee davor stehen. Sie behält ihre restlichen Bewegungspunkte. Der Gegner ist ab dann sichtbar.
3. **Kein Gefecht aus Versehen.** Ein Angriff ist immer ein bewusster Zug auf ein Feld mit sichtbarem Gegner (ADR 0009).
4. **Dieselbe Regel für Mensch und Bot.** Die eigene Kostenrechnung des Bots entfällt.

### Folgen

- Die Markierung verrät keine verdeckten Armeen mehr.
- Ein Zug kann kürzer ausfallen als geplant. Die Darstellung zeigt die tatsächlich gelaufene Route.
- Der Zug bleibt ein einzelner Command und damit wiederholbar: Sein Ergebnis folgt allein aus dem Spielzustand.
