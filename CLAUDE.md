# CLAUDE.md – Hexfront (Sandhuber Interactive)

Rundenbasiertes 4X-Strategiespiel auf einer prozedural generierten Hex-Weltkarte (Vorbild Polytopia).
Gefechte wechseln in eine hineingezoomte Echtzeit-Ansicht mit Pause (Vorbild Thronefall, Low-Poly-Stil).
Ein einziges Zeitalter mit dem technologischen Stand von etwa 1750 bis 1850 (ADR 0011):
Musketen, Kavallerie, Kanonen, Segelschiffe, später Dampfschiffe und Eisenbahn.
Keine Maschinengewehre, Panzer, Autos oder Flugzeuge. Keine Story, offline gegen Bots.

- Konzept: `docs/konzept.pdf` · Roadmap: `docs/roadmap.pdf` · Entscheidungen: `docs/adr/`
- Alle Regeln der Spielmechanik in einem Dokument: `docs/spielmechanik.pdf` (Quelle `docs/spielmechanik.html`). Bei jeder Entscheidung zur Spielmechanik mit aktualisieren.
- **Beide PDFs sind in Teilen überholt.** Was nicht mehr gilt, steht in `docs/konzept-aenderungen.md`. Bei Widerspruch gelten die ADRs.
- **Aktuelle Phase: 4 – Tiefe: Diplomatie, Moral und Aufstände, Fernwaffen, Handel (begonnen am 2026-11-30: Phase 4.1 baut die Mechaniken, Phase 4.2 den Bot v2; Umfang, Reihenfolge und offene Fragen stehen als Vorschläge in den ADRs 0026 bis 0029; vor dem Code auf Philipps Antworten warten). Phase 3 – Spielkreislauf ist abgeschlossen (auf dem Handy abgenommen am 2026-11-19, 100 Bot-Partien bestanden und Phase freigegeben am 2026-11-20). Phase 2 – Gefechts-Prototyp ist abgenommen (2026-11-17). Sicherungsstände: Branches `stand/start-phase-2`, `stand/start-phase-3`, `stand/start-phase-4` und `stand/start-phase-4-weltgen` (Stand vor Phase 4 mit der neuen Weltgenerierung, 2026-11-30), erster verworfener Prototyp unter dem Tag `phase-2-prototyp`. Der Grafik-Versuch nach Phase 3 (Kenney-Modelle, Höhenstufen, Wasser-Shader) wurde am 2026-11-20 verworfen und liegt unter dem Tag `grafik-versuch`. Zwischen Phase 3 und 4 (2026-11-23 bis 2026-11-30) wurde die Weltgenerierung überarbeitet (ADR 0025: freier Radius 14 bis 200, Kartenarten Kontinente/Trockenland/Binnenmeer, neun Klimazonen nur in der Farbe), der Bot fährt zur See, und große Karten sind schneller.** (diese Zeile bei jedem Phasenwechsel aktualisieren)
- Plattformen in dieser Reihenfolge: **Android → iOS → Desktop (Windows/macOS/Linux)**

Reihenfolge der Arbeit: zuerst Oberfläche, Gefechts-Prototyp und funktionierende Spiellogik.
Grafik, Balancing und weitere Truppen kommen später. Feines Balancing und enge Balance-Tests jetzt nicht.

Rollen: Claude Code ist Hauptentwickler. Philipp prüft PRs und entscheidet über Architektur und Spieldesign.

---

## Tech-Stack (fest – Änderungen nur per ADR)

- **Godot 4.7.x**, Standard-Build (nicht .NET). Keine Engine-Updates ohne ADR.
- **GDScript, durchgehend statisch typisiert.** Kein C#.
- Renderer: Mobile. Zielgeräte: Android-Mittelklasse, Querformat.
- Tests: **GUT** in `addons/gut/`, Tests in `res://tests/`.
- Git + GitHub, CI über GitHub Actions (Tests + Debug-APK bei jedem Push).
- Godot-MCP-Server (`.mcp.json`) zum Starten des Spiels, Lesen von Fehlern und für Screenshots.

### Godot 4, nicht Godot 3

Trainingsdaten mischen beide Versionen. Immer die Godot-4-Syntax verwenden:

| Godot 4 (richtig) | Godot 3 (falsch) |
| --- | --- |
| `@export`, `@onready` | `export`, `onready` |
| `await signal` | `yield(...)` |
| `signal_name.connect(callable)` | `connect("signal", obj, "method")` |
| `scene.instantiate()` | `scene.instance()` |
| `FileAccess.open(...)` | `File.new()` |
| `CharacterBody3D`, `Node3D` | `KinematicBody`, `Spatial` |
| `super()` | `.method()` |

