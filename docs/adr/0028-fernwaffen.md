# ADR 0028 – Fernwaffen: Beschuss auf der Karte und Feuerunterstützung im Gefecht

- **Status:** Angenommen
- **Datum:** 2026-11-30
- **Entschieden von:** Philipp (2026-11-30)

## Kontext

Das Konzept sieht vor, dass Fernwaffen auch ohne Gefecht auf der Karte schießen. So schwächen sie
gegnerische Truppen vor einem Gefecht. Das zählt als ihr Einsatz für diese Runde, und der
Schaden wird direkt berechnet (Konzeptpunkte 12 und 14). Im Gefecht sind Fernwaffen eine
Fähigkeit, die Truppen abrufen können, deren Reichweite das Gefechtsfeld erreicht. Jede Fernwaffe
schießt einmal pro Runde (Konzeptpunkt 4).

Laut ADR 0011 und der Entscheidung vom 18.11. ist die Fernwaffe die **Artillerie.** Schiffe
beschießen vorerst kein Land.

Fragen, die das Konzept schon beantwortet, stehen trotzdem hier, mit dem Vermerk **(schon
entschieden, bitte bestätigen)**. Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Wer hat eine Fernwaffe?

1. **Jede Truppe mit dem Merkmal „Fernwaffe“** in ihren Daten, heute nur die Artillerie.
2. **Fest die Artillerie.**

**Empfehlung: Option 1.** Reichweite und Wirkung stehen bei der Truppenart; neue Geschütze
brauchen keinen neuen Code (CLAUDE.md, Regel 6).

### B. Beschuss auf der Karte (schon entschieden, bitte bestätigen)

Eine Armee mit Artillerie wählt in ihrem Zug ein Ziel in Reichweite. Jede ihrer Artillerie-Truppen
schießt einmal. Der Schaden wird sofort berechnet, ohne Gefechtsansicht.

**Empfehlung: so übernehmen,** mit den Einzelheiten aus C bis F.

### C. Reichweite und Sicht

- **Reichweite:** 2 Felder. Sie steht als Wert bei der Truppenart.
- **Sicht:** Das Ziel muss der Spieler gerade sehen.
- **Ziele:** Armeen von Spielern, mit denen man im Krieg ist (ADR 0026), auch in Städten. Eine
  leere Stadt beschießen bringt nichts: Die Miliz ist bei jedem Angriff wieder voll.

**Empfehlung: so.** Eine Sperre durch Gebirge wäre genauer, ist auf der Karte aber schwer zu
verstehen.

### D. Bewegen und schießen

1. **Entweder oder:** Eine Armee, die schießt, darf sich in diesem Zug nicht mehr bewegen, und eine
   Armee, die sich schon bewegt hat, darf nicht mehr schießen.
2. **Schießen nach der Bewegung,** solange noch Bewegungspunkte übrig sind.

**Empfehlung: Option 1.** Geschütze müssen abprotzen und aufbauen, wie im Gefecht. So bleibt es
eine Entscheidung: vorrücken oder schießen.

### E. Wie viel Schaden?

- Jedes Geschütz schießt einmal und trifft mit seiner Treffsicherheit aus den Gefechtsdaten.
- **Ein Treffer** tötet 1 Figur der Zieltruppe, gegen Infanterie 2. Die Stärke gegen
  Infanterie steht schon heute in den Daten.
- **Wer getroffen wird,** entscheidet der Zufall unter den Truppen des Ziels.
- **Schutz durch Gelände** senkt die Treffsicherheit wie im berechneten Gefecht: Hügel 25 %,
  Wald 25 %, Stadtmauer 50 %.
- **Eine Truppe ohne Figuren** verlässt die Armee wie nach einem Gefecht.

**Empfehlung: so.** Eine Artillerie mit 2 Geschützen tötet damit im Mittel etwa 1 Figur, gegen
Infanterie etwa 2. Das schwächt, vernichtet aber nicht.

### F. Antwort des Gegners

1. **Keine.** Der Beschuss trifft, der Gegner antwortet nicht.
2. **Gegenfeuer:** Hat das Ziel selbst Artillerie in Reichweite, die in dieser Runde noch nicht
   geschossen hat, schießt sie zurück, und das zählt als ihr Einsatz.

**Empfehlung: Option 1.** Einfach und lesbar. Gegenbatterie-Feuer kann man später ergänzen.

### G. Feuerunterstützung im Gefecht (schon entschieden, bitte bestätigen)

