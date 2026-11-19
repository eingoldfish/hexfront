# ADR 0019 – Rohstoffe und Wirtschaft

- **Status:** Angenommen
- **Datum:** 2026-11-18
- **Entschieden von:** Philipp

## Kontext

Das Konzept legt fest: 3 bis 4 feste Rohstoffe, verteilt nach der Geologie der Karte, keine neuen
Rohstoffe später (Entscheidung 7). Handel gibt es nur zwischen Verbündeten (Phase 4). Welche
Rohstoffe es sind, woher sie kommen und was sie kosten, ist offen. ADR 0008 hat die Kosten für
Wege auf dieses ADR verschoben.

Fragen, die du schon beantwortet hast, stehen trotzdem hier, mit dem Vermerk **(schon entschieden, bitte bestätigen)**. Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Wie viele Rohstoffe und welche?

1. **Vier: Gold, Nahrung, Holz, Eisen.** Gold für alles, Nahrung für Truppen, Holz für Bauten und Schiffe, Eisen für Waffen und Gleise.
2. **Drei: Gold, Holz, Eisen.** Einfacher, aber Grasland und Ebenen liefern dann nichts Eigenes.
3. **Vier mit Kohle statt Gold.** Passt zu Dampfschiff und Eisenbahn, aber Kohle wäre am Anfang nutzlos.

**Empfehlung: Option 1.**


### B. Woher kommen Rohstoffe?

1. **Aus dem Gebiet der Städte, automatisch jede Runde.** Jedes Feld im Gebiet liefert nach seinem Gelände: Grasland und Ebene Nahrung, Wald Holz, Hügel und Gebirge Eisen. Gold kommt aus der Stadt selbst, mehr an Küste und Fluss. Keine Arbeiter, nichts zu verwalten.
2. **Aus Vorkommen auf der Karte,** die man mit einer Truppe besetzen oder ausbauen muss.
3. **Einmalig ernten** wie bei Polytopia.

**Empfehlung: Option 1.** Das erfüllt „verteilt nach der Geologie“ und macht die Lage einer Stadt wichtig.

### C. Wo liegen die Rohstoffe?

1. **Ein gemeinsamer Vorrat je Spieler.** Was eine Stadt einnimmt, kann jede Stadt ausgeben.
2. **Ein Lager je Stadt,** Rohstoffe müssen transportiert werden.

**Empfehlung: Option 1.**


### D. Kosten Truppen Unterhalt?

1. **Nein.** Truppen kosten nur beim Ausbilden.
2. **Ja, Nahrung je Truppe und Runde.** Ohne genug Nahrung verlieren Truppen Figuren. Begrenzt die Zahl der Truppen auf natürliche Weise.
3. **Ja, Gold je Truppe und Runde.**

**Empfehlung: Option 1 in Phase 3.** Ob große Armeen zu billig sind, zeigt sich erst im Spiel; Option 2 lässt sich dann ergänzen.

### E. Gibt es eine Obergrenze für Truppen?

1. **Keine,** außer dem, was man bezahlen kann.
2. **Nach Städten:** je Stadt und Ausbaustufe eine feste Zahl Truppen.

**Empfehlung: Option 1.**


### F. Was kostet ein Weg?

1. **Nichts,** wie heute. Er kostet nur die Bewegungspunkte der Armee.
2. **Holz.** Über einen Fluss (Brücke) mehr.
3. **Gold.**

**Empfehlung: Option 2.**


### G. Womit beginnt ein Spieler?

1. **Mit leerem Vorrat.**
2. **Mit einem kleinen Vorrat,** der für eine Truppe und ein Stück Weg reicht.

**Empfehlung: Option 2.**


### H. Was bekommt man für eine eroberte Stadt?

1. **Nur die Stadt** und ab der nächsten Runde ihren Ertrag.
2. **Dazu eine Beute:** einen Teil des Vorrats des Besiegten.

**Empfehlung: Option 1.**


### I. Handel (schon entschieden, bitte bestätigen)

