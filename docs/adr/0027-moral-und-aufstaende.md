# ADR 0027 – Moral der Städte und Aufstände

- **Status:** Angenommen
- **Datum:** 2026-11-30
- **Entschieden von:** Philipp (2026-11-30)

## Kontext

Das Konzept gibt jeder Stadt eine Moral, die zeigt, ob die Bevölkerung den stationierten Truppen
zugeneigt ist. Sie bestimmt, wie viele Truppen man braucht, um die Stadt zu halten:

- **Niedrige Moral:** Gefahr von Aufständen, man braucht mehr Truppen in der Stadt.
- **Sehr hohe Moral:** Man kann praktisch alle Truppen abziehen.

Offen sind die Konzeptpunkte 13 (wodurch die Moral steigt oder sinkt) und 15 (was bei einem
Aufstand passiert). Sie blockieren Phase 4 laut Roadmap.

Heute haben Städte eine Bevölkerung, die Gold bringt. Dazu kommen Verbesserungen wie Markt,
Kornspeicher, Kaserne und Stadtmauer, und eine Miliz, die leere Städte verteidigt (ADR 0018).

Fragen, die das Konzept schon beantwortet, stehen trotzdem hier, mit dem Vermerk **(schon
entschieden, bitte bestätigen)**. Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Wie wird Moral geführt?

1. **Ein fester Wert** aus den Faktoren, jede Runde neu berechnet.
2. **Ein Zielwert aus den Faktoren, dem die Moral langsam folgt:** höchstens 5 Punkte je Runde.
   Eine eroberte Stadt beruhigt sich so mit der Zeit, und ein kurzer Engpass bringt nicht sofort
   einen Aufstand.

**Empfehlung: Option 2,** auf einer Skala von 0 bis 100. Das ist für den Spieler nachvollziehbar
(„die Moral steigt“) und lässt Zeit zu reagieren.

### B. Wodurch steigt oder sinkt die Moral? (Konzeptpunkt 13)

Vorschlag: wenige, sichtbare Faktoren. Der Zielwert ist ihre Summe, ausgehend von 60:

| Faktor | Wirkung (Startwert) | Warum |
| --- | --- | --- |
| Erobert | −30, sinkt um 3 je Runde auf 0 | Die Bevölkerung muss sich an den neuen Herrn gewöhnen. |
| Hauptstadt | +15 | Das Herz des Landes. |
| Versorgung | +10 mit Kornspeicher, +10 mit Markt | „Lebensverhältnisse“ aus dem Konzept, über vorhandene Verbesserungen. |
| Hunger | −20, solange der Nahrungsvorrat des Spielers bei 0 liegt | Not trifft alle Städte. |
| Krieg vor den Toren | −10, solange eine feindliche Armee im Gebiet steht | Angst vor Belagerung. |
| Entfernung | −2 je 5 Felder zur eigenen Hauptstadt, höchstens −15 | Ferne Provinzen sind schwerer zu halten; Grund für Mehrstädte-Strategien. |
| Neue Verbesserung | Theater: +15, über den Baum | Ein eigener Hebel für Moral, statt nur Truppen. |

**Empfehlung: diese sieben Faktoren.** Mehr würde ich nicht nehmen, damit der Spieler die Moral
versteht. Das Theater kommt als neue Verbesserung dazu; ohne es bliebe nur der Weg über Truppen.

### C. Wie viele Truppen braucht eine Stadt? (schon entschieden, bitte bestätigen)

Die Moral bestimmt die nötige Besatzung:

| Moral | Nötige Truppen in der Stadt |
| --- | --- |
| 70 bis 100 | keine |
| 50 bis 69 | 1 |
| 30 bis 49 | 2 |
| 0 bis 29 | 3 |

Steht weniger in der Stadt als nötig, herrscht **Unruhe.** Jede fehlende Truppe senkt die Moral um
weitere 5 je Runde, auch über den Zielwert hinaus.

**Empfehlung: so.** Gezählt werden die Truppen der Armee, die auf dem Stadtfeld steht. Wer
abzieht, um anzugreifen, riskiert Unruhe.

### D. Was bewirkt niedrige Moral noch?

1. **Nur Aufstände.**
2. **Dazu weniger Gold:** Unter 30 zahlt jeder Einwohner nur halb.

