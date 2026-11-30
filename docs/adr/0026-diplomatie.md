# ADR 0026 – Diplomatie: Krieg, Frieden, Bündnis, Durchmarsch und Handel

- **Status:** Angenommen
- **Datum:** 2026-11-30
- **Entschieden von:** Philipp (2026-11-30)

## Kontext

Bis jetzt sind alle Spieler miteinander im Krieg (ADR 0024, Frage E). Das Konzept verlangt ein
Politiksystem, das aus Diplomatie mit den Bots besteht. Es soll tiefer sein als bei Polytopia,
aber nicht zur Verwaltung werden:

- bilateral Bündnis, Krieg, Frieden, Handel und Durchmarschrecht,
- dazu Bündnisse mit mehreren Partnern,
- Handel nur zwischen Verbündeten, nur mit Rohstoffen und sehr einfach (Konzept, Punkte 6 und 11).

Offen ist seit Phase 3 auch, wie Bündnisse und Sieg zusammenpassen (Spielmechanik, Abschnitt 13).

Fragen, die das Konzept schon beantwortet, stehen trotzdem hier, mit dem Vermerk **(schon
entschieden, bitte bestätigen)**. Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Welche Beziehungen gibt es? (schon entschieden, bitte bestätigen)

Zwischen zwei Spielern gilt immer genau ein Zustand: **Krieg, Frieden oder Bündnis.** Ein
Durchmarschrecht kommt als eigene Vereinbarung dazu. Staatsformen oder Gesetze gibt es nicht.

**Empfehlung: so übernehmen.**

### B. Womit beginnt eine Partie?

1. **Krieg mit allen,** wie heute. Frieden muss man aushandeln.
2. **Kein Kontakt, dann Frieden:** Wer sich zum ersten Mal begegnet (eine Armee oder Stadt des
   anderen gesehen), ist im Frieden. Krieg muss man erklären.
3. **Kein Kontakt, dann Krieg.**

**Empfehlung: Option 2.** So zählt Diplomatie von Anfang an: Ein Angriff ist eine Entscheidung,
und die Bots können zeigen, warum sie Krieg erklären. Vor dem ersten Kontakt gibt es keine
Diplomatie mit diesem Spieler.

### C. Was gilt im Frieden?

1. **Nur: keine Angriffe.** Armeen dürfen überall hin.
2. **Keine Angriffe und Grenzen:** Ohne Durchmarschrecht darf man das Gebiet fremder Städte nicht
   betreten. Wer bei Friedensschluss dort steht, muss es im nächsten Zug verlassen. Schiffe
   dürfen fremde Gewässer befahren.

**Empfehlung: Option 2.** Sonst ist das Durchmarschrecht wertlos, und Frieden fühlt sich nicht an
wie Frieden.

**Hinweis von Philipp (30.11.):** Später soll es Späher geben, die schwer zu entdecken sind und
fremdes Gebiet damit wahrscheinlich auch unentdeckt betreten können. Die Grenzregel wird deshalb
als Eigenschaft der Truppenart gebaut, nicht als feste Regel für alle: Eine Truppenart kann später
in den Daten erlaubt bekommen, Grenzen zu übertreten. Wie das Entdecken funktioniert, wird mit
den Spähern entschieden.

### D. Wie kommt man in den Krieg und wieder heraus?

- **Krieg erklären:** jederzeit, einseitig, wirkt sofort. Im eigenen Zug, vor dem Angriff.
- **Frieden schließen:** als Angebot, der andere nimmt an oder lehnt ab.
- **Schutzfrist:** Nach einem Friedensschluss kann man frühestens nach 10 Runden wieder Krieg
  erklären. Das verhindert Frieden für eine Runde, nur um umzustellen.
- **Bruch eines Bündnisses:** Wer einem Verbündeten den Krieg erklärt, muss zuerst das Bündnis
  kündigen. Dann gilt Frieden mit derselben Schutzfrist.

**Empfehlung: so.** Ein Ansehen-Wert, der Vertragsbruch bestraft, wäre die nächste Stufe. Ich
würde ihn weglassen, solange die Schutzfrist reicht.

### E. Was bringt ein Bündnis?

1. **Nur Freundschaft:** Frieden, Durchmarsch und Handel.
2. **Dazu ein gemeinsamer Krieg:** Erklärt jemand einem Mitglied den Krieg, ist er mit allen
   Mitgliedern im Krieg (Verteidigungsbündnis). Ein Mitglied, das selbst angreift, zieht die
   anderen nicht mit.
3. **Dazu geteilte Sicht:** Verbündete sehen, was die anderen sehen.

**Empfehlung: Option 2 und 3 zusammen.** Ein Bündnis soll im Krieg etwas bedeuten. Geteilte Sicht
ist einfach zu bauen und macht Bündnisse spürbar. Durchmarsch ist im Bündnis eingeschlossen.

### F. Bündnisse mit mehreren Partnern (schon entschieden, bitte bestätigen)

Ein Bündnis ist eine Gruppe. Ein neues Mitglied braucht die Zustimmung aller Mitglieder. Jeder
kann austreten. Ein Spieler ist höchstens in einem Bündnis. Zwischen Mitgliedern gilt alles aus E.

**Empfehlung: so.** Bilaterale Bündnisse sind der Fall mit zwei Mitgliedern.

### G. Durchmarschrecht

1. **Gegenseitig:** Beide dürfen durch das Gebiet des anderen. Es wird angeboten und angenommen
   wie ein Frieden.