Bei Unsicherheit über eine API: in der offiziellen Doku für 4.7 nachsehen, nicht raten.

---

## Architekturregeln (verbindlich)

1. **Simulation getrennt von Darstellung.**
   Alles unter `src/sim/` ist reine Spiellogik: Klassen erben von `RefCounted` oder `Resource`, nie von `Node`.
   Kein Zugriff auf Szenenbaum, Input, Rendering, Audio oder `Engine`/`OS`-Zeit.
   Die Simulation muss vollständig headless und ohne geladene Szene testbar sein.

2. **Darstellung liest nur.**
   `src/view/` (Weltkarte, Gefechtsansicht, UI) liest den `GameState` und reagiert auf Signale.
   Die View ändert den State nie direkt.

3. **Jede Zustandsänderung ist ein Command.**
   Spieler, Bots und das Ende eines Gefechts erzeugen Commands (`src/sim/commands/`).
   Ablauf: `validate(state) -> bool` → `apply(state)`. Spieler und Bots benutzen exakt dieselben Commands.
   Commands sind serialisierbar (für Speichern, Replays, späteren Mehrspieler).

4. **Determinismus.**
   - Zufall nur über die zentrale `GameRng`-Instanz der Partie, abgeleitet aus dem Seed.
   - Verboten in `src/sim/`: `randi()`, `randf()`, `randomize()`, globales `RandomNumberGenerator`, Zeitfunktionen.
   - Spielwerte (Lebenspunkte, Rohstoffe, Moral, Schaden) als `int`, nicht als `float`.
   - Gleicher Seed + gleiche Commands = identischer Spielverlauf. Dafür gibt es Tests.

5. **Eine Quelle für Kampfwerte.**
   Das gespielte Gefecht und Auto-Resolve lesen dieselben Einheitenwerte und Geländemodifikatoren aus `data/`.
   Das gespielte Gefecht simuliert sie, Auto-Resolve verrechnet sie in einer einfachen Formel in `src/sim/combat/` (ADR 0015).
   Auto-Resolve bekommt keine eigenen, unabhängigen Truppenwerte.

6. **Inhalte als Daten.**
   Einheiten, Technologien, Rohstoffe und Geländetypen sind typisierte Custom Resources (`.tres`) in `data/`.
   Neue Truppen, auch mit neuen Funktionen, sollen sich später leicht hinzufügen lassen: keine fest verdrahteten Truppennamen im Code.
   Keine Spielwerte als Zahlen im Code. Neue Inhalte sollen möglichst ohne neuen Code auskommen.

7. **Eingabe-Abstraktion.**
   Spiellogik hängt an abstrakten Aktionen (InputMap: `select`, `command_move`, `camera_pan`, `camera_zoom_in`, `camera_zoom_out`, `pause` …),
   nie direkt an Touch- oder Maus-Events. Touch zuerst, Maus und Tastatur sind später nur eine weitere Belegung.

8. **Hex-Koordinaten: axial (q, r).** Alle Hex-Mathematik (Nachbarn, Distanz, Ringe, Pfadsuche)
   liegt zentral in `src/sim/hex/` und ist vollständig getestet.

---

## Ordnerstruktur

```
addons/            # nur GUT und per ADR freigegebene Addons
data/              # Inhalte als .tres (units/, techs/, terrain/, resources/, rules/)
docs/
  adr/             # Architecture Decision Records: NNNN-titel.md
src/
  sim/             # reine Simulation (kein Node!)
    commands/
    combat/
    hex/
    map/           # Kartengenerierung
    city/          # Städte, Gebiet
    economy/       # Rohstoffe, Bauten, Vorrat
    tech/          # Entwicklungsbaum, Forschung
    sea/           # Hafen, Fahrt über Wasser
    victory/       # Spielmodi, Ausscheiden, Sieg
    ai/            # Bot-Logik, nutzt nur Commands
  view/
    world/         # Weltkarte
    battle/        # Gefechtsansicht
    ui/
  main/            # Einstiegsszene, Spielablauf, Speichern/Laden
assets/            # Modelle, Texturen, Sounds
tests/             # spiegelt src/ (tests/sim/hex/test_hex_math.gd …)
```

---

## Code-Konventionen