1. **Erst in Phase 4,** nur zwischen Verbündeten, nur Rohstoffe (Konzept-Entscheidung 11).
2. **Schon jetzt ein Markt** zum Tauschen von Rohstoffen gegen Gold.

**Empfehlung: Option 1.**


## Entscheidung

Philipp hat am 2026-11-18 entschieden. Wo er von der Empfehlung abweicht, steht es dabei. Die Fragen oben zeigen den Stand des Vorschlags, es gilt diese Tabelle.

| Frage | Entscheidung |
| --- | --- |
| A. Rohstoffe | Option 1: Gold, Nahrung, Holz, Eisen. |
| B. Herkunft | **Abweichend von der Empfehlung:** Rohstoffe kommen aus Bauten, die der Spieler im Gebiet einer Stadt errichtet: Felder (zum Beispiel Weizen) auf freien Feldern, Minen, Sägewerk mit Dauerertrag. Eine Rodung bringt einmalig Holz, danach ist der Wald weg. Wälder lassen sich wieder aufforsten. Es gibt keine Arbeiter-Truppe: Feld im Gebiet wählen und bezahlen. Gold kommt aus der Population der Städte. |
| C. Vorrat | Option 1: ein gemeinsamer Vorrat je Spieler. |
| D. Unterhalt | Option 1 in Phase 3: keiner. **Zusatz:** Später im Balancing können Truppen Nahrung brauchen. Das wird technisch eingeplant. |
| E. Obergrenze | Option 1: keine. |
| F. Weg | Option 2: Holz, über einen Fluss mehr. |
| G. Startvorrat | Option 2: ein kleiner Vorrat. |
| H. Eroberte Stadt | Option 1: nur die Stadt und ihr Ertrag. |
| I. Handel | Option 1: erst in Phase 4. |

Noch offen: Philipps Truppen-Ideen sehen für Elite-Truppen eine begrenzte Anzahl vor. Das wäre eine Ausnahme von Frage E und wird mit diesen Truppen entschieden.

## Folgen

- Jeder Spieler bekommt einen Vorrat im `GameState`. Der Ertrag wird beim Rundenwechsel verbucht, deterministisch und für Bots gleich.
- Erträge je Gelände, Preise und Startvorrat stehen in `data/resources/` und `data/rules/`. Im Code steht kein Rohstoffname.
- Die Weltkarte zeigt oben Vorrat und Ertrag je Runde.
- `BuildRoadCommand` prüft und bezahlt die Kosten.

Durch die Entscheidung kommt dazu:

- Roden und Aufforsten ändern das Gelände eines Kartenfelds. Die Gefechtsumgebung eines Feldes (ADR 0014) ist also nur so lange dieselbe, wie sich das Feld nicht ändert.
- Bauten sind Daten in `data/` (Kosten, Ertrag, erlaubtes Gelände, Wirkung auf die Population). Neue Commands: Bau errichten, roden, aufforsten.
- Der Ertrag kommt aus den Bauten, nicht automatisch aus dem Gelände. Der zweite Punkt oben („Erträge je Gelände“) gilt entsprechend für Bauten.
- Unterhalt wird als Wert der Truppenart vorgesehen, der in Phase 3 null ist.

## Nachtrag 2026-11-19: Felder, Schmiede und Windmühle

Von Philipp beim Polieren nach Phase 3 entschieden:

- **Felder:** In der Ebene sind Felder auch auf Hügeln möglich. In der Wüste sind Felder erlaubt, wenn ein Fluss am Feld liegt. Wald schließt ein Feld weiter aus.
- **Schmiede:** Minen auf Nachbarfeldern bringen 50 % mehr Ertrag. Sie bringt 1 Einwohner und 1 weiteren je Mine daneben. Nur eine je Stadt. Braucht die Technologie Schmiedekunst (nach Bergbau).
- **Windmühle:** Felder auf Nachbarfeldern bringen 50 % mehr Ertrag. Sie bringt 1 Einwohner je Feld daneben. Nur eine je Stadt. Braucht die Technologie Mühlenbau (nach Fruchtwechsel).

