# ADR 0002 – Simulation getrennt von Darstellung, Command-System

- **Status:** Angenommen
- **Datum:** 2026-11-16
- **Entschieden von:** Philipp

## Kontext

Claude Code kann Logik testen, aber nicht sehen, ob sich etwas gut anfühlt. Je mehr Spiel in
testbarer, headless lauffähiger Logik steckt, desto selbstständiger lässt sich entwickeln.
Bots, Speichern/Laden, Replays und später Mehrspieler brauchen dieselbe Grundlage: einen
reinen Spielzustand, der sich nur über Commands ändert.

Die Grundregeln stehen in der `CLAUDE.md` (Architekturregeln 1–5). Dieses ADR hält sie fest und
klärt drei Punkte, die dort offen sind.

## Entscheidung

### Grundregeln

- `GameState` und alle Regeln liegen in `src/sim/`.
  - Sie bestehen nur aus `RefCounted`- oder `Resource`-Klassen.
  - Kein Node, kein Szenenbaum, keine Systemzeit.
- Jede Zustandsänderung ist ein Command.
  - Ablauf: `validate(state) -> bool`, danach `apply(state)`.
  - Spieler, Bots und das Ende eines Gefechts nutzen dieselben Commands.
  - Commands sind serialisierbar.
- Zufall gibt es nur über die `GameRng` der Partie, abgeleitet aus dem Seed.
  - Spielwerte sind `int`.
  - Gleicher Seed und gleiche Commands ergeben denselben Spielverlauf.

### 1. Das Echtzeit-Gefecht meldet ein Ergebnis, kein Protokoll

Das Echtzeit-Gefecht ist nicht exakt wiederholbar: Positionen sind Fließkommazahlen, Bewegung
läuft über Frames, und Eingaben hängen vom Timing ab. Deshalb gilt:

- Das Gefecht endet mit einem `BattleResolvedCommand`. Er enthält das Ergebnis:
  - Sieger
  - Verluste und Restlebenspunkte je Truppe als `int`
  - verbrauchte Fernwaffen
  - ob der Ort eingenommen wurde
- Ein Replay oder ein geladener Spielstand nutzt dieses Ergebnis. Das Gefecht wird nicht neu simuliert.
- Auto-Resolve erzeugt denselben Command-Typ. Es ist deterministisch und läuft über die `GameRng`.
- Den Schaden pro Treffer berechnet im Gefecht wie im Auto-Resolve dieselbe Formel aus `src/sim/combat/`.
  - Gemeinsam sind die Einheitenwerte, die Geländemodifikatoren und die Schadensberechnung.
  - Nur Bewegung und Zielwahl laufen in Echtzeit.

### 2. Kein Undo in Version 1

- Es gibt keine Rücknahme von Zügen, wie bei Polytopia.
- Die Command-Architektur verhindert Undo später nicht.
  - Möglich wäre es innerhalb des eigenen Zugs.
  - Gelten würde es nur für Commands ohne Zufall und ohne neu aufgedeckte Karte.
  - Das bräuchte ein eigenes ADR.

### 3. Bots sehen nur, was sie sehen dürfen

- Bots bekommen eine Sicht auf den Spielstand, die dem Fog of War ihres Spielers entspricht. Den vollen `GameState` bekommen sie nicht.
- Bots erzeugen nur Commands. Für sie gilt dieselbe Validierung wie für den Spieler.

## Folgen

- `src/sim/` muss ohne geladene Szene testbar sein. Das prüft die CI.
- Ein Determinismus-Test spielt eine Partie zweimal mit gleichem Seed und gleichen Commands ab. Danach vergleicht er die Spielstände.
- Die Gefechtsansicht (`src/view/battle/`) darf den `GameState` nicht ändern. Sie liefert nur den `BattleResolvedCommand`.

## Nachtrag 2026-11-17: Commands melden Ereignisse

**Status dieses Nachtrags:** Angenommen, entschieden von Philipp.

### Kontext

Die Darstellung erfährt bisher auf zwei Wegen, was ein Command bewirkt hat: Sie vergleicht den
Spielzustand mit dem, was sie zeigt, und sie liest die gelaufene Route aus einem Feld, das
`MoveArmyCommand.apply()` nebenbei in den Command schreibt. Mit Gefechten löst ein Zug eine Kette
aus (laufen, Gegner entdecken, Gefecht, Verluste). Reihenfolge und Ursache lassen sich aus dem
Vergleich zweier Zustände nicht ablesen.

### Entscheidung

- `apply(state)` gibt eine Liste typisierter Ereignisse zurück, zum Beispiel `ArmyMoved`, `TilesExplored`, `RoadBuilt`, `TurnStarted`, später `BattleStarted` und `BattleResolved`.
- Ereignisse liegen in `src/sim/events/` und sind reine Daten.
- `GameSession` reicht sie mit dem Signal `command_applied` weiter.
- Ein Command enthält nur noch den Auftrag. Das Laufzeitfeld `route` entfällt.
- Ereignisse werden nicht gespeichert. Das Speicherformat ändert sich nicht.

### Folgen

- Die Darstellung reagiert gezielt pro Ereignis und spielt Abläufe in der richtigen Reihenfolge ab.
- Gefechtsbericht, Zugprotokoll und später der Mehrspieler nutzen dieselben Ereignisse.
- Tests können prüfen, was passiert ist, nicht nur den Endzustand.
- Der Umbau betrifft die vorhandenen Commands, `GameSession`, `main.gd` und die Tests. Er ist der erste Schritt von Phase 2.
