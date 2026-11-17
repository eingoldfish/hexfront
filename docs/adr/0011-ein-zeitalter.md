# ADR 0011 – Ein Zeitalter statt mehrerer Epochen

- **Status:** Angenommen
- **Datum:** 2026-11-17
- **Entschieden von:** Philipp

> **Hinweis vom 2026-11-17:** Nach dieser Entscheidung hat Philipp den Code auf den Stand vor
> Phase 2 zurückgesetzt. Die Konzeptänderung selbst gilt weiter. Die Abschnitte „Auswirkungen
> auf den bestehenden Code“ und „Auswirkungen auf das Gefecht“ beschreiben den Gefechts-Prototyp,
> den es im Repository nicht mehr gibt. Er liegt unter dem Tag `phase-2-prototyp`. Die ADRs 0009
> und 0010, auf die dieser Text verweist, wurden mit zurückgenommen und werden für den Neustart
> von Phase 2 neu geschrieben.

## Kontext

Philipp ändert das Spielkonzept grundlegend: Das Spiel spielt nicht mehr vom Ersten Weltkrieg
bis in eine ferne Zukunft, sondern in **einem** Zeitalter mit dem technologischen Stand des
18. Jahrhunderts. Ziel ist, dass Partien schneller vorbei sind.

Vorgaben:

- **Gibt es:** Pistolen und Musketen als Infanteriebewaffnung, Segelschiffe, Dampfschiffe erst nach der Erforschung der Segelschiffe, Züge und Gleise.
- **Gibt es nicht:** Maschinengewehre, Panzer, Autos, Flugzeuge.
- Der Entwicklungsbaum bleibt, verläuft aber nur innerhalb dieses einen Zeitalters.

### Was sich gegenüber dem bisherigen Konzept ändert

| Stelle | Bisher | Neu |
| --- | --- | --- |
| Konzept, Kurzbeschreibung | Zeitspanne vom Ersten Weltkrieg bis in eine fiktive Zukunft | Ein Zeitalter, technologischer Stand des 18. Jahrhunderts |
| Konzept, Entwicklungsbaum | Sechs Epochen von 1914 bis ferne Zukunft | Ein Baum innerhalb eines Zeitalters |
| Konzept-Entscheidung 5 | Lange Partien wie bei Civilization, Startepoche wählbar | Kürzere Partien, keine Startepoche (siehe Frage d) |
| Konzept, Rundensystem | Beispiel „3 Runden für einen Panzer“ | Ausbildungszeiten bleiben, die Beispiele ändern sich |
| Konzept, Weltkarte | Keine Schiffe, nur Wege | Schiffe und Gleise kommen dazu (Fragen b und c) |
| Roadmap, Phase 2 | Infanterie, Maschinengewehr, Artillerie | Truppen des neuen Zeitalters (Frage e) |
| Roadmap, Phase 3 | „Spielkreislauf Epoche 1“, kleiner Baum der Epoche 1 | Spielkreislauf mit dem einen Baum |
| Roadmap, Phase 5 | Epochen 2 und 3, wählbare Startepoche | Entfällt in dieser Form (siehe „Roadmap“) |
| Roadmap, nach Release | Epochen 4–6 als Updates | Entfällt |

Unverändert bleiben: Hex-Weltkarte, Rundensystem, Armeen, Fog of War, Echtzeit-Gefecht mit
Pause, Auto-Resolve, Städte und Moral, Diplomatie, 3–4 Rohstoffe, offline gegen Bots, keine Story.

## Auswirkungen auf den bestehenden Code (Phase 0–2)

Die Architektur trägt die Änderung, weil Inhalte Daten sind (Architekturregel 6). Kein Teil der
Simulation kennt Epochen.

### Bleibt unverändert

- Hex-Mathematik, Pfadsuche, `GameRng`, Commands und Ereignisse, Speichern und Laden
- Kartengenerator, Gelände, Fog of War, Wege, Bewegung nach Spielerwissen
- Bots, Zugablauf, Debug-Werkzeuge
- Gefechts-Simulation (`BattleSim`, Arena, Gefechts-KI, Auto-Resolve), Anbindung an die Weltkarte, Gefechtsansicht und ihre Steuerung

### Muss angepasst werden