Kommt es zu einem Gefecht, dürfen eigene Armeen mit Artillerie, deren Reichweite das Gefechtsfeld
erreicht und die in dieser Runde noch nicht geschossen haben, das Gefecht unterstützen. Das zählt
als ihr Einsatz für die Runde. Verbündete gehören dazu, wenn ADR 0026, Frage E so entschieden wird.

**Empfehlung: so,** mit den Einzelheiten aus H und I.

### H. Unterstützung im selbst gespielten Gefecht

1. **Eine Fähigkeit mit Knopf:** Für jede Batterie in Reichweite erscheint ein Knopf
   „Beschuss“. Der Spieler tippt ihn an und dann einen Ort im Gefecht. Nach kurzer Flugzeit
   schlagen dort die Kugeln aller Geschütze dieser Batterie ein, mit Flächenschaden wie die
   Artillerie im Gefecht. Jede Batterie einmal je Gefecht.
2. **Selbsttätig:** Die Batterie schießt alle paar Sekunden auf den nächsten Gegner.

**Empfehlung: Option 1.** Das ist die „abrufbare Fähigkeit“ aus dem Konzept und gibt dem Spieler
einen Moment der Entscheidung. Bot-Batterien schießen zu Beginn auf die größte Ansammlung.

### I. Unterstützung im berechneten Gefecht

Jede unterstützende Batterie schießt vor der ersten Runde einmal wie beim Beschuss auf der Karte
(Frage E).

**Empfehlung: so.** Das ist dieselbe Rechnung, und die Probe-Gefechte der Bots sehen die
Unterstützung mit.

### J. Bedienung auf der Karte

- **Wählen:** Eine eigene Armee mit Artillerie, die noch schießen darf, zeigt in der Leiste
  „Beschießen“. Danach sind die Ziele in Reichweite markiert, eine andere Farbe als Angriffsziele.
  Antippen schießt.
- **Ergebnis:** Eine kurze Meldung („Beschuss: 3 Figuren verloren“) und Einschläge auf dem
  Zielfeld.
- **Einsatz verbraucht:** Wer diese Runde schon geschossen hat, trägt ein kleines Zeichen.

**Empfehlung: so.**

## Entscheidung

Philipp hat am 2026-11-30 alle Empfehlungen angenommen. Die Fragen oben zeigen den Vorschlag, es
gilt diese Tabelle.

| Frage | Entscheidung |
| --- | --- |
| A. Wer | Option 1: jede Truppe mit dem Merkmal Fernwaffe in ihren Daten, heute die Artillerie. |
| B. Beschuss auf der Karte | Jede Artillerie-Truppe der Armee schießt einmal, Schaden sofort berechnet. |
| C. Reichweite | 2 Felder, das Ziel muss sichtbar sein, nur Armeen von Spielern im Krieg. |
| D. Bewegen und schießen | Option 1: entweder oder. |
| E. Schaden | Ein Wurf je Geschütz mit seiner Treffsicherheit, gesenkt durch Geländeschutz; 1 Figur je Treffer, gegen Infanterie 2. |
| F. Antwort | Option 1: kein Gegenfeuer. |
| G. Unterstützung im Gefecht | Batterien in Reichweite, die noch nicht geschossen haben, unterstützen; das ist ihr Einsatz der Runde. |
| H. Im gespielten Gefecht | Option 1: Knopf „Beschuss“ je Batterie und ein Zielort. |
| I. Im berechneten Gefecht | Jede Batterie schießt vor der ersten Runde einmal wie auf der Karte. |
| J. Bedienung | „Beschießen“ in der Leiste, Ziele in eigener Farbe, Meldung und Einschläge, Zeichen für verbrauchten Einsatz. |

## Folgen

- **Neues Command:** Beschießen mit Armee und Ziel. Bots benutzen es auch.
- **Truppendaten:** Truppen mit Fernwaffe bekommen Reichweite auf der Karte und eine Kennung
  „schon geschossen“ für die laufende Runde. Die Kennung steht im Spielstand.
- **Gefecht:** Unterstützende Batterien gehen in die Daten des Gefechts ein (`PendingBattle`), für
  die Ansicht und für Auto-Resolve. Gerechnet wird in `src/sim/combat/` mit denselben Werten
  (CLAUDE.md, Regel 5).
- **Truppenlimit je Armee:** Es steigt schon heute mit der Forschung (Stabswesen, Generalstab).
  Diesen Punkt der Roadmap für Phase 4 betrachte ich als erledigt.
