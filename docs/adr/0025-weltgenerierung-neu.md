# ADR 0025 – Weltgenerierung neu: freier Radius, Kartenarten, Klimazonen

- **Status:** Angenommen
- **Entschieden von:** Philipp (2026-11-23, Vorschläge von Claude übernommen)
- **Datum:** 2026-11-23
- **Ersetzt teilweise:** ADR 0005 (Abschnitt Kartengrößen, Klima/Boden als sichtbare Farbe)

## Kontext

Philipp will die Weltgenerierung überarbeiten. Bisher gibt es drei feste Kartengrößen
(Land bis Radius 14, 21 und 29), eine einzige Art Karte (Platten werden zu Land, bis 68 %
Land erreicht sind) und Klimazonen nur nach Breitengrad: Eis, Tundra, Wüste, dazu Grasland
oder Ebene je nach Abstand zum Wasser.

Dabei ist ein Fehler aufgefallen: Der Breitengrad wird am Radius der ganzen Karte gemessen,
die Meeresringe eingeschlossen. Eis beginnt dadurch erst im offenen Meer und entsteht auf
keiner Kartengröße. Tundra liegt fast nur im ausfransenden Rand, in dem keine Städte stehen.

Mit **(entschieden)** markierte Punkte hat Philipp schon festgelegt. Die übrigen sind
Vorschläge von Claude. Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Entscheidung

### A. Kartengröße frei wählbar

- **(entschieden)** Der Radius ist frei wählbar, **von 14 bis 200, Standard 21.** Gemeint ist
  wie bisher der Radius des Landes, die Meeresringe kommen dazu.
- **(entschieden)** Die größte Spielerzahl hängt vom Radius ab.
- Vorschlag Spielerzahl: höchstens (Radius − 5) / 3 Spieler, abgerundet, mindestens 2,
  höchstens 8. Das trifft die bisherigen Größen genau:

  | Radius | 14 | 17 | 20 | 21 | 23 | 26 | 29 und mehr |
  | --- | --- | --- | --- | --- | --- | --- | --- |
  | Spieler höchstens | 3 | 4 | 5 | 5 | 6 | 7 | 8 |

  Mindestens spielt man gegen einen Bot.
- Vorschlag Meeresringe: ein Siebtel des Landradius, abgerundet, mindestens 2, neu
  **höchstens 6**. Das gibt für 14, 21 und 29 dieselben 2, 3 und 4 Ringe wie heute. Ohne
  Obergrenze wären es bei Radius 200 fast 30 Ringe offenes Meer, die niemand braucht.
- Felder der ganzen Karte, zum Vergleich:

  | Landradius | 14 | 21 | 29 | 50 | 100 | 200 |
  | --- | --- | --- | --- | --- | --- | --- |
  | Meeresringe | 2 | 3 | 4 | 6 | 6 | 6 |
  | Felder | 817 | 1.801 | 3.367 | 9.577 | 34.027 | 127.927 |

- Vorschlag Menü: ein Schieberegler mit Knöpfen − und + für einzelne Schritte, daneben die
  Zahl. Die Wahl der Bots passt sich dem Radius an.
- **Folge für die Leistung:** Ab etwa Radius 60 wird die Karte auf dem Handy merklich langsam:
  beim Erzeugen, bei den Zügen der Bots und bei der Darstellung. Das Menü zeigt dann einen
  Hinweis. Die Optimierung großer Karten ist eine eigene Aufgabe und nicht Teil dieses ADR.
  Der Generator selbst muss Radius 200 in vertretbarer Zeit schaffen; ein Test misst das.

### B. Drei Kartenarten

- **(entschieden)** Im Menü wählt man eine von drei Kartenarten. Sie liegen als Daten in
  `data/map_types/`; der Code kennt nur die Bauweisen der Landform, keine Namen.

**Kontinente** (Standard)

