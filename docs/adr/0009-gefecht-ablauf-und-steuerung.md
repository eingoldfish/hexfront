# ADR 0009 – Gefecht: Auslösung, Ablauf und Steuerung

- **Status:** Angenommen
- **Datum:** 2026-11-17
- **Entschieden von:** Philipp

## Kontext

Phase 2 ist das Go/No-Go-Gate der Roadmap: Ein Gefecht von zwei Minuten soll auf dem Handy Spaß
machen. Das Konzept legt fest:

- Echtzeit mit Pause, während der Pause keine Befehle (Entscheidung 1).
- Einzelne Truppen oder Gruppen werden gewählt und bewegt. Sie greifen Gegner in Reichweite an.
- Die Steuerung ist bewusst gröber als in Thronefall, ohne Mikromanagement.
- Kein Bau-Aspekt. Das Gelände des Feldes beeinflusst den Kampf.
- Auto-Resolve ist bei jedem Kampf wählbar, Bot gegen Bot wird immer berechnet (Entscheidung 3).

Offen ist, wie das auf einem Handy im Querformat konkret aussieht. Dieses ADR legt Auslösung,
Ablauf und Steuerung fest. Die Werte und die Schadensberechnung stehen in ADR 0010.

## Optionen

### A. Was ist eine Truppe im Gefecht?

1. **Ein Trupp aus mehreren Figuren.** Eine Truppe (`Unit`) erscheint als Gruppe, zum Beispiel sechs Soldaten. Sie wird als Ganzes gesteuert. Mit sinkenden Lebenspunkten fallen Figuren aus.
2. **Eine einzelne Figur.** Bei höchstens vier Truppen pro Armee stünden dann vier gegen vier Figuren auf dem Feld.

### B. Steuerung

1. **Antippen und Ziel antippen, feste Kamera.**
   - Die ganze Arena passt auf den Bildschirm. Die Kamera wird nicht bewegt, jede Berührung ist ein Befehl.
   - Trupp antippen wählt ihn aus. Unten steht eine Leiste mit einem Knopf pro Trupp und einem Knopf „Alle“.
   - Boden antippen: Die Auswahl geht dorthin. Gegner antippen: Die Auswahl greift ihn an.
2. **Ziehen.** Vom Trupp wird ein Pfeil zum Ziel gezogen. Das ist schnell, aber auf kleinen Bildschirmen verdeckt der Finger das Ziel, und Gruppenbefehle brauchen eine zweite Geste.
3. **Anführer steuern wie in Thronefall.** Eine Figur wird mit einem virtuellen Stick gelenkt, die Truppen folgen. Das widerspricht dem Konzept („einzelne Truppen oder Gruppen wählen“) und passt schlecht zu Artillerie.

### C. Ende des Gefechts

1. **Bis eine Seite vernichtet ist.** Einfach, aber ein aussichtsloser Angriff kostet immer die ganze Armee.
2. **Rückzug nur für den Angreifer, dazu ein Zeitlimit.** Der Angreifer kann abbrechen und steht danach mit seinen Überlebenden wieder auf dem Ausgangsfeld. Nach drei Minuten zieht er sich automatisch zurück.
3. **Rückzug für beide Seiten.** Der Verteidiger bräuchte ein freies Nachbarfeld. Das schafft Sonderfälle (kein Feld frei, Stadt) und gehört eher zu Phase 3.

## Entscheidung

### Auslösung auf der Weltkarte

- Bis zur Diplomatie (Phase 4) sind alle Spieler miteinander im Krieg.
- **Ein Zug auf ein Feld mit einer sichtbaren fremden Armee ist ein Angriff.** Das Feld muss nach den normalen Regeln erreichbar sein. Angriffe aus Versehen gibt es nicht (siehe Nachtrag zu ADR 0007).
- Der Angriff ist ein eigener Command. Danach ist ein Gefecht offen, und bis zu seinem Ergebnis ist kein anderer Command erlaubt.
- Ist ein Mensch beteiligt, wählt er: **selbst spielen** oder **berechnen lassen**. Das gilt auch, wenn ein Bot ihn angreift. Bot gegen Bot wird immer berechnet.
- Das Ergebnis kommt als `BattleResolvedCommand` zurück (ADR 0002).
  - Angreifer gewinnt: Die verteidigende Armee wird entfernt, der Angreifer rückt auf das Feld vor.
  - Verteidiger gewinnt: Die angreifende Armee ist vernichtet.
  - Angreifer zieht sich zurück: Er bleibt auf seinem Ausgangsfeld und erleidet den Rückzugsverlust (siehe „Ende“).
  - In allen Fällen behalten überlebende Truppen ihre Verluste. Der Angreifer hat danach keine Bewegungspunkte mehr.
