# ADR 0020 – Produktion von Truppen und Zusammenstellen von Armeen

- **Status:** Angenommen
- **Datum:** 2026-11-18
- **Entschieden von:** Philipp

## Kontext

Philipp hat festgelegt: Eine Stadt produziert jeweils eine Truppe einer Truppenart (ein
Bataillon). Armeen stellt der Spieler selbst zusammen, indem er Truppen zusammenlegt. Das
Konzept verlangt Ausbildungszeiten: einfache Truppen eine Runde, aufwendige länger. Heute gilt:
eine Armee je Feld, höchstens vier Truppen je Armee.

Fragen, die du schon beantwortet hast, stehen trotzdem hier, mit dem Vermerk **(schon entschieden, bitte bestätigen)**. Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Was produziert eine Stadt? (schon entschieden, bitte bestätigen)

1. **Jeweils eine Truppe einer Truppenart.** Nur Infanterie, nur Kavallerie oder nur Artillerie.
2. **Ganze gemischte Armeen** auf einmal.

**Empfehlung: Option 1.**


### B. Wie viele Aufträge hat eine Stadt?

1. **Einen.** Ist die Truppe fertig, wählt der Spieler den nächsten Auftrag.
2. **Eine Warteschlange** mit mehreren Aufträgen.
3. **Einen, mit „wiederholen“:** Die Stadt bildet dieselbe Truppe immer wieder aus, bis man es ändert.

**Empfehlung: Option 3.** Wenig Tippen auf dem Handy, und der Bot braucht es ohnehin.

### C. Wann wird bezahlt?

1. **Beim Auftrag, in voller Höhe.** Abbrechen gibt die Rohstoffe zurück.
2. **Verteilt über die Runden** der Ausbildung.

**Empfehlung: Option 1.**


### D. Wie lange dauert die Ausbildung? (schon entschieden, bitte bestätigen)

1. **Alles eine Runde.**
2. **Je Truppenart verschieden:** Infanterie 1 Runde, Kavallerie 2, Artillerie 3.
3. **Wie 2, aber eine höhere Ausbaustufe der Stadt verkürzt die Zeit.**

**Empfehlung: Option 2.**


### E. Wo erscheint die fertige Truppe?

1. **Auf dem Stadtfeld.** Steht dort schon eine eigene Armee mit freiem Platz, schließt sie sich an. Ist die Armee voll, wartet die Truppe in der Stadt, bis Platz ist; die Stadt kann solange nichts Neues ausbilden.
2. **Auf einem freien Nachbarfeld** als eigene Armee.

**Empfehlung: Option 1.**


### F. Wie legt man Armeen zusammen?

1. **Eine Armee zieht auf das Feld einer eigenen Armee.** Passen alle Truppen hinein, werden sie eine Armee. Passen sie nicht, ist der Zug nicht erlaubt.
2. **Wie 1, aber bei zu vielen Truppen öffnet sich ein Dialog,** in dem man wählt, welche Truppen wechseln.
3. **Nur in Städten.**

**Empfehlung: Option 2.** Ohne den Dialog lässt sich eine volle Armee nie umstellen.

### G. Wie teilt man eine Armee auf?

1. **Gar nicht.**
2. **Über einen Dialog:** Armee wählen, „Aufteilen“, Truppen ankreuzen, Zielfeld antippen. Die gewählten Truppen ziehen als neue Armee dorthin.
3. **Jede Truppe einzeln ziehen:** Man wählt in der Armee eine Truppe und bewegt nur sie.

**Empfehlung: Option 2.**


### H. Wie viele Truppen hat eine Armee höchstens? (schon entschieden, bitte bestätigen)

1. **Vier, fest.**
2. **Vier am Anfang, mehr durch Forschung** (Konzept-Entscheidung 9), zum Beispiel sechs und acht.

**Empfehlung: Option 2.** Die Roadmap hat das für Phase 4 vorgesehen; ich würde es mit dem Entwicklungsbaum gleich mitnehmen.