- **(entschieden)** Einzelne Landmassen, getrennt durch Meere, ähnlich der Erde.
- **(entschieden)** Spieler starten gemischt: mehrere können auf einem Kontinent stehen, so
  weit voneinander entfernt wie möglich. Manche Kontinente bleiben frei.
- Vorschlag:
  - Etwa die Hälfte der Fläche innerhalb des Meeresrands ist Land.
  - Etwa 1 Kontinent je 150 Landfelder, mindestens 2, höchstens 10. Radius 21 hat damit etwa
    3, Radius 29 etwa 6.
  - Zwischen zwei Kontinenten liegen mindestens 2 Felder Wasser. Schmale Meerengen sind
    Flachwasser und schon ohne Hochseefahrt befahrbar, breite Meere nicht.
  - Dazu einige kleine Inseln. Gestartet wird nur auf Landmassen, die groß genug sind
    (wie bisher mindestens 25 begehbare Felder).

**Trockenland**

- **(entschieden)** Kein Meer und kein See, außer dem Meer um die Karte.
- Vorschlag: Das Land reicht bis an den Rand und franst dort aus wie heute. Flüsse fließen
  zum Meer am Rand. Ein Fluss, der es nicht dorthin schafft, entfällt wie heute.

**Binnenmeer**

- **(entschieden)** Ein großes Meer in der Mitte, darum ein Ring aus Land, außen wieder Meer.
- **(entschieden)** Im Binnenmeer liegen einige kleine Inseln. Auf ihnen startet niemand.
- Vorschlag: Das Binnenmeer reicht bis etwa 40 % des Radius. Seine Küste ist so unregelmäßig
  wie die äußere. Die Spieler verteilen sich von selbst rund um den Ring.

Gebirgsketten, Hügel und Flüsse entstehen bei allen drei Arten wie bisher.

### C. Klimazonen

- **(entschieden)** Es gibt Klimazonen nach Breitengrad, vom Äquator zu den Polen:

  | Zone | Breitengrad (Vorschlag) | Spielmechanik wie | Wald (Vorschlag) |
  | --- | --- | --- | --- |
  | Regenwald | 0–10 % | Grasland | 70 % |
  | Savanne | 10–22 % | Ebene | 10 % |
  | Wendekreiswüste | 22–36 % | Wüste | – |
  | Steppe | 36–46 % | Ebene | 5 % |
  | Gemäßigt, nah am Wasser | 46–60 % | Grasland | 35 % |
  | Gemäßigt, im Inland | 46–60 % | Ebene | 20 % |
  | Taiga | 60–72 % | Ebene | 60 % |
  | Tundra | 72–86 % | Tundra | 10 % |
  | Eis | 86–100 % | Eis | – |

- **(entschieden)** Die Zonen unterscheiden sich **nur in der Farbe**. Spielmechanisch ist jede
  Zone eines der bestehenden Klimas (Spalte „Spielmechanik wie“): Bewegung, Bauten, Roden,
  Aufforsten und Gefecht bleiben gleich. Ein Wald im Regenwald, in der Taiga oder im
  gemäßigten Klima ist überall derselbe Wald, nur anders gefärbt.
- **(entschieden)** Tundra und Eis bekommen genug Platz. Auf Karten mit **Radius unter 21
  gibt es weder Tundra noch Eis.**
- Vorschlag:
  - Der Breitengrad wird am **Landradius** gemessen, nicht mehr am Radius der ganzen Karte
    (das behebt den Fehler oben): 0 % am Äquator, 100 % in der letzten Landreihe.
  - Bei Radius 21 sind das je Pol 3 Reihen Eis und 3 Reihen Tundra.
  - Unter Radius 21 wird die Skala gestaucht: Der Pol liegt dort, wo sonst die Tundra beginnt.
    Alle anderen Zonen bekommen dadurch etwas mehr Platz.
  - Die Grenzen zwischen den Zonen laufen wellig statt gerade, mit einzelnen Feldern der
    Nachbarzone davor.
  - Wüste liegt wie bisher nur im Inland (mindestens 2 Felder vom Wasser). An der Küste des
    Wüstengürtels liegt Steppe oder Savanne. Auf dem Trockenland wird der Wüstengürtel
    dadurch breit, bei Kontinenten gibt es mehr Küstensteppe.
