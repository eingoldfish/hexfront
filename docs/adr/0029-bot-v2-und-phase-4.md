# ADR 0029 – Reihenfolge und Abnahme von Phase 4, Bot v2 in Phase 4.2

- **Status:** Angenommen
- **Datum:** 2026-11-30
- **Entschieden von:** Philipp (2026-11-30)

## Kontext

**Philipp hat am 30.11. entschieden:** Die Verbesserung der Bots kommt erst in **Phase 4.2.** Phase
4.1 baut die Mechaniken: Fernwaffen, Moral und Aufstände, Diplomatie. Die Fragen A bis E zum Bot
unten sind deshalb vorerst nur ein Ausblick und werden erst für Phase 4.2 entschieden. Für Phase
4.1 braucht es nur ein einfaches Übergangsverhalten (Frage H).

Laut Roadmap nutzt Bot v2 Diplomatie, Moral und Fernwaffen. Die Abnahme von Phase 4 lautet:
„Bots schließen nachvollziehbare Bündnisse und halten Moral in ihren Städten.“

Der heutige Bot folgt festen Regeln nach Rang, die als Daten vorliegen. Er wägt Angriffe mit
Probe-Gefechten ab, hat eine Neigung (Eroberer, Baumeister, Forscher) und fährt seit dem 30.11.
auch zur See (ADR 0024). Er benutzt nur Commands und sieht nur, was sein Spieler sieht.

Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Wie entscheidet der Bot über Krieg und Frieden? (Phase 4.2)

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

### B. Wie antwortet der Bot auf Angebote? (Phase 4.2)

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

### C. Wie oft verhandelt der Bot? (Phase 4.2)

1. **In jedem Zug.**
2. **Höchstens ein Angebot je Spieler alle 5 Runden,** und ein abgelehntes Angebot erst nach
   10 Runden wieder.

**Empfehlung: Option 2.** Sonst wird der Mensch mit Dialogen überschüttet.

### D. Moral (Phase 4.2)

- **Besatzung:** Der Bot hält in jeder Stadt die nötige Besatzung. Bei Unruhe schickt er die
  nächste Armee ohne Aufgabe hin, bevor er angreift.
- **Ausbau:** Bei Moral unter 50 wählt er Verbesserungen, die Moral bringen (Theater,
  Kornspeicher, Markt), vor den anderen.
- **Eroberungen:** Er erobert eine Stadt nur, wenn er danach die nötige Besatzung stellen kann.

**Empfehlung: so.**

### E. Fernwaffen (Phase 4.2)

- Eine Armee mit Artillerie, die nichts angreift, beschießt das lohnendste Ziel in Reichweite:
  die feindliche Armee, die am meisten Figuren verliert.
- Vor einem eigenen Angriff beschießt er das Ziel zuerst, falls möglich.
- Im Gefecht ruft er die Unterstützung zu Beginn ab (ADR 0028, H).

**Empfehlung: so.**

### F. Reihenfolge der Umsetzung

**Phase 4.1, die Mechaniken:**

1. **Fernwaffen** (ADR 0028): klein und für sich, baut auf Gefecht und Auto-Resolve auf.
2. **Moral und Aufstände** (ADR 0027): betrifft Städte und Rundenwechsel.
3. **Diplomatie** (ADR 0026): das größte Stück, ändert Angriff, Zugwahl und Sieg.
4. **Abnahme von Phase 4.1.**

**Phase 4.2, Bot v2:** Der Bot lernt Fernwaffen, Moral und Diplomatie (Fragen A bis E), danach
kommt die Abnahme von Phase 4.

Jeder Schritt ist eine eigene PR mit Tests, nacheinander, nicht gestapelt.

**Empfehlung: so.** Diplomatie zuletzt, weil sie am meisten bestehende Regeln berührt und die
anderen Teile dann schon da sind.

### G. Abnahme

**Phase 4.1:**

- **Partie auf dem Handy** auf einer mittleren Karte gegen drei Bots:
  - Beschuss auf der Karte und im Gefecht funktioniert.
  - Eine eroberte Stadt lässt sich halten oder geht nachvollziehbar durch einen Aufstand
    verloren.
  - Krieg, Frieden, Bündnis, Durchmarsch und Handel lassen sich mit dem Übergangsverhalten aus
    Frage H durchspielen.
- **100 Bot-Partien ohne Problem.**

**Phase 4.2,** wie in der Roadmap:

- Bots schließen nachvollziehbare Bündnisse und halten Moral in ihren Städten.
- **100 Bot-Partien** mit Auswertung:
  - wie viele Bündnisse geschlossen und gebrochen werden,
  - wie viele Aufstände es gibt,
  - wie viele Städte der Bots unter Unruhe stehen. Ziel: im Mittel unter 10 %.

**Empfehlung: so.**

### H. Übergangsverhalten der Bots in Phase 4.1

Bis Phase 4.2 brauchen die Bots nur so viel Verhalten, dass Partien weiterlaufen und die neuen
Regeln testbar sind:

- **Diplomatie:** Bots erklären bei Kontakt den Krieg. Das ist das heutige „alle gegen alle“.
  Angebote lehnen sie ab, und sie machen selbst keine.
- **Zum Testen** gibt es im Debug-Menü den Schalter „Bots nehmen Angebote an“. Damit lassen sich
  Frieden, Bündnis, Durchmarsch und Handel auf dem Handy ausprobieren.
- **Moral:** Bots beachten sie noch nicht. Ihre eroberten Städte können also Aufstände haben.
- **Fernwaffen:** Bots beschießen nichts und rufen keine Unterstützung ab.

**Empfehlung: so.** Das ist wenig Arbeit, verändert die Bot-Partien kaum und lässt den Bot v2
in Phase 4.2 auf fertigen Regeln aufbauen.

## Entscheidung

Philipp hat am 2026-11-30 entschieden. Die Fragen oben zeigen den Vorschlag, es gilt diese Tabelle.

| Frage | Entscheidung |
| --- | --- |
| A bis E. Bot v2 | Kommt in Phase 4.2. Die Vorschläge oben sind bis dahin ein Ausblick und werden dann entschieden. |
| F. Reihenfolge | Phase 4.1: Fernwaffen, Moral und Aufstände, Diplomatie. Phase 4.2: Bot v2. Jeder Schritt eine eigene PR, nicht gestapelt. |
| G. Abnahme | Wie vorgeschlagen, getrennt für 4.1 und 4.2. |
| H. Übergang in 4.1 | Bots erklären bei Kontakt den Krieg und lehnen Angebote ab; Debug-Schalter „Bots nehmen Angebote an“; Moral und Beschuss beachten sie noch nicht. |

## Folgen

- **Code:** Die Regeln der Diplomatie kommen in Phase 4.2 in eine eigene Klasse neben
  `StrategyBot`, wie die Seefahrt (`BotSeafaring`). Eine Gott-Klasse soll daraus nicht werden.
- **Daten:** Schwellen je Neigung und Schwierigkeit in `data/rules/bot_rules.tres`.
- **Bot-Werkzeug:** `tests/tools/bot_matches.gd` zählt Bündnisse, Kriege, Aufstände und Unruhe.
