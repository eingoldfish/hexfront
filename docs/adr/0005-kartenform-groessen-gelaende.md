# ADR 0005 – Kartenform, Kartengrößen und Gelände

- **Status:** Angenommen
- **Datum:** 2026-11-16
- **Entschieden von:** Philipp

## Kontext

Phase 1 baut die Weltkarte. Der Generator, die Darstellung, die Pfadsuche und später das
Balancing hängen an drei Dingen: der Form der Karte, ihrer Größe und dem Gelände.
Das Konzept verlangt eine endliche Welt mit festen Grenzen und eine erdähnliche Geologie
(Kontinente, Gebirgsketten, Flüsse, Küsten, Klimazonen).

## Entscheidung

### Kartenform

- Die Karte ist **ein großes Sechseck**: alle Felder mit Abstand ≤ R vom Mittelpunkt (0, 0).
  - Sie ist dadurch symmetrisch.
  - Kein Spieler startet in einer benachteiligten Ecke.
- Hexfelder stehen **mit der Spitze nach oben** (pointy-top).
- Die Karte läuft an den Rändern **nicht** um.
- Ob ein Feld zur Karte gehört, ist ein einziger Vergleich: `HexMath.distance(ORIGIN, hex) <= radius`.

### Kartengrößen

Eine Karte mit Radius R hat 3·R·(R+1)+1 Felder. Die Startwerte sind:

| Größe | Radius | Felder | Spieler |
| --- | --- | --- | --- |
| Klein | 14 | 631 | 2–3 |
| Mittel | 21 | 1.387 | 3–5 |
| Groß | 29 | 2.611 | 5–8 |

- Die Größen liegen als Daten (`.tres`) in `data/` und lassen sich ohne Codeänderung anpassen.
- „Klein“ ist die Testkarte für die Abnahme von Phase 3 (Partie gegen zwei Bots).

### Wasser und Flüsse

- **Wasserfelder** gibt es für Meere und Seen:
  - *Tiefsee* auf offenem Meer
  - *Flachwasser* an Küsten und als Binnensee
- **Flüsse verlaufen an den Kanten** zwischen zwei Landfeldern, nicht als eigene Felder.
  - Sie entspringen im Gebirge und fließen bergab ins Meer oder in einen See.
  - Das Überqueren eines Flusses kostet zusätzliche Bewegung.
  - Später geben Flüsse Verteidigern einen Bonus. Die Höhe legt das ADR zur Kampfformel (Phase 2) fest.
  - Gespeichert werden Flüsse als Kanten. Die Pfadsuche rechnet ohnehin mit Kosten pro Schritt von Feld zu Feld und braucht dafür keine Änderung.

### Gelände in drei Schichten

Jedes Landfeld setzt sich aus drei unabhängigen Angaben zusammen:

1. **Klima/Boden:**
   - Grasland, Ebene, Wüste, Tundra, Eis
   - Wasserfelder: Tiefsee, Flachwasser
2. **Relief:** flach, Hügel, Gebirge, Hochgebirge
3. **Bewuchs:** Wald ja/nein

So entstehen auch bewaldete Hügel oder verschneite Gebirge, ohne dass jede Kombination eine eigene Geländeart braucht.

**Relief und Bewegung:**

| Relief | Landtruppen |
| --- | --- |
| flach | normal |
| Hügel | langsamer |
| Gebirge | **nur Truppen mit Gebirgsfähigkeit** (z. B. Gebirgsjäger), sehr langsam |
| Hochgebirge | **unpassierbar** |

- Die Gebirgsfähigkeit wird ein Merkmal der Truppenart in den Daten.
- Die konkreten Bewegungskosten sind Startwerte in `data/terrain/` und frei änderbar.

**Gebirgsketten** entstehen aus der Höhenkarte des Generators. Eine Kette besteht je nach Höhe aus

- Hügeln, Gebirge und Hochgebirge (hohe Kette),
- nur Hügeln und Gebirge (mittlere Kette) oder
- nur Hügeln (Hügelland).

Der Übergang ist immer gestaffelt: Hochgebirge grenzt nicht direkt an flaches Land, dazwischen liegen Gebirge und Hügel.

## Folgen

- `HexMap` in `src/sim/map/` speichert pro Feld Klima/Boden, Relief und Wald, dazu die Flusskanten.
- Felder außerhalb des Radius gibt es nicht. Die Kostenfunktion der Pfadsuche liefert dort `IMPASSABLE`.
- Kampf-Modifikatoren für Gelände folgen mit dem ADR zur Kampfformel in Phase 2.
- Bewegungskosten werden ganze Zahlen (Regel 4 der CLAUDE.md). Feinere Abstufungen entstehen durch skalierte Werte, z. B. flach = 2 und Weg = 1.

## Nachtrag 2026-11-19: Gebirge nur in Gebirgsketten

Philipp hat beim Polieren nach Phase 3 entschieden: Gebirge und Hochgebirge kommen nur noch in Gebirgsketten vor. Der Abschnitt über hohe, mittlere Ketten und Hügelland entlang der Plattengrenzen gilt so nicht mehr.

