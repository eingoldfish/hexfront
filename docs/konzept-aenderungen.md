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
| Phase 2 | Drei Einheiten der Epoche 1: Infanterie, Maschinengewehr, Artillerie | Infanterie, Kavallerie, Artillerie. Phase 2 wird neu begonnen (siehe unten). |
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

## 2026-11-17: Phase 2 wird neu begonnen

Philipp hat den Code auf den Stand vor Phase 2 zurückgesetzt. Der erste Gefechts-Prototyp liegt
unter dem Tag `phase-2-prototyp` und ist nicht mehr Teil von `main`.

Für den Neustart gilt, abweichend von der Roadmap:

- **Reihenfolge:** zuerst Oberfläche, Gefechts-Prototyp und funktionierende Spiellogik. Grafik, Balancing und weitere Truppen kommen später. Balance ist bis dahin nicht wichtig.
- **Erweiterbarkeit:** Neue Truppen, auch mit neuen Funktionen, sollen sich später leicht hinzufügen lassen.
- **Gefecht:** eine größere, prozedural erzeugte Umgebung nach Richtlinien aus dem Kartenfeld (zum Beispiel Fluss oder Wald auf einer Seite), dazu Kleinteile wie einzelne Bäume und Steine, Höhe nur in Stufen wie bei Thronefall (Hochflächen mit Wänden, dazu Aufgänge wie Schrägen oder Serpentinen). Die Ansicht ist schräg von oben in 3D, mit Wischen und Zoomen wie auf der Weltkarte.

- **Figuren handeln einzeln:** Jede Figur einer Truppe bewegt sich einzeln und entscheidet selbst. Der Spieler kann Figuren, ganze Truppen oder alle Figuren einer Truppenart auf Gegner ansetzen oder an Orte schicken. Das Konzept beschreibt Truppen noch als Gruppen, die nur als Ganzes gesteuert werden.
- **Auto-Resolve rechnet, statt zu simulieren:** eine einfache Rechnung aus Zahl, Stärken und Schwächen der Truppen mit etwas Zufall. Sie muss nicht dasselbe ergeben wie ein gespieltes Gefecht.

Diese Punkte werden mit den ADRs 0012 bis 0017 festgehalten. Philipp hat sie am 2026-11-17 angenommen.

## 2026-11-17: Truppen werden einzeln produziert, Armeen stellt der Spieler zusammen

Klarstellung von Philipp für das fertige Spiel (Umsetzung ab Phase 3):

- Eine Stadt produziert jeweils **eine Truppe einer Truppenart** (ein Bataillon): nur Kavallerie, nur Artillerie oder nur Infanterie.
- **Armeen stellt der Spieler selbst zusammen.** Auf einem Feld steht zum Beispiel zuerst nur Kavallerie. Kommt eine Artillerie-Truppe dazu, wird daraus eine Armee aus Kavallerie und Artillerie.
- Eine Armee kann also aus einer einzigen Truppe bestehen oder aus einer beliebigen Mischung bis zur Höchstzahl an Truppen.

Folgen für die Technik, die schon jetzt gelten:

- Gefecht, Auto-Resolve, Auswahl-Knöpfe und Bots dürfen keine feste Zusammensetzung einer Armee annehmen.
- Das Zusammenlegen und Aufteilen von Armeen und die Produktion in Städten brauchen eigene Commands und ein ADR in Phase 3 (Kosten, Grenzen, Bedienung).
- Die gemischte Startarmee im Prototyp ist nur zum Testen da.

## 2026-11-17: Phase 2 abgenommen

Philipp hat den Gefechts-Prototyp auf dem Handy getestet und Phase 2 abgenommen. Der Stand liegt als Branch `stand/start-phase-3` vor.

Aus den ADRs 0012 bis 0017 bewusst noch offen, als Verfeinerungen für später:

- Serpentinen als zweite Form des Aufgangs und ein Weg durch die Gefechtsumgebung (ADR 0014)
- ein Vorteil für die höhere Seite im Gefecht (ADR 0014, D3)
- Pfeile am Bildschirmrand für Truppen außerhalb des Bildes (ADR 0013, G)
- ein Anführer-Bot, der dem Gegner im Gefecht Befehle gibt, und feineres Verhalten der Figuren (ADR 0017)
- Bodentexturen und animierte Figuren, sobald die Grafik drankommt (ADR 0006)

## 2026-11-18: Schiffe kämpfen nur gegen Schiffe, Städte bekommen Befestigungen

Entscheidungen von Philipp zu den offenen Punkten für Phase 3:

- **Schiffe und Land kämpfen nicht miteinander.** Schiffe kämpfen nur gegen andere Schiffe auf dem Wasser. Sie greifen keine Truppen an Land an, und Truppen an Land greifen keine Schiffe an. Der Küstenbeschuss aus ADR 0011 (Phase 5) entfällt damit vorerst.
- **Seegefechte werden vorerst berechnet.** Ein hineingezoomtes Seegefecht wie an Land kommt vielleicht später.
- **Eine gelandete Armee sitzt fest,** bis sie wieder einen Hafen hat. Das ist gewollt.
- **Städte lassen sich befestigen,** zum Beispiel mit einer Verteidigungsmauer. Die Einzelheiten des Stadtgefechts werden später festgelegt.
- **Alle Spieler starten gleich.** Später vielleicht drei Zivilisationen zur Wahl, die schon anderes erforscht haben und mit anderen Truppen beginnen.

## 2026-11-18: ADRs 0018 bis 0024 für Phase 3 angenommen

Philipp hat die Fragen zu Phase 3 beantwortet und alle übrigen Vorschläge angenommen. Jedes ADR hat einen Abschnitt „Entscheidung“, der gilt. Die wichtigsten Abweichungen vom Konzept und von ADR 0011:

- **Städte wachsen über Population.** Bauten im Gebiet lassen sie wachsen, der Ausbau kostet Holz und Eisen, bei jedem Ausbau wählt der Spieler eine Verbesserung (ADR 0018).
- **Rohstoffe kommen aus Bauten im Gebiet,** nicht automatisch aus dem Gelände. Roden und Aufforsten ändern das Kartenfeld (ADR 0019).
- **Sechs Zweige im Entwicklungsbaum und deutlich mehr als 20 Technologien** statt drei Zweigen mit rund 20. Technologien werden mit mehr Städten teurer (ADR 0021).
- **Schiffe gibt es nur über einen Hafen** (ADR 0022).
- **Zwei Spielmodi,** mehrere gespeicherte Partien und Schwierigkeitsstufen (ADR 0023).

Die ganze Spielmechanik steht in `docs/spielmechanik.pdf`.

## 2026-11-19: Phase 3 umgesetzt

Alle neun Schritte von Phase 3 sind umgesetzt: Städte, Einnahme und Miliz, Rohstoffe und Bauten, Stadtausbau, Produktion und Armeen, Entwicklungsbaum, Hafen und Schiff, Sieg mit Hauptmenü und Spielständen, Bot und Schwierigkeitsstufen. Die Abnahme auf dem Handy steht aus.

Während der Umsetzung hat Philipp weitere Regeln entschieden. Sie stehen als Nachträge in den ADRs 0018, 0021, 0022, 0023 und 0024:

- mehr Land und mehr Städte auf der Karte, größere Zugweite
- je Feld nur eine Sache pro Zug
- Stadtausbau: erst ausbauen, dann die Verbesserung wählen; Ausbau ohne Ende; Stadtmauer als Verbesserung; die ersten zwei Ausbauten ohne Eisen
- höhere Sichtweite auf Gebirge
- Hafen als Bau auf einem Küstenfeld; wer ein Seegefecht verliert, geht mit dem Schiff unter
- Bauten werden einzeln ausgebaut, die Technologie erlaubt nur die Stufe
- Schwierigkeitsstufen ändern Einkommen und Vorsicht der Bots

Der vollständige Stand aller Regeln steht in `docs/spielmechanik.pdf`.

## 2026-11-19: Polieren nach Phase 3

- Gebirge und Hochgebirge gibt es nur noch in wenigen, schmalen Gebirgsketten (2 bis 4 auf einer mittleren Karte, höchstens 3 Felder breit). Nachtrag in ADR 0005.
- Felder sind auch auf Hügeln der Ebene und in der Wüste an einem Fluss möglich. Neue Bauten Schmiede und Windmühle fördern Minen und Felder daneben. Nachtrag in ADR 0019.
- Wege baut man im Gebiet einer eigenen Stadt auch ohne Armee, auf flachem Land und Hügeln, neben Bauten und Wald. Nachtrag in ADR 0019.
- Bauten lassen sich für 1 Gold abreißen, das Feld ist ab der nächsten Runde wieder frei. Nachtrag in ADR 0019.
- Neuer Bau Fischerei auf Wasserfeldern im Stadtgebiet. Nachtrag in ADR 0019.
- Um die Karte liegen 2, 3 oder 4 Ringe offenes, befahrbares Meer; das Land franst zum Rand hin aus und trägt dort keine Städte; hinter der Karte geht das Tiefsee-Blau ohne Kante weiter. Nachtrag in ADR 0005.
- Bedienung der Weltkarte aufgeräumt (Menü-Symbol, Debug-Untermenü, Leiste unten in der Mitte), Standard-Neigung der Kamera 40°, niedrige Wolken. Phase 3 und das Polieren sind auf dem Handy abgenommen; offen sind die 100 Bot-Partien. Stand in `docs/spielmechanik.pdf`, Abschnitt 15 und 18.