**Empfehlung: Option 2.** So spürt man niedrige Moral schon vor dem Aufstand und hat einen Grund,
sie zu heben, auch wenn genug Truppen da sind.

### E. Wann kommt es zum Aufstand?

Ein Aufstand bricht aus, wenn die Moral auf 0 sinkt. Eine Runde vorher, ab Moral 10 bei Unruhe,
warnt eine Meldung: „Aufstand in Stadt X droht.“

**Empfehlung: so.** Kein Zufall: Der Spieler soll es kommen sehen und reagieren können.

### F. Was passiert bei einem Aufstand? (Konzeptpunkt 15)

1. **Die Stadt wird sofort neutral.** Truppen darin werden vertrieben, auf das nächste freie
   eigene Feld.
2. **Aufständische greifen an:** Auf der Stadt entsteht eine Armee der Aufständischen. Sie hat
   Miliz-Truppen, so viele wie die Stadt Stufen hat, höchstens vier, und kämpft gegen die
   Besatzung, berechnet oder selbst gespielt wie jedes Gefecht.
   - **Gewinnt die Besatzung,** steigt die Moral auf 30.
   - **Gewinnen die Aufständischen,** wird die Stadt neutral, mit ihren Bauten.
3. **Die Stadt fällt an den früheren Besitzer,** wenn es den noch gibt, sonst wird sie neutral.

**Empfehlung: Option 2.** Truppen in der Stadt nützen etwas, und der Aufstand ist ein Ereignis
statt eines stillen Verlusts. Die Stadt wird neutral statt feindlich: Einem Bot eine Stadt zu
schenken, wäre für den Menschen frustrierend und für den Bot ein Zufallsgewinn.

### G. Haben neutrale Städte Moral?

1. **Nein.** Moral gilt nur für Städte von Spielern.
2. **Ja,** und sie treibt die Einnahme.

**Empfehlung: Option 1.** Neutrale Städte verteidigt wie bisher die Miliz.

### H. Bedienung

- Die Stadt-Leiste zeigt die Moral als Zahl mit Pfeil (steigt, fällt) und die nötige Besatzung.
- Ein Antippen zeigt die Faktoren als Liste mit ihren Werten.
- Auf der Karte trägt eine Stadt mit Unruhe ein Warnzeichen.

**Empfehlung: so.**

## Entscheidung

Philipp hat am 2026-11-30 alle Empfehlungen angenommen. Die Fragen oben zeigen den Vorschlag, es
gilt diese Tabelle.

| Frage | Entscheidung |
| --- | --- |
| A. Führung | Option 2: Moral von 0 bis 100 folgt einem Zielwert, höchstens 5 Punkte je Runde. |
| B. Faktoren | Die sieben Faktoren der Tabelle, ausgehend von 60, mit dem Theater als neuer Verbesserung. |
| C. Besatzung | Ab 70 keine Truppe, darunter 1, 2 oder 3; jede fehlende Truppe senkt die Moral um 5 je Runde. |
| D. Weitere Folgen | Option 2: Unter 30 zahlen die Einwohner nur halb so viel Gold. |
| E. Auslöser | Aufstand bei Moral 0, eine Runde vorher eine Warnung. Kein Zufall. |
| F. Aufstand | Option 2: Aufständische (Miliz) kämpfen gegen die Besatzung; verliert sie, wird die Stadt neutral. |
| G. Neutrale Städte | Option 1: keine Moral. |
| H. Bedienung | Moral mit Pfeil und nötiger Besatzung in der Stadt-Leiste, Faktoren auf Antippen, Warnzeichen auf der Karte. |

## Folgen

- **Stadtdaten:** Eine Stadt bekommt `morale` (int) und die Runde, in der sie erobert wurde.
  Beides steht im Spielstand.
- **Rundenwechsel:** Zu Beginn des Zugs eines Spielers wird die Moral seiner Städte
  fortgeschrieben, bevor das Einkommen kommt.
- **Daten:** Faktoren und Grenzen in `data/rules/morale_rules.tres`, das Theater als neue
  Verbesserung und Technologie in `data/`.
- **Gefecht:** Der Aufstand ist ein normales Gefecht. Die Aufständischen sind eine Armee
  „niemandes“ wie die Miliz.
- **Bot v2** hält die Moral seiner Städte, ab Phase 4.2 (ADR 0029).
