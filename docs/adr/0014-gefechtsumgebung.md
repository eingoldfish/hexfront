# ADR 0014 – Gefechtsumgebung: Größe, Richtlinien aus dem Kartenfeld, Kleinteile

- **Status:** Angenommen
- **Datum:** 2026-11-17
- **Entschieden von:** Philipp

## Kontext

Im ersten Prototyp war die Arena ein festes Rechteck von 60 × 34 Metern, das ganz auf den
Bildschirm passte. Für den Neustart gilt:

- Die Umgebung ist größer als ein Bildschirm und wird prozedural erzeugt.
- Das Kartenfeld gibt Richtlinien vor, zum Beispiel Fluss auf einer Seite oder Wald auf einer Seite.
- Dazu kommen Kleinteile wie einzelne Bäume und Steine.
- **Höhe gibt es in Stufen wie bei Thronefall** (Klarstellung von Philipp, 2026-11-17): Hochflächen mit Wänden, die man weder hinauf noch hinunter kann. Hinauf und hinunter geht es nur über Aufgänge, zum Beispiel eine seichte Schräge oder Serpentinen. Stufenloses, hügeliges Gelände gibt es nicht.
- Kanonen brauchen freie Sicht (ADR 0011, Frage g).

Die Weltkarte liefert pro Feld: Klima/Boden, Relief, Wald, Weg, Flüsse an den sechs Kanten und
die sechs Nachbarfelder (ADR 0005).

## Vorgeschlagener Aufbau

Die Umgebung entsteht in drei Stufen. Jede Stufe ist reine Simulation in `src/sim/combat/`
und ohne Darstellung testbar.

1. **Richtlinien lesen.** Aus dem Kartenfeld und seinen Nachbarn entsteht eine kleine Liste von Vorgaben (`BattleSiteProfile`), zum Beispiel „Wald dicht“, „Fluss an Kante Nordost“, „Ufer an Kante West“.
2. **Zonen und Hindernisse erzeugen.** Kleine Erzeuger setzen die Vorgaben um: einer für Hochflächen und Aufgänge, einer für Waldstücke, einer für den Fluss, einer für das Ufer, einer für Kleinteile. Ein neuer Erzeuger ist ein neuer Baustein, die anderen bleiben unverändert.
3. **Raster berechnen.** Die Zonen werden auf ein Raster aus ganzen Zahlen gelegt (Startwert 2 m je Zelle). Die Simulation fragt nur dieses Raster: Wie schnell läuft man hier, gibt es Deckung, ist die Sicht versperrt, ist die Zelle begehbar, auf welcher Höhenstufe liegt sie?

**Geländearten im Gefecht sind Daten** (`data/battle/terrain/*.tres`): offen, Wald, Fluss, Ufer,
später Straße oder Sumpf. Jede Art hat Werte für Tempo, Deckung, Sicht und Begehbarkeit. Tempo
kann je Merkmal der Truppe abweichen, zum Beispiel langsamer für Berittene im Wald (ADR 0016).
Eine neue Geländeart braucht keinen neuen Code.

Die Darstellung liest dieselben Zonen und Hindernisse und zeichnet sie über MultiMeshes. Reine
Zierde (Gras, kleine Steine, Blumen) erzeugt die Darstellung selbst. Sie kommt in der
Simulation nicht vor.

## Offene Fragen

### A. Form und Ausrichtung

1. **Sechseck in der Ausrichtung der Weltkarte.** Die Umgebung ist das vergrößerte Kartenfeld. Jede der sechs Seiten gehört zu einer Kante und einem Nachbarfeld. Wer auf der Weltkarte von Osten angreift, startet im Osten. Ein Fluss an der Nordost-Kante liegt im Nordosten.
2. **Rechteck, immer gleich ausgerichtet.** Der Angreifer startet immer links, der Verteidiger rechts. Die sechs Kanten des Feldes müssen auf vorn, hinten und die Flanken umgerechnet werden. Dieselbe Stelle sieht je nach Angriffsrichtung anders aus.

**Empfehlung: Option 1.** Die Richtlinien lassen sich ohne Umrechnung übertragen, und die
Umgebung eines Feldes ist immer dieselbe, egal von wo angegriffen wird. Weil die Felder mit der
Spitze nach oben stehen, kommen Angriffe nie genau von oben oder unten. Die Fronten verlaufen
also meist quer über den breiten Bildschirm.

### B. Wie groß soll die Gefechtsumgebung sein?

Zum Vergleich: Ein Bildschirm zeigte im ersten Prototyp etwa 60 × 34 Meter. Infanterie lief
etwa 3 Meter pro Sekunde, Kavallerie etwa 6,5.