- Heilung kommt mit den Städten in Phase 3.

### Truppe und Steuerung

- **Option A1: Trupp aus mehreren Figuren.** Für die Regeln ist ein Trupp ein einziger Körper mit Position und Lebenspunkten. Die Figuren sind Darstellung.
- **Option B1: Antippen und Ziel antippen bei fester Kamera.**
  - Truppen schießen von selbst auf den nächsten Gegner in Reichweite. Ein angetipptes Ziel hat Vorrang.
  - Ein neuer Befehl ersetzt den alten. Es gibt keine Befehlsketten und keine Formationen.
  - Der Pause-Knopf hält das Gefecht an. In der Pause werden keine Befehle angenommen.
  - **Vorspulen:** Ein Knopf schaltet zwischen normalem Tempo, 2-fach und 5-fach um. Befehle sind auch beim Vorspulen möglich. Das Ergebnis ändert sich dadurch nicht, weil die Simulation nur schneller durchläuft (ADR 0010).
- Den Gegner steuert im Prototyp eine einfache Gefechts-KI: vorrücken bis in Reichweite, schießen, Artillerie hinten halten. Dieselbe KI führt im Auto-Resolve beide Seiten (ADR 0010).

### Arena

- Die Arena ist ein festes Rechteck, das im Querformat ganz auf den Bildschirm passt.
- Ihr Inhalt folgt aus dem Feld der Weltkarte und wird aus Seed und Feld abgeleitet, ist also für dasselbe Feld immer gleich:
  - **Wald:** Baumgruppen. Sie geben Deckung und versperren die Sicht.
  - **Hügel:** eine erhöhte Zone. Wer oben steht, schießt weiter.
  - **Fluss an der überschrittenen Kante:** ein Fluss quer durch die Arena. Er bremst.
  - **Flaches Land:** offen, mit wenigen Deckungen.
- Der Angreifer startet an der Seite, von der er auf der Weltkarte kommt. Der Verteidiger startet in der Mitte der Gegenseite.
- Stadt-Arenen kommen mit den Städten in Phase 3.

### Ende

Philipp hat hier anders entschieden als empfohlen: **Vernichtung oder Rückzug, kein Zeitlimit.**

- Das Gefecht endet, wenn eine Seite vernichtet ist oder wenn der Angreifer sich zurückzieht.
- Es gibt **kein Zeitlimit**. Wem ein Gefecht zu lange dauert, der spult vor.
- **Rückzug kostet:** Beim Rückzug verliert der Angreifer zusätzlich einen Prozentsatz seiner noch lebenden Figuren. Der Wert steht in `data/` (Startwert 25 %) und wird mit den Handy-Tests eingestellt.
- Den Rückzug gibt es nur für den Angreifer. Ein Rückzug des Verteidigers bräuchte ein freies Nachbarfeld und wird mit den Städten in Phase 3 neu betrachtet.
- Technische Grenze nur für berechnete Gefechte: Kommt die Gefechts-KI zu keinem Ende, bricht die Berechnung nach einer festen Schrittzahl ab und wertet das als Rückzug des Angreifers. Ein Test stellt sicher, dass das bei normalen Aufstellungen nie eintritt.

## Folgen

- `src/sim/combat/` enthält das Gefecht als reine Simulation (ADR 0010). `src/view/battle/` zeigt es an und gibt Befehle hinein. Die Ansicht ändert den `GameState` nicht.
- Neue InputMap-Aktionen sind nicht nötig: `select` und `pause` gibt es schon. Die Trupp-Knöpfe sind normale UI-Elemente.
- Das Go/No-Go beurteilt Philipp auf dem Handy. Bei No-Go wird zuerst Option B überarbeitet, die Simulation bleibt.
- Diese Entscheidung gilt für den Prototyp mit drei Truppenarten. Fernwaffen von außerhalb des Feldes (Konzept-Entscheidung 4) kommen in Phase 4.