| Stelle | Änderung |
| --- | --- |
| `data/units/` | Infanterie und Artillerie bekommen Werte des neuen Zeitalters. Das Maschinengewehr entfällt, eine neue dritte Truppenart kommt dazu (Frage e). |
| `data/rules/army_rules.tres` | Startarmee ohne Maschinengewehr |
| `src/sim/combat/battle_sim.gd` | Heute schießt jede Waffe mit Flächenwirkung über Wald hinweg. Kanonen des 18. Jahrhunderts brauchen freie Sicht. Das wird ein eigener Wert der Truppenart (Frage g). |
| `src/view/battle/procedural_battle_visual_set.gd` | Platzhalter für die Waffe der neuen Truppenarten statt für das MG |
| Balance-Tests in `tests/sim/combat/` | Der Kreis „Infanterie schlägt Artillerie, MG schlägt Infanterie, Artillerie schlägt MG“ wird durch den neuen Kreis ersetzt. Die Werte werden neu eingestellt. |
| Tests mit `machine_gun` | Sechs Testdateien nennen das MG und werden umgestellt. |
| `CLAUDE.md` | Projektbeschreibung, Regel 6, Ordnerstruktur, Glossar |
| ADR 0010 | Rollentabelle und Werte bekommen einen Nachtrag. Ablauf der Salve und „eine Simulation für beide Wege“ bleiben. |

Die Kennungen `infantry` und `artillery` bleiben, damit Spielstände und Tests nicht ohne Not
brechen. Vor dem ersten Release darf das Speicherformat ohnehin direkt geändert werden
(Nachtrag zu ADR 0003).

### Fällt weg

- `data/units/machine_gun.tres`
- Der leere Ordner `data/eras/` und der Glossar-Eintrag `Era`
- Die geplante Wahl der Startepoche

### Kommt neu dazu (noch kein Code)

- Wasserbewegung und Schiffe auf der Weltkarte (Frage b)
- Gleise (Frage c)
- Der Entwicklungsbaum bekommt Abhängigkeiten wie „Dampfschiff setzt Segelschiff voraus“. Das war für Phase 3 ohnehin vorgesehen.

## Auswirkungen auf das Gefecht

Der Gefechts-Prototyp ist auf den Ersten Weltkrieg zugeschnitten. Durch Musketen statt
Maschinengewehren ändert sich Folgendes:

| Thema | Erster Weltkrieg (heute) | 18. Jahrhundert |
| --- | --- | --- |
| Feuerrhythmus | Infanterie schießt alle 1,5 s, das MG alle 0,3 s | Musketen laden lange nach: wenige, schwere Salven. Das bildet der vorhandene Wert `fire_interval` ab. |
| Reichweite | 15 bis 50 m in der Arena | Musketen treffen nur auf kurze Entfernung. Gefechte rücken enger zusammen. Der vorhandene Abzug für große Entfernung passt dazu. |
| Flächensperre | Das MG hält offene Flächen | Entfällt. Diese Rolle gibt es nicht mehr. |
| Nahkampf | Kommt nicht vor | Bajonett und Säbel gehören dazu. Ohne neue Regel abbildbar: eine „Waffe“ mit sehr kurzer Reichweite. |
| Kavallerie | Gibt es nicht | Schnelle Truppe für den Nahkampf, naheliegender Ersatz für das MG (Frage e) |
| Artillerie | Schießt im Bogen über Hindernisse, großer Mindestabstand | Kanonen schießen direkt und brauchen Sicht. Der Mindestabstand schrumpft oder entfällt (Frage g). |
| Aufbauzeit | MG und Artillerie | Nur noch Artillerie (Abprotzen) |
| Deckung | Wald halbiert die Trefferchance | Bleibt. Für Kavallerie könnte Wald zusätzlich bremsen (später). |

**Vorgeschlagener neuer Kreis:**

- Infanterie schlägt Kavallerie: Die Salve trifft die anreitende Kavallerie.
- Kavallerie schlägt Artillerie: Sie ist schnell heran, und die Geschütze sind im Nahkampf wehrlos.
- Artillerie schlägt Infanterie: Sie trifft die dichten Reihen aus der Ferne.

Der Ablauf der Salve aus ADR 0010 reicht dafür aus. Typische Mechaniken der Zeit wie
Sturmangriff-Bonus, Karree gegen Kavallerie oder Flucht bei gebrochener Moral sind möglich,
aber nicht nötig, um den Prototyp umzustellen (Frage f).

Die Konzept-Entscheidungen 4, 12 und 14 (Fernwaffen über Feldgrenzen und auf der Karte) passen
auch ins neue Zeitalter, etwa als Beschuss durch Artillerie oder Schiffe. Sie bleiben wie
geplant ein Thema für Phase 4.

## Auswirkungen auf die Roadmap

