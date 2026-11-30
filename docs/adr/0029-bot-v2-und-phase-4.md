# ADR 0029 – Bot v2, Reihenfolge und Abnahme von Phase 4

- **Status:** Vorgeschlagen
- **Datum:** 2026-11-30

## Kontext

Laut Roadmap nutzt Bot v2 Diplomatie, Moral und Fernwaffen. Die Abnahme von Phase 4 lautet:
„Bots schließen nachvollziehbare Bündnisse und halten Moral in ihren Städten.“

Der heutige Bot folgt festen Regeln nach Rang, die als Daten vorliegen. Er wägt Angriffe mit
Probe-Gefechten ab, hat eine Neigung (Eroberer, Baumeister, Forscher) und fährt seit dem 30.11.
auch zur See (ADR 0024). Er benutzt nur Commands und sieht nur, was sein Spieler sieht.

Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Wie entscheidet der Bot über Krieg und Frieden?

Vorschlag: eine **Bedrohung** je anderem Spieler, aus dem, was der Bot weiß:

- seine sichtbare Stärke im Verhältnis zur eigenen (Truppen, Städte),
- die Nähe zu den eigenen Städten,
- ob dieser Spieler gerade mit jemandem Krieg führt, mit dem auch der Bot im Krieg ist.

Daraus folgen Regeln nach Rang, wie heute:

1. **Frieden anbieten,** wenn er einen Krieg verliert (Probe-Gefechte gegen die Armeen in seinem
   Gebiet gehen meist verloren) oder an zwei Fronten kämpft.
2. **Bündnis anbieten** einem Spieler, der gegen denselben Feind kämpft und nicht stärker als er
   selbst ist.
3. **Krieg erklären** einem Nachbarn, dessen Städte er voraussichtlich einnimmt, wenn er an keiner
   anderen Front kämpft. Ein Eroberer tut das früher, ein Baumeister später.
4. **Durchmarsch anbieten,** wenn er zu einem Ziel nur durch fremdes Gebiet kommt.

**Empfehlung: so.** Die Schwellen sind Daten je Neigung und Schwierigkeit.

### B. Wie antwortet der Bot auf Angebote?

- **Frieden:** Er nimmt an, wenn er den Krieg nicht gewinnt oder an einer anderen Front gebraucht
  wird.
- **Bündnis:** Er nimmt an, wenn beide denselben Feind haben oder der Anbieter ihm nicht
  gefährlich ist. Den stärksten Spieler der Partie nimmt er nicht auf.
- **Durchmarsch:** Er nimmt an, wenn er mit dem Anbieter im Frieden ist und dieser ihn nicht
  bedroht.
- **Handel:** Er nimmt an, wenn der Tausch nach seinen Preisen nicht schlechter ist. Seine Preise
  sind Daten, er bewertet etwa knappe Rohstoffe höher.

Jede Antwort hat einen **Grund als kurzen Text,** den der Mensch sieht. Das ist das
„nachvollziehbar“ der Abnahme.

**Empfehlung: so.**

### C. Wie oft verhandelt der Bot?

1. **In jedem Zug.**
2. **Höchstens ein Angebot je Spieler alle 5 Runden,** und ein abgelehntes Angebot erst nach
   10 Runden wieder.

**Empfehlung: Option 2.** Sonst wird der Mensch mit Dialogen überschüttet.

### D. Moral

- **Besatzung:** Der Bot hält in jeder Stadt die nötige Besatzung. Bei Unruhe schickt er die
  nächste Armee ohne Aufgabe hin, bevor er angreift.
- **Ausbau:** Bei Moral unter 50 wählt er Verbesserungen, die Moral bringen (Theater,
  Kornspeicher, Markt), vor den anderen.
- **Eroberungen:** Er erobert eine Stadt nur, wenn er danach die nötige Besatzung stellen kann.

**Empfehlung: so.**

### E. Fernwaffen

- Eine Armee mit Artillerie, die nichts angreift, beschießt das lohnendste Ziel in Reichweite:
  die feindliche Armee, die am meisten Figuren verliert.
- Vor einem eigenen Angriff beschießt er das Ziel zuerst, falls möglich.
- Im Gefecht ruft er die Unterstützung zu Beginn ab (ADR 0028, H).

**Empfehlung: so.**

### F. Reihenfolge der Umsetzung

1. **Fernwaffen** (ADR 0028): klein und für sich, baut auf Gefecht und Auto-Resolve auf.
2. **Moral und Aufstände** (ADR 0027): betrifft Städte und Rundenwechsel.
3. **Diplomatie** (ADR 0026): das größte Stück, ändert Angriff, Zugwahl und Sieg.
4. **Bot v2** (diese ADR): jeweils mit dem Teil, den er braucht. Der Bot lernt Fernwaffen mit
   Schritt 1, Moral mit Schritt 2 und Diplomatie mit Schritt 3.
5. **Abnahme.**

Jeder Schritt ist eine eigene PR mit Tests, nacheinander, nicht gestapelt.

**Empfehlung: so.** Diplomatie zuletzt, weil sie am meisten bestehende Regeln berührt und die
anderen Teile dann schon da sind.

### G. Abnahme von Phase 4

- **Partie auf dem Handy:** auf einer mittleren Karte gegen drei Bots.
  - Mindestens ein Bündnisangebot oder eine Kriegserklärung mit Grund kommt vor.
  - Eine eroberte Stadt lässt sich halten oder verliert man nachvollziehbar durch einen
    Aufstand.
  - Beschuss auf der Karte und im Gefecht funktioniert.
- **100 Bot-Partien ohne Problem.** Dazu eine Auswertung:
  - wie viele Bündnisse geschlossen und gebrochen werden,
  - wie viele Aufstände es gibt,
  - wie viele Städte der Bots unter Unruhe stehen. Ziel: im Mittel unter 10 %.

**Empfehlung: so.**

## Folgen

- **Code:** Die Regeln der Diplomatie kommen in eine eigene Klasse neben `StrategyBot`, wie die
  Seefahrt (`BotSeafaring`). Eine Gott-Klasse soll daraus nicht werden.
- **Daten:** Schwellen je Neigung und Schwierigkeit in `data/rules/bot_rules.tres`.
- **Bot-Werkzeug:** `tests/tools/bot_matches.gd` zählt Bündnisse, Kriege, Aufstände und Unruhe.