- Eine mittlere Karte hat 2 bis 4 Ketten. Die Zahl richtet sich nach dem Land: etwa 4 Ketten je 1000 Landfelder, plus oder minus eine.
- Eine Kette ist eine gezeichnete Linie, die krumm verläuft: Sie ändert ihre Richtung dauerhaft (höchstens um 120 Grad gegenüber dem Start, damit sie sich nicht einrollt) und macht kleine Schlenker. Die zweite Reihe einer einfachen Kette hat Lücken und wechselt die Seite. Der Kamm einer hohen Kette ist höchstens 2 Felder am Stück lang, dann folgen mindestens 2 Felder Gebirge; in einer Biegung liegt kein Hochgebirge. Sie darf lang sein (bis etwa 80 % des Kartenradius), ist aber höchstens 3 Felder breit, meist 2. Einzelne Ausnahmen an Biegungen sind erlaubt.
- Eine hohe Kette hat einen Kamm aus Hochgebirge mit Gebirge auf beiden Seiten, eine einfache Kette besteht nur aus Gebirge. Die erste Kette jeder Karte ist hoch.
- Alle 5 bis 8 Felder liegt ein Pass aus Hügeln.
- Ketten halten Abstand zueinander, zur Küste und zum Kartenrand.
- Hügel bleiben wie bisher: als Hügelland an manchen Plattengrenzen, einzeln verstreut und als Fuß der Ketten. Der gestaffelte Übergang gilt weiter.

Alle Werte stehen in `data/map_gen/default_map_gen.tres`.

## Nachtrag 2026-11-19: Offenes Meer um die Karte

Von Philipp entschieden:

- Hinter der Karte geht das Tiefsee-Blau der Felder ohne Kante weiter, als glatte Fläche. Der ganz dunkle Hintergrund und die harte Sechseck-Kante entfallen. Die Karte selbst bleibt ein Sechseck.
- Um das Land liegen zusätzliche Ringe offenes Meer, die Schiffe befahren können: 2 auf der kleinen, 3 auf der mittleren, 4 auf der großen Karte. Das Land reicht wie bisher bis Radius 14, 21 und 29, die ganze Karte hat Radius 16, 24 und 33 (817, 1801 und 3367 Felder).
- Land darf bis an diesen Radius reichen. Die bisherigen zwei Ringe Tiefsee am Rand entfallen; dort franst das Land aus, damit die Küste nicht dem Sechseck folgt. Auf diesem Rand stehen keine Städte, auch keine Hauptstädte.
- Die neuen Ringe sind normale Felder und liegen unter Wolken, bis man sie erkundet.
- Die Wolkendecke endet nicht am Kartenrand. Ihr Rand folgt dem Sechseck der Karte in einem Abstand von 1,5 bis 4,5 Feldern, der sich rund um die Karte ändert: gerade entlang der Seiten, an den Ecken leicht gerundet statt spitz. An den Ecken selbst reicht die Decke höchstens 2 Felder hinaus; Ausbuchtungen gibt es nur an den Seiten, damit keine Ecke zur Spitze wird. Der Rand ist leicht unregelmäßig, mit einzelnen losen Wolken davor. Die Form ist je Partie eine andere. Eine Wolke außerhalb gehört zum nächstgelegenen Stück Kartenrand und verschwindet, sobald die Felder dort erkundet sind.

Von Claude ergänzt:

- Ausfransen: Im äußersten Landring bleiben 40 % der Landfelder Land, im Ring davor 70 %. Sehr kleine Karten (in Tests) fransen nicht aus.
- Die Zahl der Meeresringe folgt aus dem Kartenradius (ein Achtel, mindestens 2) und steht zusätzlich in den Kartengrößen; ein Test hält beides gleich.
- Das Meer außerhalb trägt den Farbton von Wasser außer Sicht, weil dort niemand hinsieht. Der Rand der Karte ist so nur zu erkennen, wo ein Schiff ihn gerade beleuchtet.
- Folge: Es gibt etwas mehr Land und mehr Städte als vorher (etwa 17, 35 und 70 statt 11, 28 und 54), weil das Land zwei Ringe weiter reichen darf. Knapp die Hälfte der ganzen Karte ist Land.
- Das tiefe Wasser der äußeren Ringe braucht wie bisher die Technologie Hochseefahrt.
- Alte Spielstände behalten ihre Karte.

Werte in `data/map_gen/default_map_gen.tres` und `data/map_sizes/*.tres`.

## Nachtrag 2026-11-20: Ketten ohne Hügelring

Philipp hat im Grafik-Versuch entschieden: Die Gebirgsketten sind zu dick, weil sie von Hügeln umrundet sind. Eine Kette besteht nur noch aus Gebirge und Hochgebirge.

- Der Fuß aus Hügeln um die Ketten entfällt. Gebirge grenzt direkt an flaches Land. Der gestaffelte Übergang gilt nur noch für Hochgebirge: Neben Hochgebirge liegt immer Gebirge.
- Ein Pass ist kein Hügelfeld mehr, sondern eine Lücke aus flachem Land in der Kette. Abstand der Pässe wie bisher, alle 5 bis 8 Felder. Das ist meine Wahl, damit die Ketten durchlässig bleiben; Philipp hat dazu nichts festgelegt.
- Hügel gibt es weiter wie bisher als Hügelland an manchen Plattengrenzen und einzeln verstreut.

Werte: `mountain_foothills = false` und `mountain_pass_level = 0` in `data/map_gen/default_map_gen.tres`. Alte Spielstände behalten ihre Karte.