| Phase | Bisher | Neu |
| --- | --- | --- |
| 0 Fundament | fertig | unverändert |
| 1 Weltkarte | fertig | unverändert |
| 2 Gefechts-Prototyp | Infanterie, MG, Artillerie | Dazu kommt ein Schritt: Truppen auf das neue Zeitalter umstellen und neu einstellen. Das Go/No-Go bezieht sich auf die umgestellten Truppen. |
| 3 Spielkreislauf | Städte, Rohstoffe, kleiner Baum der Epoche 1, Bot v1 | Wie geplant, aber der Baum ist der eine Baum des Spiels. Er wird nach der Ziel-Partielänge bemessen (Frage d). |
| 4 Strategische Tiefe | Diplomatie, Moral, Fernwaffen, Bot v2 | Unverändert. Fernwaffen werden zu Artillerie- und Schiffsbeschuss. |
| 5 Epochen 2 und 3 | Neue Einheiten und Technologien je Epoche, wählbare Startepoche | **Entfällt.** An ihre Stelle tritt „Seefahrt und Eisenbahn“ (Fragen b und c) samt Abschluss des Baums und Balancing. |
| 6 Android-Release | Einführung, Einstellungen, Performance, Play Store | Unverändert, rückt zeitlich näher |
| 7 iOS, 8 Laptop | Portierungen | Unverändert |
| Danach | Epochen 4–6 als Updates | **Entfällt.** |

Der Umfang sinkt deutlich: Statt Inhalten für drei bis sechs Epochen gibt es einen Satz
Truppen, einen Baum und ein Art-Set.

## Offene Fragen

### a) Genauer Zeitraum

Musketen gehören ins 18. Jahrhundert. Die erste Dampflokomotive fuhr 1804, die erste
öffentliche Eisenbahn 1825, Dampfschiffe wurden ab etwa 1807 praktisch nutzbar. Züge und
Dampfschiffe liegen also im 19. Jahrhundert.

1. **Streng 18. Jahrhundert (1700–1800).** Historisch sauber, aber ohne Züge und Dampfschiffe. Widerspricht den Vorgaben.
2. **Etwa 1750 bis 1850.** Der Baum beginnt mit Linieninfanterie, Segelschiffen und Wegen und endet mit früher Eisenbahn und Dampfschiffen. Infanterie schießt durchgehend mit Vorderladern. Maschinengewehre (ab 1862), Autos, Panzer und Flugzeuge liegen sicher außerhalb.
3. **Ohne Jahreszahlen.** Das Spiel nennt nur „Zeitalter der Musketen“ und ordnet Technologien frei an.

**Empfehlung: Option 2 als Rahmen, im Spiel ohne Jahreszahlen.** Der Rahmen 1750–1850 gibt
klare Antworten, was hineingehört. Da es keine Story gibt, muss das Spiel selbst keine Daten
nennen.

### b) Seefahrt

Die Karte hat schon flaches und tiefes Wasser, aber nichts kann es befahren. Bots auf Inseln
sitzen heute fest.

1. **Keine Schiffe zum Release.** Am wenigsten Arbeit. Kontinente bleiben getrennt, und die Vorgabe „Segelschiffe“ ist nicht erfüllt.
2. **Nur Transport.** Eine Armee schifft sich an der Küste ein und fährt als Schiff über Wasser. Segelschiffe befahren zuerst flaches Wasser, später tiefes. Dampfschiffe sind schneller. Keine Seegefechte.
3. **Transport und Kriegsschiffe.** Zusätzlich Flotten, die Schiffe angreifen und Küsten beschießen. Seegefechte werden nur berechnet, es gibt keine Echtzeit-Ansicht auf See.
4. **Volle Seefahrt.** Wie 3, dazu eine eigene Echtzeit-Seeschlacht. Das wäre ein zweiter Gefechts-Prototyp.

**Empfehlung: Option 3, in zwei Schritten.** Der Transport kommt in Phase 3, weil ohne ihn
Karten mit mehreren Kontinenten nicht spielbar sind. Kriegsschiffe und Küstenbeschuss kommen
in der neuen Phase 5. Seegefechte bleiben berechnet.

### c) Züge

1. **Nur Infrastruktur.** Gleise sind eine zweite Stufe der Wege (ADR 0008): teurer, erst nach Forschung, deutlich schnellere Bewegung von Gleisfeld zu Gleisfeld. Keine Zug-Einheiten.
2. **Eigene Einheiten.** Züge fahren auf Gleisen und laden Armeen ein und aus. Mehr Verwaltung pro Runde, schwer für Bots.
3. **Bahnhöfe.** Armeen reisen in einem Zug zwischen verbundenen Städten mit Bahnhof.

**Empfehlung: Option 1.** Sie passt zu den Wegen, braucht keine neue Bedienung auf dem Handy
und beschleunigt Partien. Option 3 lässt sich später darauf aufbauen. Der Zeitpunkt wäre die
neue Phase 5.

### d) Ziel-Partielänge

Sie bestimmt Kartengrößen, Größe des Baums und Forschungstempo.