- Der Waldanteil hängt neu an der Zone statt am Klima. Das ändert, wie viel Wald entsteht,
  aber nicht, was Wald bewirkt.

## Folgen

- Jedes Landfeld bekommt eine vierte Angabe neben Klima, Relief und Wald: die **Zone**. Sie
  dient nur der Darstellung, steht aber im Spielstand, weil sie aus dem Zufall der Karte
  entsteht. Die Version des Spielstands steigt (ADR 0003). Alte Spielstände bekommen die Zone
  aus ihrem Klima: Grasland wird „gemäßigt, nah am Wasser“, Ebene „gemäßigt, im Inland“ usw.
- Roden und Aufforsten ändern die Zone nicht.
- Die Gefechtsansicht liest weiter das Klima, nicht die Zone.
- `data/map_sizes/` entfällt. Neue Partie: Kartenart, Radius, Zahl der Bots, Spielmodus,
  Schwierigkeit, Seed. Werte der Kartenarten in `data/map_types/`, der Zonen in
  `data/terrain/zones/`, Farben in den Darstellungsdaten.
- Das Debug-Overlay zeigt Kartenart und Radius.
- Das Werkzeug für die 100 Bot-Partien wählt Kartenart und Radius statt einer Größe.
- `docs/spielmechanik.html` und `.pdf`, Abschnitte 2 und 13, werden mit der Umsetzung
  angepasst.

### Umsetzung in drei PRs, nacheinander (nicht gestapelt)

1. **Freier Radius:** Radius 14 bis 200, Spielerzahl, Meeresringe, Menü, Fehler beim
   Breitengrad.
2. **Kartenarten:** Kontinente, Trockenland, Binnenmeer.
3. **Klimazonen:** Zonen in der Simulation und im Spielstand, Farben in der Darstellung.

## Nachtrag 2026-11-30: Umsetzung der Kartenarten

Von Claude bei der Umsetzung ergänzt:

- **Startplätze nicht in der Kälte:** Seit es Eis und Tundra wirklich gibt, schob die Verteilung der Startplätze (so weit auseinander wie möglich) manche Spieler an die Pole. Gestartet wird jetzt nur bis Breitengrad 68 %, also vor der Tundra.
- **Kontinente wachsen gleichmäßig:** Immer der kleinste Kontinent, der noch wachsen kann, bekommt die nächste Platte. Sonst kesselte auf kleinen Karten ein Kontinent den anderen ein (zum Beispiel 238 gegen 27 Felder).
- **Binnenmeer:** etwa die Hälfte des Radius statt 40 %, damit es auf Radius 14 nicht zur Pfütze zerfällt.
- **Rand:** Die Küste wird erst aufgeraut, dann franst der Rand aus. Vorher füllte das Aufrauen den ausgefransten Rand teilweise wieder auf.
- Die Kartenart steht im Spielstand. Ältere Spielstände haben keine und werden als Kontinente angezeigt; ihre Karte bleibt, wie sie ist.

Werte in `data/map_types/*.tres` und `data/map_gen/default_map_gen.tres`.

## Nachtrag 2026-11-30: Umsetzung der Klimazonen

Von Claude bei der Umsetzung ergänzt:

- Die Zonen liegen als Daten in `data/terrain/zones/`, die Breitengrad-Bänder in `data/map_gen/default_map_gen.tres`. Jedes Band hat eine Zone nah am Wasser und eine im Inland. So entsteht die Steppe an der Küste des Wüstengürtels und das gemäßigte Grasland am Wasser.
- Die Grenzen der Bänder schwingen je Spalte der Karte bis zu 6 % nach Norden oder Süden, einzelne Felder bis 3 % weiter. Ab und zu bekommt ein Feld im Inland die Zone vom Wasser, aber nie umgekehrt: Wüste liegt deshalb nie direkt an der Küste.
- **Startplätze:** Ob man auf einer Zone starten darf, steht jetzt an der Zone (Tundra und Eis nein). Das ersetzt die Grenze von 68 % Breite aus dem Nachtrag zu den Kartenarten.
- **Wald:** Der Waldanteil steht an der Zone, nicht mehr am Klima. Wald im Regenwald, in der Savanne, der Steppe und der Taiga ist leicht anders getönt.
- **Spielstand:** Die Zone steht je Feld im Spielstand. Ältere Spielstände bekommen sie aus ihrem Klima.

## Nachtrag 2026-11-30: Breite der Zonen

Von Philipp entschieden: schmalere Wüsten, breitere Regenwälder und eine breitere gemäßigte Zone. Die Bänder sind jetzt:

| Zone | Breitengrad vorher | Breitengrad jetzt |
| --- | --- | --- |
| Regenwald | 0–10 % | 0–16 % |
| Savanne | 10–22 % | 16–26 % |
| Wendekreiswüste (Küste: Steppe) | 22–36 % | 26–33 % |
| Steppe | 36–46 % | 33–40 % |
| Gemäßigt | 46–60 % | 40–60 % |

Taiga, Tundra und Eis bleiben, wie sie sind.

## Nachtrag 2026-11-30: Trockenland, Binnenmeer und Flecken

Von Philipp entschieden:

- **Trockenland:** Es bekommt Seen und Flüsse. Das ersetzt „kein See“ aus Abschnitt B; Meer gibt es im Inneren weiter keines.
- **Klimazonen:** Sie sollen weniger gerade verlaufen und mehr abweichen, damit die Karte nicht gestreift aussieht.
- **Binnenmeer, Verbindungen:** Meerengen und Flüsse verbinden das Binnenmeer mit dem Außenmeer.
- **Binnenmeer, Ring:** Er wird ab einer bestimmten Größe nicht dicker, höchstens so dick wie bei Radius 21. Stattdessen bilden sich im Binnenmeer größere Inseln.

Von Claude umgesetzt:

- **Seen:** Sie sind 1 bis 4 Felder groß, auf allen Kartenarten mit Seen. Auf Trockenland gibt es 3 Flüsse je 100 Landfelder; sie dürfen in Seen münden.
- **Flecken im Breitengrad:** Ganze Flecken Land, etwa 6 Felder groß, liegen bis zu 12 % weiter nördlich oder südlich.
- **Feuchte Flecken:** Etwa ein Viertel des Landes fern vom Wasser gilt als feucht und trägt die Zone vom Wasser. Flussufer sind immer feucht, zum Beispiel als Steppe statt Wüste am Fluss.
- **Breite des Rings:** Bei Radius 21 ist er etwa 11 Felder breit. Darüber wächst das Binnenmeer, und das Ufer schwingt weniger weit aus, damit der schmale Ring nicht zerfällt.
- **Große Inseln:** 35 % des dazugewonnenen Meeres werden große Inseln mit mindestens 15 Feldern. Spieler starten nur außerhalb des Binnenmeers; neutrale Städte dürfen auf den Inseln stehen.
- **Meerengen:** eine je 21 Felder Radius, ein bis zwei Felder breit, leicht gewunden.
- **Flüsse zum Außenmeer:** einer je 14 Felder Radius, je höchstens 6. Sie laufen an Feldkanten vom Ufer des Binnenmeers zum Außenmeer, auf einem kürzesten Weg mit zufälligen Kosten, damit sie sich schlängeln.

Werte in `data/map_types/*.tres` und `data/map_gen/default_map_gen.tres`.
