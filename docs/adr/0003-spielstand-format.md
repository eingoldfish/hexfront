# ADR 0003 – Format und Versionierung der Spielstände

- **Status:** Angenommen
- **Datum:** 2026-11-16
- **Entschieden von:** Philipp

## Kontext

Partien sind lang, wie bei Civilization, und Spielstände müssen auch nach Updates weiter laden.
Ein Update kann neue Felder bringen, Werte umbenennen oder das Balancing ändern.
Spielstände könnten später auch geteilt werden, etwa für Fehlerberichte.

## Optionen

| Option | Vorteil | Nachteil |
| --- | --- | --- |
| A: Godot-Resource (`.tres`/`.res` über `ResourceSaver`) | wenig Code | Beim Laden können eingebettete Skripte ausgeführt werden, ein Sicherheitsrisiko bei fremden Dateien. Außerdem eng an Klassennamen und -struktur gekoppelt, Migrationen sind schwer. |
| B: nur Seed + Command-Log | sehr klein, Replays gratis | Jede Regel- oder Balancing-Änderung verändert alte Partien. Das Laden langer Partien wird langsam. |
| C: JSON-Schnappschuss mit Versionsnummer und Migrationen | lesbar, sicher, gut testbar, unabhängig von Klassennamen | eigener Serialisierungscode |

## Entscheidung

**Option C: JSON-Schnappschuss des `GameState`.**

- **Speicherort:** `user://saves/<name>.save`
  - Inhalt ist komprimiertes JSON (`FileAccess.open_compressed`, Zstd).
  - Zusätzlich gibt es ein Autosave zu Beginn jeder Runde des Spielers.
- **Kopf jeder Datei:**
  - `save_version` (int): beginnt bei 1 und wird bei jeder inkompatiblen Formatänderung erhöht.
  - `game_version`: Spielversion beim Speichern, nur zur Information.
  - `seed`: als **String**. Godots JSON-Parser liefert Zahlen als `float`, ein 64-Bit-Seed würde dabei Stellen verlieren.
- **Ganzzahlen:**
  - Alle Spielwerte werden beim Laden ausdrücklich in `int` zurückgewandelt.
  - Für größere Zahlen als 2^53 gilt dieselbe String-Regel wie beim Seed.
- **Migrationen:**
  - Je Versionsschritt gibt es eine Funktion `migrate_vN_to_vN1(data: Dictionary) -> Dictionary` in `src/main/save/`.
  - Beim Laden laufen die Migrationen nacheinander bis zur aktuellen Version.
  - Ältere Versionen werden nie verworfen.
- **Serialisierung:**
  - Jede Sim-Klasse hat `to_dict() -> Dictionary` und `static from_dict(data: Dictionary)`.
  - Gespeichert werden keine Godot-Objekte, nur Dictionaries, Arrays, Strings, Zahlen und Bools.
  - Inhalte aus `data/` (Einheiten, Techs …) werden über ihre ID referenziert, nicht eingebettet.
- **Command-Log:**
  - Das Log der Partie kann optional mitgespeichert werden, für Debugging und Fehlerberichte.
  - Zum Laden wird es nicht gebraucht.

## Folgen

- Test für einen Durchlauf: Speichern, Laden, erneut speichern. Beide Ergebnisse müssen gleich sein.
- Zu jeder veröffentlichten `save_version` liegt ein Beispiel-Spielstand unter `tests/fixtures/saves/`.
  - Ein Test lädt alle Beispiele mit der aktuellen Version.
  - Diese Dateien werden nie gelöscht.
- Neue Felder im `GameState` brauchen einen Standardwert beim Laden oder eine Migration.

## Nachtrag 2026-11-16: Version 1 bis zum ersten Release offen

Entscheidung von Philipp beim Einbau der Weltkarte:

- Solange kein Release veröffentlicht ist, darf das Format von `save_version` 1 direkt geändert werden. Dabei wird der Beispiel-Spielstand neu erzeugt.
- Migrationen und die Regel „Beispieldateien nie löschen“ gelten ab der ersten Version, die Spieler erhalten. Das ist spätestens der interne Test in der Play Console (Phase 6).
- Ein Spielstand mit höherer `save_version` als bekannt wird mit einer klaren Meldung abgelehnt und nicht halb geladen.
