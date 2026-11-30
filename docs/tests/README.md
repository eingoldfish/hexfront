# Testläufe

Ergebnisse von Läufen, die zu lange dauern, um bei jedem Push mitzulaufen.

## 100 Bot-Partien (Roadmap, Phase 3)

Skript: `tests/tools/bot_matches.gd`. Aufruf:

```bash
godot --headless --path . -s tests/tools/bot_matches.gd -- --from=0 --count=100
```

Jede Partie hat einen eigenen Seed (5000 + Nummer) und spielt nur Bots gegeneinander, bis zum Sieg oder höchstens 120 Runden. Kartengröße, Zahl der Bots, Spielmodus und Schwierigkeit wechseln durch. Als Problem zählt: ein Bot ohne Befehl, ein abgelehnter Befehl, ein Zug, der nicht endet, ein Endstand, der sich nicht speichern und wieder laden lässt, und (bei jeder zehnten Partie) ein Nachspielen aus dem Befehlsprotokoll, das anders endet.

| Lauf | Datei | Partien | Probleme |
| --- | --- | --- | --- |
| 20.11.2026, Stand nach PR #91 | `bot-matches-2026-11-20.log` | 100 | 0 |
| 20.11.2026, Kontrolle nach dem Fix, Partien 40 bis 59 | `bot-matches-2026-11-20-after-fix.log` | 20 | 0 |
| 30.11.2026, Kontinente, Bot von `main` ohne Seefahrt (Vergleich) | `bot-matches-2026-11-30-continents-before.log` | 12 | 0 |
| 30.11.2026, Kontinente, Bot fährt zur See | `bot-matches-2026-11-30-continents.log` | 40 | 0 |

Ergebnis des ersten Laufs: 50 kleine Karten (43 mit Sieger, im Schnitt nach 51 Runden), 34 mittlere (8 mit Sieger, im Schnitt nach 91 Runden), 16 große (keine nach 120 Runden entschieden). Mittlere und große Karten liefen dabei immer im Modus Dominanz.

Befund ohne Absturz: Spät in der Partie brauchte ein einzelner Bot-Befehl bis zu 2,8 Sekunden (allein gemessen; im Lauf mit fünf Prozessen bis 5 Sekunden), weil der Bot alle Armeen ohne Aufgabe in einem Stück durchrechnete und vor jedem Befehl erneut alle Bau-Möglichkeiten prüfte. Seit dem Fix denkt er Armee für Armee (`StrategyBot.next_step`). Im Kontrolllauf dauerte der längste Denkschritt 0,6 Sekunden (vier Prozesse gleichzeitig), an der gemessenen Stelle allein 0,17 Sekunden. Die Spalte heißt im ersten Lauf `slowest` (ganzer Befehl), im zweiten `slowest_step` (ein Denkschritt).

## Bot-Partien auf Kontinenten (30.11.2026)

Aufruf mit `--map-type=continents` (neue Option), Partien 0 bis 39, fünf Prozesse gleichzeitig.

- **Vorher**, Bot ohne Seefahrt (Stand `main` nach PR #109): 12 Partien, keine entschieden. Die Bots trafen sich auf verschiedenen Kontinenten nie.
- **Nachher**, Bot fährt zur See: 40 Partien ohne Problem, 23 entschieden. Radius 14 (klassisch): 19 von 20, im Schnitt nach 65 Runden. Radius 21 (Dominanz): 4 von 14, im Schnitt nach 105 Runden. Radius 29 (Dominanz): keine nach 120 Runden, wie schon beim Lauf vom 20.11. auf großen Karten.
- Längster Denkschritt 0,35 Sekunden (fünf Prozesse gleichzeitig), vorher 0,16. Die Suche über Wasser kostet etwas; sie reicht höchstens 4 Schiffsrunden weit (`sail_turns`).