1. **Kurz: 30 bis 45 Minuten** auf der kleinen Karte, etwa 30 Runden, Baum mit rund 12 Technologien.
2. **Mittel: 60 bis 90 Minuten** auf der mittleren Karte, etwa 50 bis 60 Runden, Baum mit rund 20 Technologien.
3. **Lang: mehrere Stunden** wie bisher geplant.

**Empfehlung: Option 2 als Maß für die mittlere Karte.** Die kleine Karte landet dann bei
rund 45 Minuten, die große bei gut zwei Stunden. Der Baum hätte etwa 20 Technologien in drei
Zweigen (Militär, Wirtschaft, Infrastruktur und Seefahrt). Eine Partie soll enden, kurz
nachdem jemand den Baum weitgehend erforscht hat. Gefechte selbst zu spielen verlängert eine
Partie spürbar, deshalb bleibt Auto-Resolve wichtig.

### e) Dritte Truppenart im Prototyp

Das MG entfällt. Damit der Kreis aus drei Truppenarten bleibt:

1. **Kavallerie.** Schnell, Nahkampf, stark gegen Artillerie. Ergibt den oben beschriebenen Kreis.
2. **Leichte Infanterie (Jäger).** Größere Reichweite, weniger Figuren. Unterscheidet sich weniger deutlich.
3. **Nur zwei Truppenarten** im Prototyp.

**Empfehlung: Option 1.**

### f) Neue Gefechtsmechaniken

1. **Keine neuen Regeln.** Nahkampf entsteht durch sehr kurze Reichweite. Der Prototyp ist schnell umgestellt.
2. **Sturmangriff und Karree.** Kavallerie richtet im Anritt mehr Schaden an, Infanterie kann sich dagegen aufstellen.
3. **Moral.** Trupps fliehen, statt bis zur letzten Figur zu kämpfen.

**Empfehlung: Option 1 jetzt.** Über 2 und 3 entscheiden wir nach dem Handy-Test der
umgestellten Truppen in einem eigenen ADR, weil sie den Ablauf des Gefechts ändern.

### g) Brauchen Kanonen freie Sicht?

1. **Ja.** Kanonen schießen direkt. Wald zwischen Geschütz und Ziel schützt. Passt zur Zeit und macht Gelände wichtiger.
2. **Nein, wie heute.** Artillerie schießt über Wald hinweg.

**Empfehlung: Option 1.** Eine spätere Technologie (Haubitze oder Mörser) kann den Bogenschuss
zurückbringen.

## Entscheidung

Philipp hat am 2026-11-17 entschieden:

| Frage | Entscheidung |
| --- | --- |
| a) Zeitraum | **Option 2:** Rahmen etwa 1750 bis 1850, im Spiel ohne Jahreszahlen. Maßgeblich ist, dass alle Vorgaben hineinpassen: Pistolen und Musketen, Segelschiffe, danach Dampfschiffe, Züge und Gleise. |
| b) Seefahrt | **Option 3 mit Ausblick auf Option 4:** Transport in Phase 3, Kriegsschiffe und Küstenbeschuss in der neuen Phase 5, Seegefechte zunächst berechnet. **Später sollen Seegefechte auch selbst spielbar sein.** Der Zeitpunkt ist offen und bekommt ein eigenes ADR. |
| c) Züge | **Option 1:** nur Infrastruktur. Gleise sind eine zweite Stufe der Wege. |
| d) Partielänge | **Option 2:** 60 bis 90 Minuten auf der mittleren Karte, Baum mit rund 20 Technologien. |
| e) Dritte Truppenart | **Option 1:** Kavallerie statt Maschinengewehr. **Weitere Truppenarten kommen später über den Entwicklungsbaum dazu.** |
| f) Neue Gefechtsmechaniken | **Option 1:** jetzt keine. Sturmangriff, Karree und Moral später per eigenem ADR. |
| g) Kanonen und Sicht | **Option 1:** Kanonen brauchen freie Sicht. |

Folgerungen für die Architektur:

- **Seegefechte:** Die Gefechts-Simulation soll so bleiben, dass eine zweite Art von Arena (Wasser) und Schiffe als Trupps möglich sind. Das ist heute der Fall, weil Arena und Truppenwerte Daten sind.
- **Mehr Truppenarten:** Sie kommen als Daten in `data/units/` dazu und werden über den Entwicklungsbaum freigeschaltet (Phase 3). Zielklassen und Wirkung sind schon frei erweiterbar.

## Folgen

- `CLAUDE.md` wird angepasst: Projektbeschreibung, Glossar und alle Verweise auf Epochen.
- Die Truppen im Gefechts-Prototyp werden auf das neue Zeitalter umgestellt und neu eingestellt.
- `docs/konzept-aenderungen.md` hält fest, welche Teile von `docs/konzept.pdf` und `docs/roadmap.pdf` durch dieses ADR überholt sind.
- Alles zusammen in einem eigenen Branch mit PR.
