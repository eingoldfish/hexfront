# Änderungen am Konzept

`docs/konzept.pdf` und `docs/roadmap.pdf` sind der Stand vom 16.11.2026. Diese Datei hält fest,
welche Teile davon nicht mehr gelten. Bei Widerspruch gelten die ADRs in `docs/adr/`.

## 2026-11-17: Ein Zeitalter statt mehrerer Epochen (ADR 0011)

Das Spiel spielt in einem einzigen Zeitalter mit dem technologischen Stand von etwa 1750 bis
1850. Es gibt Pistolen und Musketen, Kavallerie, Kanonen, Segelschiffe, danach Dampfschiffe,
Züge und Gleise. Es gibt keine Maschinengewehre, Panzer, Autos und Flugzeuge.

### Überholt in `docs/konzept.pdf`

| Stelle | Was dort steht | Was jetzt gilt |
| --- | --- | --- |
| Kurzbeschreibung | Zeitspanne vom Ersten Weltkrieg bis in eine fiktive Zukunft | Ein Zeitalter, etwa 1750 bis 1850, im Spiel ohne Jahreszahlen |
| Rundensystem, Ausbildungszeiten | Beispiel „3 Runden für einen Panzer“ | Ausbildungszeiten bleiben. Panzer gibt es nicht. |
| Entwicklungsbaum | Start im Ersten Weltkrieg, sechs Epochen bis ferne Zukunft | Ein Baum mit rund 20 Technologien innerhalb des einen Zeitalters. Dampfschiffe setzen Segelschiffe voraus. |
| Entwicklungsbaum, Epochenliste | Maschinengewehre, Panzer, Flugzeuge, Raketen, Drohnen, Robotik | Entfällt vollständig |
| Spielmodus | Partien lang wie bei Civilization, Startepoche wählbar | 60 bis 90 Minuten auf der mittleren Karte. Keine Startepoche. |
| Entscheidung 5 (Epochenumfang und Partielänge) | Lange Partien, Startepoche wählbar | Ersetzt durch ADR 0011, Frage d |
| Weltkarte, Infrastruktur | Nur Wege | Dazu Gleise als zweite Stufe der Wege und Schiffe auf dem Wasser |

### Überholt in `docs/roadmap.pdf`

| Stelle | Was dort steht | Was jetzt gilt |
| --- | --- | --- |
| Kurzfazit | „danach Tiefe, dann weitere Epochen“ | Keine weiteren Epochen |
| Phase 2 | Drei Einheiten der Epoche 1: Infanterie, Maschinengewehr, Artillerie | Infanterie, Kavallerie, Artillerie |
| Phase 3 | „Spielkreislauf Epoche 1“, kleiner Entwicklungsbaum der Epoche 1 | Spielkreislauf mit dem einen Baum des Spiels. Dazu der Transport von Armeen über Wasser. |
| Phase 4 | Fernwaffen im Gefecht und auf der Karte | Bleibt, als Beschuss durch Artillerie und Schiffe |
| Phase 5 | Epochen 2 und 3, wählbare Startepoche | Entfällt. Neu: Seefahrt (Kriegsschiffe, Küstenbeschuss, berechnete Seegefechte) und Eisenbahn, Abschluss des Baums, Balancing |
| Nach Phase 6 | Epochen 4–6 als Updates | Entfällt. Denkbar später: selbst spielbare Seegefechte (eigenes ADR) |
| Review-Gates | „Kampfformel … Balance aller Epochen hängt daran“ | Es gibt nur ein Zeitalter |
| Risiken, Umfang | „sechs Epochen und vier Systeme sind ein Mehrjahresprojekt“ | Der Umfang ist deutlich kleiner: ein Satz Truppen, ein Baum, ein Art-Set |

### Weiterhin gültig

Hex-Weltkarte mit Seed, Rundensystem, Armeen aus mehreren Truppen, Fog of War, Echtzeit-Gefecht
mit Pause, Auto-Resolve, Städte und Moral, Diplomatie, 3–4 feste Rohstoffe, offline gegen Bots,
keine Story, die Plattform-Reihenfolge Android, iOS, Laptop und alle Architektur-Grundsätze.