| Option | Breite × Höhe | Fläche gegenüber dem ersten Prototyp | Anmarsch der Infanterie bis zur Mitte |
| --- | --- | --- | --- |
| 1. Klein | etwa 95 × 110 m | 4-fach | etwa 15 Sekunden |
| 2. Mittel | etwa 140 × 160 m | 8-fach | etwa 20 Sekunden |
| 3. Groß | etwa 210 × 240 m | 18-fach | etwa 35 Sekunden |
| 4. Abhängig von der Armeegröße | wächst mit der Zahl der Truppen | | |

**Empfehlung: Option 2 als Startwert.** Das sind gut zwei Bildschirme in der Breite. Es gibt
Platz für Flanken und getrennte Figuren, aber der Anmarsch bleibt kurz, und ein Gefecht bleibt
bei wenigen Minuten. Die Größe steht als Wert in `data/` und lässt sich nach dem Handy-Test
ändern. Option 4 wird erst wichtig, wenn Armeen deutlich größer werden (Phase 4).

### C. Welche Richtlinien liefert das Kartenfeld?

| Kartenfeld | Wirkung in der Umgebung | Prototyp |
| --- | --- | --- |
| Wald auf dem Feld | mehrere Waldstücke über die Fläche verteilt | ja |
| Fluss an einer Kante | Fluss entlang dieser Seite, ein Stück innerhalb der Umgebung | ja |
| Nachbarfeld ist Wasser | Ufer an dieser Seite, nicht begehbar | ja |
| Nachbarfeld hat Wald | Waldrand an dieser Seite | ja |
| Klima/Boden | Bodenfarbe und Art der Bäume, nur Darstellung | ja |
| Hügel | Hochflächen mit Wänden und Aufgängen, siehe Frage D | ja |
| Weg auf dem Feld | Weg durch die Umgebung | später |
| Gebirge | mehr und höhere Stufen | später |
| Stadt | Stadt-Arena | Phase 3 |

1. **Die Liste wie in der Tabelle.**
2. **Nur das eigene Feld,** ohne Nachbarn. Einfacher, aber „Wald auf einer Seite“ gäbe es dann nicht.

**Empfehlung: Option 1.**

Der Fluss bremst beim Durchqueren und gibt keine Deckung. Er ist im Prototyp überall
durchquerbar. Furten und Brücken wären eine spätere Erweiterung.

### D. Höhe: Hochflächen, Wände und Aufgänge

Geklärt durch Philipp: Ein Hügelfeld bekommt im Gefecht echte Höhe, aber in Stufen. Die
Simulation bleibt dabei flach und ganzzahlig:

- Jede Rasterzelle hat eine **Höhenstufe** (0, 1, …).
- Zwischen zwei Nachbarzellen mit verschiedener Stufe liegt eine **Wand**. Sie ist nicht begehbar, in keine Richtung.
- Ein **Aufgang** ist ein Streifen begehbarer Zellen, der zwei Stufen verbindet. Die Wegsuche (ADR 0015) behandelt ihn wie einen Durchgang.
- Die Darstellung zeichnet Hochflächen als angehobene Flächen mit senkrechten Wänden und die Aufgänge als Schrägen.

Offen sind vier Einzelheiten.

**D1. Welche Aufgänge gibt es im Prototyp?**

1. **Nur seichte Schrägen** (Rampen). Ein gerader Streifen von unten nach oben.
2. **Schrägen und Serpentinen.** Serpentinen sind ein längerer Weg im Zickzack an der Wand entlang. Für die Simulation ist das derselbe Baustein mit anderer Form, für die Darstellung ein zweites Modell.

**Empfehlung: Option 1 zuerst, Option 2 direkt danach als zweiter Erzeuger.** Für eine einzelne
Stufe reicht eine Schräge. Serpentinen lohnen sich vor allem bei höheren Stufen.

**D2. Wie viele Stufen?**

1. **Eine Stufe über dem Grund.** Ein Hügelfeld bekommt ein bis zwei Hochflächen.
2. **Mehrere Stufen übereinander.**

**Empfehlung: Option 1 für den Prototyp.** Das Raster speichert die Stufe als Zahl, mehr Stufen
sind also später nur eine Sache des Erzeugers (Gebirge).

**D3. Wirkt Höhe auf den Kampf oder nur auf die Bewegung?**

1. **Nur auf die Bewegung.** Wände lenken und sperren. Geschossen wird über Wände hinweg in beide Richtungen wie auf ebenem Boden.
2. **Vorteil für die höhere Seite.** Wer höher steht, schießt weiter oder trifft besser. Wer unten direkt an der Wand steht, ist von oben nicht zu treffen.
3. **Wände versperren die Sicht ganz.** Zwischen den Stufen wird gar nicht geschossen.

**Empfehlung: Option 1 für den Prototyp, Option 2 als Wert in den Daten vorbereitet.** Schon
Option 1 macht eine Hochfläche stark: Der Gegner muss durch wenige Aufgänge, Kavallerie kommt
nicht überall hin. Den Bonus können wir nach dem Handy-Test einschalten.

