# ADR 0014 – Gefechtsumgebung: Größe, Richtlinien aus dem Kartenfeld, Kleinteile

- **Status:** Vorgeschlagen
- **Datum:** 2026-11-17

## Kontext

Im ersten Prototyp war die Arena ein festes Rechteck von 60 × 34 Metern, das ganz auf den
Bildschirm passte. Für den Neustart gilt:

- Die Umgebung ist größer als ein Bildschirm und wird prozedural erzeugt.
- Das Kartenfeld gibt Richtlinien vor, zum Beispiel Fluss auf einer Seite oder Wald auf einer Seite.
- Dazu kommen Kleinteile wie einzelne Bäume und Steine.
- Es gibt keine Höhenunterschiede.
- Kanonen brauchen freie Sicht (ADR 0011, Frage g).

Die Weltkarte liefert pro Feld: Klima/Boden, Relief, Wald, Weg, Flüsse an den sechs Kanten und
die sechs Nachbarfelder (ADR 0005).

## Vorgeschlagener Aufbau

Die Umgebung entsteht in drei Stufen. Jede Stufe ist reine Simulation in `src/sim/combat/`
und ohne Darstellung testbar.

1. **Richtlinien lesen.** Aus dem Kartenfeld und seinen Nachbarn entsteht eine kleine Liste von Vorgaben (`BattleSiteProfile`), zum Beispiel „Wald dicht“, „Fluss an Kante Nordost“, „Ufer an Kante West“.
2. **Zonen und Hindernisse erzeugen.** Kleine Erzeuger setzen die Vorgaben um: einer für Waldstücke, einer für den Fluss, einer für das Ufer, einer für Kleinteile. Ein neuer Erzeuger ist ein neuer Baustein, die anderen bleiben unverändert.
3. **Raster berechnen.** Die Zonen werden auf ein Raster aus ganzen Zahlen gelegt (Startwert 2 m je Zelle). Die Simulation fragt nur dieses Raster: Wie schnell läuft man hier, gibt es Deckung, ist die Sicht versperrt, ist die Zelle begehbar?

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
| Hügel | siehe Frage D | ja |
| Weg auf dem Feld | Weg durch die Umgebung | später |
| Gebirge | felsiges Gelände | später |
| Stadt | Stadt-Arena | Phase 3 |

1. **Die Liste wie in der Tabelle.**
2. **Nur das eigene Feld,** ohne Nachbarn. Einfacher, aber „Wald auf einer Seite“ gäbe es dann nicht.

**Empfehlung: Option 1.**

Der Fluss bremst beim Durchqueren und gibt keine Deckung. Er ist im Prototyp überall
durchquerbar. Furten und Brücken wären eine spätere Erweiterung.

### D. Bewirkt ein Hügelfeld etwas, wenn es keine Höhenunterschiede gibt?

1. **Nichts.** Hügel zählen nur auf der Weltkarte (langsamere Bewegung). Im Gefecht sieht ein Hügelfeld höchstens anders aus.
2. **Unwegsames Gelände.** Ein Hügelfeld bekommt mehr Felsgruppen und Gestrüpp: flache Zonen, die bremsen und Deckung geben, Berittene stärker als Fußtruppen. Keine Höhe, aber Hügel werden zu einem Feld, das sich gut verteidigen lässt und für Kavallerie schlecht ist.
3. **„Anhöhen“ als flache Zonen mit Bonus** auf Reichweite oder Sicht. Sie sähen flach aus und wären schwer zu erklären.
4. **Pauschaler Bonus für den Verteidiger** auf Hügelfeldern. Einfach, aber im Gefecht unsichtbar.

**Empfehlung: Option 2.** Sie braucht keinen neuen Code, nur eine weitere Geländeart in den
Daten und eine Richtlinie.

### E. Sind einzelne Bäume und Steine nur Dekoration?

1. **Nur Dekoration.** Figuren laufen und schießen hindurch. Das sieht bei einzeln laufenden Figuren falsch aus.
2. **Hindernisse für die Bewegung, sonst ohne Wirkung.** Figuren laufen um Bäume und große Steine herum. Auf Sicht und Deckung wirken nur die Zonen (Wald, Felsgruppen).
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

## Folgen

- Die Erzeugung ist deterministisch und ohne Darstellung testbar: gleiche Eingabe, gleiche Umgebung. Tests prüfen, dass beide Aufstellungen begehbar sind und einander erreichen können.
- Die Größe, das Raster, die Zahl der Waldstücke und Hindernisse stehen in `data/`.
- Eine zweite Art von Umgebung (Wasser für Seegefechte, ADR 0011) ist später ein weiterer Satz Erzeuger und Geländearten.
- Hindernisse bedeuten, dass Figuren einen Weg um sie herum finden müssen (ADR 0015).