- Code, Bezeichner, Kommentare und Commit-Messages auf **Englisch**.
- ADRs und PR-Beschreibungen auf **Deutsch** (für Philipps Review).
- Dateien `snake_case.gd`, Klassen `PascalCase` mit `class_name`, Signale in Vergangenheitsform (`army_moved`).
- Jede Variable, jeder Parameter und jeder Rückgabewert hat einen Typ. Warnungen für untypisierten Code sind als Fehler eingestellt.
- Kurze Funktionen, keine Gott-Klassen. Kommentare erklären das *Warum*, nicht das *Was*.

### Mobile-Performance

- Hex-Tiles über `MultiMeshInstance3D`, nicht ein Node pro Tile.
- Keine Allokationen pro Frame in `_process` / `_physics_process`.
- Touch-Ziele mindestens ca. 48 dp groß, UI über Anker/Container statt fester Pixel.
- Nach jeder größeren Darstellungsänderung auf dem echten Gerät testen (Philipp) oder im Editor mit Mobile-Renderer.

---

## Befehle

```bash
# Projekt importieren (nötig vor Tests, z. B. in CI)
godot --headless --import

# Alle Tests ausführen
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit

# Spiel starten
godot --path .
```

Vor jedem Commit müssen alle Tests grün sein.

---

## Arbeitsweise

- **Nie direkt auf `main` arbeiten.** Jede Aufgabe auf eigenem Branch (`feature/…`, `fix/…`), dann Pull Request.
- PRs klein halten: ein Thema pro PR.
- Jede PR-Beschreibung (Deutsch) enthält: **Was** wurde geändert · **Warum** · **Wie testen** (inkl. was Philipp auf dem Handy anschauen soll) · Verweis auf ADR, falls relevant.
- Neue Logik in `src/sim/` immer mit Tests. Bugfixes mit einem Test, der den Fehler vorher reproduziert.
- Debug-Overlay (Seed, Koordinaten, FPS) aktuell halten; es hilft beim Testen auf dem Gerät.

### Wann anhalten und fragen (ADR schreiben, nicht selbst entscheiden)

Bei diesen Themen ein kurzes ADR in `docs/adr/` anlegen (Kontext, Optionen, Empfehlung) und auf Philipps Freigabe warten:

- Änderungen an den Architekturregeln oben, Engine-Version, neue Addons oder Plugins
- Format und Versionierung von Spielständen
- Bildschirmausrichtung, Kartengrößen, Steuerung im Gefecht
- Kampfformel, Wirtschaftswerte, Siegbedingungen
- Alles, wo das Konzept offen ist (Konzeptpunkte 12–15: Fernwaffen auf der Karte, Moral-Faktoren, Aufstände)
- Seefahrt, Gleise und neue Gefechtsmechaniken wie Sturmangriff, Karree oder Moral (ADR 0011)
- Bezahlmodell, In-App-Käufe, Analytics, Netzwerkzugriff

Bei reinen Implementierungsdetails innerhalb dieser Regeln selbst entscheiden.

### Verboten

- Android- oder iOS-exklusive Plugins (alles muss auf allen Zielplattformen laufen)
- Keystores, Passwörter, API-Schlüssel committen
- Ordner `.godot/` committen (Cache). `.uid`- und `.import`-Dateien dagegen **mit** committen.
- Tests deaktivieren oder abschwächen, damit die CI grün wird

---

## Glossar (einheitliche Bezeichner)

| Deutsch | Code |
| --- | --- |
| Weltkarte | `world_map` |
| Gefecht / Gefechtsansicht | `battle` / `battle_view` |
| Armee (Gruppe auf einem Tile) | `Army` |
| Truppe (einzelne Einheit) | `Unit` |
| Figur (einzeln handelndes Element einer Truppe im Gefecht) | `BattleFigure` |
| Befehl im Gefecht | `BattleOrder` |
| Stadt / Moral / Miliz | `City` / `morale` / `militia` |
| Rohstoff | `ResourceType` (nicht mit Godot-`Resource` verwechseln) |
| Entwicklungsbaum | `tech_tree` |
| Infanterie / Kavallerie / Artillerie | `infantry` / `cavalry` / `artillery` |
| Schiff / Flotte | `Ship` / `Fleet` |
| Gleis | `Rail` |
| Weg | `Road` |
| Auto-Resolve | `auto_resolve` |
| Fernwaffe | `ranged_strike` |
| Diplomatie, Bündnis, Durchmarschrecht | `diplomacy`, `Alliance`, `passage_rights` |