2. **Einseitig:** Einer gewährt es dem anderen, auch gegen Rohstoffe.

**Empfehlung: Option 1.** Einfacher zu verstehen; einseitig kann später kommen. Es endet mit
einem Krieg oder auf Kündigung. Wer dann im fremden Gebiet steht, muss es im nächsten Zug verlassen.

### H. Handel (schon entschieden, bitte bestätigen)

Nur zwischen Verbündeten, nur Rohstoffe. Vorschlag für „sehr einfach“:

- Ein Angebot ist ein einmaliger Tausch: „ich gebe 5 Holz, du gibst 3 Eisen“. Eine Seite darf
  auch leer sein, das ist ein Geschenk.
- Der andere nimmt an oder lehnt ab. Keine laufenden Lieferungen je Runde.
- Ein Bot nimmt an, wenn der Tausch für ihn nach seinen Preisen nicht schlechter ist.

**Empfehlung: so.** Laufende Lieferungen kann man später ergänzen.

### I. Bündnis und Sieg (offen seit Phase 3)

1. **Gemeinsamer Sieg:** Die Partie endet mit einem Sieg aller Mitglieder, wenn das Bündnis
   zusammen erfüllt, was der Spielmodus verlangt. Im klassischen Modus halten sie zusammen alle
   Hauptstädte außerhalb des Bündnisses, in der Dominanz alle Städte von Spielern außerhalb.
2. **Nur einer gewinnt:** Am Ende muss man auch die Verbündeten besiegen.

**Empfehlung: Option 1.** Sonst lohnen sich Bündnisse am Ende nicht, und jedes Bündnis endet in
einem Verrat. Wer allein gewinnen will, kann vorher austreten.

### J. Bedienung

- **Diplomatie-Leiste:** Über das Menü-Symbol, mit einer Zeile je bekanntem Spieler. Sie zeigt den
  Zustand und, falls vorhanden, Durchmarsch und Bündnis. Dazu gibt es Knöpfe für „Krieg
  erklären“, „Frieden anbieten“, „Bündnis anbieten“, „Durchmarsch anbieten“ und „Handeln“.
- **Antworten der Bots:** Ein Bot antwortet sofort mit Ja oder Nein und einem kurzen Grund.
  Beispiel: „Bot B lehnt ab: Ihr seid ihm zu stark.“
- **Angebote der Bots** erscheinen zu Beginn des eigenen Zugs als Dialog mit Annehmen und Ablehnen.
- **Auf der Karte:** Die Grenze ist in der Farbe des Besitzers, Verbündete mit einem Zeichen.
  Gebiet, das man nicht betreten darf, ist bei der Zugwahl gesperrt.

**Empfehlung: so.** Kein eigener Bildschirm mit Verhandlungen, nur Angebote und Antworten.

## Entscheidung

Philipp hat am 2026-11-30 alle Empfehlungen angenommen. Die Fragen oben zeigen den Vorschlag, es
gilt diese Tabelle.

| Frage | Entscheidung |
| --- | --- |
| A. Beziehungen | Krieg, Frieden oder Bündnis, dazu Durchmarschrecht als eigene Vereinbarung. |
| B. Beginn | Option 2: Vor dem ersten Kontakt keine Diplomatie, danach Frieden. Krieg muss man erklären. |
| C. Frieden | Option 2: keine Angriffe, fremdes Gebiet nur mit Durchmarschrecht. Die Grenzregel ist eine Eigenschaft der Truppenart, damit später schwer entdeckbare Späher sie übertreten können. |
| D. Krieg und Frieden | Krieg erklären jederzeit und sofort, Frieden als Angebot, 10 Runden Schutzfrist, ein Bündnis vor dem Krieg kündigen. Kein Ansehen-Wert. |
| E. Bündnis | Option 2 und 3: Verteidigungsbündnis und geteilte Sicht, Durchmarsch eingeschlossen. |
| F. Mehrere Partner | Ein Bündnis ist eine Gruppe; Aufnahme mit Zustimmung aller, Austritt jederzeit, ein Bündnis je Spieler. |
| G. Durchmarsch | Option 1: gegenseitig, endet mit Krieg oder Kündigung. |
| H. Handel | Einmaliger Tausch von Rohstoffen unter Verbündeten, auch als Geschenk. |
| I. Sieg | Option 1: gemeinsamer Sieg des Bündnisses. |
| J. Bedienung | Diplomatie-Leiste über das Menü, Angebote und Antworten mit Grund, Angebote der Bots als Dialog zu Beginn des Zugs. |

## Folgen

- **Neue Commands:** Krieg erklären, Angebot machen, Angebot beantworten, Bündnis verlassen,
  Durchmarsch kündigen, Handel. Bots benutzen dieselben.
- **Spielzustand:** Er bekommt eine Beziehungstabelle je Spielerpaar, die Bündnisgruppen, offene
  Angebote und die Schutzfristen. Alles steht im Spielstand.
- **Prüfungen:** Angriff, Beschuss (ADR 0028) und Zugwahl fragen die Beziehung ab. Armeen von
  Spielern, mit denen man im Frieden ist, sind kein Ziel.
- **Sieg:** Die Siegprüfung (ADR 0023) rechnet in Bündnissen, wenn Frage I so entschieden wird.
- **Wie Bots entscheiden,** steht in ADR 0029: bis Phase 4.2 nur ein Übergangsverhalten, danach Bot v2.