### I. Welche Truppen kann man am Anfang ausbilden? (schon entschieden, bitte bestätigen)

1. **Alle drei.**
2. **Nur Infanterie.** Kavallerie und Artillerie schaltet der Entwicklungsbaum frei, ebenso Gebirgsinfanterie.
3. **Infanterie und Kavallerie,** Artillerie über den Baum.

**Empfehlung: Option 2.** Dann hat der Baum von Anfang an spürbare Ziele.

### J. Ist Kavallerie auf der Weltkarte schneller?

1. **Nein,** alle haben 4 Bewegungspunkte wie heute.
2. **Ja:** Kavallerie 6, Infanterie 4, Artillerie 3. Eine Armee ist so schnell wie ihre langsamste Truppe; reine Kavallerie-Armeen sind also schnelle Vorhuten.

**Empfehlung: Option 2.** Das gibt dem Zusammenstellen von Armeen einen Sinn auf der Karte.

### K. Kann man Truppen auflösen?

1. **Nein.**
2. **Ja, ohne Erstattung.**
3. **Ja, mit halber Erstattung in einer eigenen Stadt.**

**Empfehlung: Option 2.** Selten gebraucht, aber ohne sie kann eine volle Stadt blockieren.

### L. Was kostet eine Truppe?

1. **Nur Gold.**
2. **Je Truppenart eine eigene Mischung:** Infanterie Nahrung und Gold, Kavallerie mehr Nahrung, Artillerie Eisen und Holz.

**Empfehlung: Option 2.** Sonst wären drei der vier Rohstoffe für das Heer bedeutungslos.

## Entscheidung

Philipp hat am 2026-11-18 entschieden. Wo er von der Empfehlung abweicht, steht es dabei. Die Fragen oben zeigen den Stand des Vorschlags, es gilt diese Tabelle.

| Frage | Entscheidung |
| --- | --- |
| A. Was eine Stadt produziert | Option 1: jeweils eine Truppe einer Truppenart, über eine oder mehrere Runden. |
| B. Aufträge | Option 3: ein Auftrag, mit „wiederholen“. |
| C. Bezahlung | Option 1: beim Auftrag, in voller Höhe. |
| D. Ausbildungszeit | Option 2: je Truppenart verschieden (Infanterie 1, Kavallerie 2, Artillerie 3 Runden). |
| E. Erscheinen | Option 1: auf dem Stadtfeld. |
| F. Zusammenlegen | Option 2: Zug auf das Feld einer eigenen Armee, bei zu vielen Truppen ein Dialog. |
| G. Aufteilen | Option 2: über einen Dialog. **Zusatz:** Nur Armeen werden geteilt. Die produzierte Truppe ist die kleinste Einheit und lässt sich nicht weiter teilen. |
| H. Größe einer Armee | Option 2: vier am Anfang, mehr durch Forschung. |
| I. Am Anfang verfügbar | Option 2: nur Infanterie. |
| J. Tempo auf der Karte | Option 2: Kavallerie 6, Infanterie 4, Artillerie 3. Eine Armee ist so schnell wie ihre langsamste Truppe. |
| K. Auflösen | Option 2: ja, ohne Erstattung. **Zusatz:** Eine Erstattung kann später eine Technologie bringen. |
| L. Kosten | Option 2: je Truppenart eine eigene Mischung. |

Der zweite Satz von C („Abbrechen gibt die Rohstoffe zurück“) war in der Zusammenfassung nicht eigens genannt. Er gilt als Startannahme.

## Folgen

- Neue Commands: Ausbildung beginnen und abbrechen, Armeen zusammenlegen, Truppen umstellen, Armee aufteilen, Truppe auflösen. Bots nutzen dieselben.
- Kosten, Ausbildungszeit und Freischaltung stehen bei der Truppenart in `data/units/`.
- Gefecht, Auto-Resolve und Leiste kommen schon mit jeder Zusammensetzung zurecht (geprüft in Phase 2).
- Auf der Weltkarte: Stadt-Dialog mit Auftrag, Dialog zum Umstellen und Aufteilen.
