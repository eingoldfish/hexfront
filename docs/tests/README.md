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

Ergebnis des ersten Laufs: 50 kleine Karten (43 mit Sieger, im Schnitt nach 51 Runden), 34 mittlere (8 mit Sieger, im Schnitt nach 91 Runden), 16 große (keine nach 120 Runden entschieden). Mittlere und große Karten liefen dabei immer im Modus Dominanz.

Befund ohne Absturz: Spät in der Partie brauchte ein einzelner Bot-Befehl bis zu 2,8 Sekunden (allein gemessen; im Lauf mit fünf Prozessen bis 5 Sekunden), weil der Bot alle Armeen ohne Aufgabe in einem Stück durchrechnete und vor jedem Befehl erneut alle Bau-Möglichkeiten prüfte. Seit dem Fix denkt er Armee für Armee (`StrategyBot.next_step`). Im Kontrolllauf dauerte der längste Denkschritt 0,6 Sekunden (vier Prozesse gleichzeitig), an der gemessenen Stelle allein 0,17 Sekunden. Die Spalte heißt im ersten Lauf `slowest` (ganzer Befehl), im zweiten `slowest_step` (ein Denkschritt).