**D4. Wie viele Aufgänge hat eine Hochfläche?**

1. **Genau einen.** Ein sehr starker Engpass, kaum zu stürmen.
2. **Mindestens zwei** auf verschiedenen Seiten.

**Empfehlung: Option 2.** Der Wert steht in `data/`. Ein Test stellt sicher, dass jede
Hochfläche erreichbar ist und keine Aufstellung eingeschlossen wird.

### E. Sind einzelne Bäume und Steine nur Dekoration?

1. **Nur Dekoration.** Figuren laufen und schießen hindurch. Das sieht bei einzeln laufenden Figuren falsch aus.
2. **Hindernisse für die Bewegung, sonst ohne Wirkung.** Figuren laufen um Bäume und große Steine herum. Auf Sicht und Deckung wirken nur die Zonen (Wald).
3. **Volle Wirkung.** Jeder einzelne Baum und Stein versperrt auch Schüsse und gibt Deckung.

**Empfehlung: Option 2.** Deckung hinter einem einzelnen Baum kann der Spieler von oben kaum
erkennen, und die Sichtprüfung gegen viele Einzelteile kostet bei jedem Schuss Rechenzeit.
Ob ein Hindernis Sicht versperrt, ist ein Wert in den Daten. Option 3 ließe sich also später
für einzelne große Felsen einschalten.

Es gibt damit zwei Klassen:

- **Hindernisse** (einzelne Bäume, große Steine): Teil der Simulation, im Raster nicht begehbar.
- **Zierde** (Gras, kleine Steine): nur Darstellung.

### F. Ist die Umgebung eines Feldes immer gleich?

1. **Ja.** Sie wird aus dem Seed der Partie und den Koordinaten des Feldes abgeleitet. Wer dort schon gekämpft hat, kennt das Gelände.
2. **Bei jedem Gefecht neu.**

**Empfehlung: Option 1.**

### G. Aufstellung

1. **Verteidiger um die Mitte, Angreifer an der Seite, von der er kommt.** Der Verteidiger hält das Feld, der Angreifer muss heran und dabei einen Fluss an dieser Kante überqueren.
2. **Beide an gegenüberliegenden Rändern.**
3. **Aufstellungsphase,** in der der Spieler seine Truppen vor Beginn selbst setzt.

**Empfehlung: Option 1 für den Prototyp.** Option 3 ist eine eigene Mechanik und käme später
per ADR. Damit nicht sofort alles losläuft, beginnt ein gespieltes Gefecht pausiert.

## Entscheidung

Philipp hat am 2026-11-17 alle Empfehlungen angenommen:

| Frage | Entscheidung |
| --- | --- |
| A. Form | Option 1: Sechseck in der Ausrichtung der Weltkarte. |
| B. Größe | Option 2: etwa 140 × 160 m als Startwert in `data/`. |
| C. Richtlinien | Option 1: eigenes Feld und Nachbarfelder, wie in der Tabelle. |
| D. Höhe | Hochflächen mit Wänden und Aufgängen. D1: zuerst Schrägen, danach Serpentinen. D2: eine Stufe. D3: Höhe wirkt nur auf die Bewegung, Bonus als Wert vorbereitet. D4: mindestens zwei Aufgänge. |
| E. Bäume und Steine | Option 2: Hindernisse für die Bewegung, sonst ohne Wirkung. Gras und kleine Steine sind Zierde. |
| F. Gleiche Umgebung | Option 1: je Feld immer dieselbe. |
| G. Aufstellung | Option 1: Verteidiger um die Mitte, Angreifer an seiner Seite. **Zusatz:** Auf einem Hügelfeld beginnt der Verteidiger auf der Hochfläche. Der Erzeuger legt dafür eine Hochfläche in die Mitte. |

## Folgen

- Die Erzeugung ist deterministisch und ohne Darstellung testbar: gleiche Eingabe, gleiche Umgebung. Tests prüfen, dass beide Aufstellungen begehbar sind und einander erreichen können.
- Die Größe, das Raster, die Zahl der Waldstücke und Hindernisse stehen in `data/`.
- Eine zweite Art von Umgebung (Wasser für Seegefechte, ADR 0011) ist später ein weiterer Satz Erzeuger und Geländearten.
- Hindernisse, Wände und Aufgänge bedeuten, dass Figuren einen Weg finden müssen (ADR 0015).
- Die Darstellung baut das Gelände prozedural aus dem Raster: Grundfläche, angehobene Hochflächen, Wände, Schrägen. Figuren stehen in der Ansicht auf der Höhe ihrer Zelle.
- Flaches Land, Wald und Wüste bleiben ohne Stufen.