Von Claude als Startwerte ergänzt, kein Balancing:

- Kosten: Schmiede 5 Holz und 2 Eisen, Windmühle 5 Holz. Schmiedekunst 14 Gold und 2 Runden, Mühlenbau 12 Gold und 2 Runden.
- Beide stehen auf flachem Land oder Hügeln ohne Wald, in jedem Klima.
- Die 50 % werden abgerundet: aus 2 werden 3, aus 3 werden 4.
- Mehrere Helfer neben einem Bau addieren sich nicht.
- Ein Helfer wirkt nur auf Bauten in Gebieten desselben Spielers, auch in einer anderen eigenen Stadt.
- Der Bot baut einen Helfer nur dort, wo er mindestens einem Bau hilft.

Die Regeln sind Daten: Jeder Bau kann einen anderen Bau als Nachbarn fördern (`boosts_building_id`, `boost_yield_percent`, `population_per_boosted`, `max_per_city`).

## Nachtrag 2026-11-19: Wege aus der Stadt

Von Philipp entschieden: Im Gebiet einer eigenen Stadt baut man Wege ohne Armee. Das geht auf flachem Land und Hügeln, auch wenn dort schon ein Bau, ein Wald oder ein Feld ist, und auch auf dem Stadtfeld. Umgekehrt kann man auf einem Feld mit Weg weiter bauen und aufforsten.

Von Claude ergänzt: Der Weg kostet dasselbe wie der Weg einer Armee (1 Holz, am Fluss 3 Holz, mit Brückenbau ohne Aufpreis). Er zählt als die eine Sache, die man je Zug auf einem Feld tun kann. Der Wegebau durch Armeen bleibt, er ist der einzige Weg zu Wegen außerhalb der Gebiete. Der Bot baut noch keine Wege aus der Stadt.

## Nachtrag 2026-11-19: Bauten abreißen

Von Philipp entschieden: Jeden Bau im Gebiet einer eigenen Stadt (Feld, Sägewerk, Mine, Hafen, Fischerei, Schmiede, Windmühle) kann man abreißen. Das kostet 1 Gold. Danach wartet man eine Runde, bis man auf dem Feld wieder bauen kann.

Von Claude ergänzt: Es gibt nichts zurück. Die Ausbaustufe des Baus geht verloren, Wald und Weg auf dem Feld bleiben. Abreißen zählt als die eine Sache je Zug auf dem Feld, ein eben errichteter Bau steht also bis zur nächsten Runde. Es gibt keine Rückfrage vor dem Abreißen. Der Bot reißt nichts ab.

## Nachtrag 2026-11-19: Fischerei

Von Philipp entschieden: Auf Wasserfeldern im Gebiet einer eigenen Stadt baut man eine Fischerei.

Von Claude als Startwerte ergänzt: Sie kostet 3 Holz, bringt 2 Nahrung je Runde und einen Einwohner, braucht keine Technologie und steht auf flachem wie auf tiefem Wasser. Sie ist das einzige, was auf Wasser gebaut wird. Schiffe fahren über das Feld wie über jedes andere. Die Windmühle fördert sie nicht. Der Bot baut sie wie jeden anderen Bau mit Ertrag.

## Nachtrag 2026-11-19: Fischerei ausbauen, Häuser je Stufe

Von Philipp entschieden: Auch die Fischerei lässt sich ausbauen. Mit jedem Ausbau eines Baus erscheint ein weiteres Haus auf dem Feld.

Von Claude ergänzt: Den Ausbau der Fischerei erlaubt die Technologie „Hafen und Segelschiffe“ (eine Stufe, 3 Holz, +1 Nahrung). Ein Feld hat auf Stufe 1 kein Haus und bekommt sein erstes mit dem ersten Ausbau. Mehr als fünf Häuser je Bau werden nicht gezeichnet. Die Häuser sind nur Darstellung und ändern keine Regel.
