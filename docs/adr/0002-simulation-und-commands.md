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

## Nachtrag 2026-11-17: Ereignisse und Auto-Resolve (ADR 0012, ADR 0015)

Entscheidung von Philipp mit dem Neustart von Phase 2:

- **Commands melden Ereignisse.** `apply()` gibt eine Liste von Ereignissen zurück, zum Beispiel `ArmyMoved`, `BattleStarted`, `BattleResolved`. `GameSession` reicht sie per Signal weiter. Ereignisse sind reine Daten, liegen in `src/sim/` und werden nicht gespeichert. Die Darstellung liest keine Laufzeitfelder von Commands mehr.
- **Auto-Resolve rechnet, statt zu simulieren.** Der Satz „Den Schaden pro Treffer berechnet im Gefecht wie im Auto-Resolve dieselbe Formel“ in Abschnitt 1 gilt nicht mehr. Auto-Resolve ist eine einfache Rechnung mit Zufall aus der `GameRng`. Sie liest dieselben Einheitenwerte und Geländemodifikatoren aus `data/` wie das gespielte Gefecht (ADR 0015). Beide Wege enden weiter mit demselben `BattleResolvedCommand`.
