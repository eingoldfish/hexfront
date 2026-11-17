# ADR 0012 – Gefecht auf der Weltkarte: Auslösung, Ablauf und Ergebnis

- **Status:** Angenommen
- **Datum:** 2026-11-17
- **Entschieden von:** Philipp

## Kontext

Phase 2 wird neu begonnen. Auf `main` gibt es keinen Gefechts-Code: Fremde Armeen versperren
heute nur das Feld (`ArmyMovement`). Dieses ADR legt fest, wie aus einem Zug auf der Weltkarte
ein Gefecht wird und wie das Ergebnis zurückkommt. Es ersetzt den entsprechenden Teil des
zurückgezogenen ADR 0009.

Fest steht aus dem Konzept und ADR 0002:

- Echtzeit mit Pause. Auto-Resolve ist bei jedem Gefecht wählbar. Bot gegen Bot wird immer berechnet.
- Das Gefecht meldet ein Ergebnis (`BattleResolvedCommand`), kein Protokoll. Spielstand und Replay speichern nur das Ergebnis.
- Bis zur Diplomatie (Phase 4) sind alle Spieler miteinander im Krieg.

Die Steuerung steht in ADR 0013, die Umgebung in ADR 0014, die Regeln im Gefecht in ADR 0015 bis 0017.

## Vorgeschlagener Ablauf

1. Der Spieler (oder ein Bot) schickt eine Armee auf ein Feld mit einer fremden Armee. Das ist ein eigener Command (`AttackArmyCommand`), kein normaler Zug.
2. Der Command legt im `GameState` ein offenes Gefecht ab (`PendingBattle`: Angreifer, Verteidiger, Feld, Herkunftsfeld, Gefechts-Seed). Solange es offen ist, ist nur ein `BattleResolvedCommand` erlaubt.
3. Ist ein Mensch beteiligt, erscheint die Auswahl **„Selbst spielen“ oder „Berechnen lassen“**. Das gilt auch, wenn ein Bot ihn in dessen Zug angreift. Bot gegen Bot wird sofort berechnet.
4. Das Gefecht läuft (gespielt oder berechnet) und endet mit einem `BattleResolvedCommand`.
5. Der Command trägt das Ergebnis in den `GameState` ein. Die Weltkarte zeigt es an.

Der Gefechts-Seed wird aus dem Seed der Partie, der Runde und einer laufenden Gefechtsnummer
abgeleitet (`GameRng.derive`). Der Hauptstrom der Partie wird nicht verbraucht.

Wird während eines offenen Gefechts gespeichert, steht nur das offene Gefecht im Spielstand.
Nach dem Laden erscheint wieder die Auswahl aus Schritt 3. Ein halb gespieltes Gefecht wird
nicht gespeichert.

## Offene Fragen

### A. Wie wird ein Angriff ausgelöst?

1. **Zug auf das Feld der fremden Armee.** Das Feld muss nach den normalen Regeln erreichbar sein. Ein Antippen, wie bei Polytopia.
2. **Eigener Angriffs-Knopf vom Nachbarfeld aus.** Ein Schritt mehr, dafür nie ein Angriff aus Versehen.
3. **Automatisch am Rundenende**, wenn zwei verfeindete Armeen nebeneinander stehen. Der Spieler verliert die Kontrolle darüber, wann gekämpft wird.

**Empfehlung: Option 1.** Vor dem Angriff zeigt die Karte das Ziel deutlich als Angriff an
(andere Markierung als ein normales Zielfeld), damit kein Angriff unbemerkt passiert.

### B. Was passiert, wenn auf dem Weg eine Armee steht, die der Spieler nicht sieht?

Heute plant die Pfadsuche des Spielers mit der vollen Wahrheit. Der Bot plant schon mit seinem
Wissen (eigene Kostenfunktion im `ExplorerBot`).

1. **Planen mit dem Wissen des Spielers, ausführen gegen die Wahrheit.** Die Armee hält vor einer bisher ungesehenen Armee an und behält ihre restlichen Bewegungspunkte. Kein Gefecht aus Versehen. Spieler und Bot nutzen dieselbe Funktion, die doppelte Kostenfunktion des Bots entfällt.
2. **Hinterhalt.** Wer in eine ungesehene Armee läuft, löst sofort ein Gefecht aus.
3. **Wie heute.** Der Weg weicht der ungesehenen Armee aus und verrät damit, dass dort jemand steht.

**Empfehlung: Option 1.** Das ist ein Nachtrag zu ADR 0007 und war schon im ersten Prototyp so
entschieden.

### C. Wann endet ein Gefecht?

1. **Nur durch Vernichtung einer Seite.**
2. **Vernichtung oder Rückzug des Angreifers, kein Zeitlimit.** Der Rückzug kostet einen Teil der überlebenden Figuren (Wert in `data/`). Wem es zu lange dauert, der spult vor (ADR 0013).
3. **Rückzug für beide Seiten.** Der Verteidiger bräuchte ein freies Nachbarfeld. Das schafft Sonderfälle und passt besser zu den Städten in Phase 3.
4. **Mit Zeitlimit.**

**Empfehlung: Option 2.** So hattest du es beim ersten Prototyp entschieden. Das gilt für
gespielte Gefechte. Wie ein berechnetes Gefecht endet, steht in ADR 0015.

### D. Was bleibt einer Truppe nach dem Gefecht?

Im Gefecht besteht eine Truppe (`Unit`) aus mehreren Figuren (ADR 0015).

1. **Nur die Zahl der überlebenden Figuren.** Verwundete Figuren sind nach dem Gefecht wieder voll einsatzfähig. Auf der Weltkarte gut lesbar („4 von 6“), kleiner Spielstand.
2. **Lebenspunkte je Figur.** Genauer, aber auf der Weltkarte kaum darstellbar.
3. **Eine Summe an Lebenspunkten je Truppe.** Passt nicht mehr zu einzelnen Figuren.

**Empfehlung: Option 1.** Eine Truppe ohne Figuren wird aus der Armee entfernt, eine Armee ohne
Truppen von der Karte. Auffüllen und Heilen kommen mit den Städten in Phase 3.

Das ändert das Speicherformat: `Unit` bekommt die Zahl der Figuren, `GameState` das offene
Gefecht. Nach dem Nachtrag zu ADR 0003 darf Version 1 dafür direkt geändert werden.

### E. Was passiert auf der Weltkarte nach dem Gefecht?

Vorschlag ohne Alternativen, weil er dem Konzept folgt:

- **Angreifer gewinnt:** Die verteidigende Armee wird entfernt. Der Angreifer rückt auf das Feld vor.
- **Verteidiger gewinnt:** Die angreifende Armee wird entfernt.
- **Angreifer zieht sich zurück:** Er bleibt auf seinem Herkunftsfeld.
- In allen Fällen hat der Angreifer danach keine Bewegungspunkte mehr.

### F. Wie erfährt die Darstellung, was passiert ist?

Heute liest die Weltkarte nach einem Zug ein Laufzeitfeld des Commands (`MoveArmyCommand.route`).
Mit Gefechten gibt es mehr solcher Fälle: Angriff begonnen, Gefecht entschieden, Armee entfernt.

1. **Die Darstellung vergleicht den Zustand vorher und nachher.** Wird mit jedem neuen Fall aufwendiger.
2. **`apply()` gibt Ereignisse zurück** (zum Beispiel `ArmyMoved`, `BattleStarted`, `BattleResolved`). `GameSession` reicht sie per Signal weiter. Die Ereignisse sind reine Daten und werden nicht gespeichert.

**Empfehlung: Option 2.** Das ist ein Nachtrag zu ADR 0002 und war im ersten Prototyp schon so
umgesetzt.

## Entscheidung

Philipp hat am 2026-11-17 alle Empfehlungen angenommen:

| Frage | Entscheidung |
| --- | --- |
| A. Auslösung | Option 1: Ein Zug auf das Feld einer sichtbaren fremden Armee ist ein Angriff. |
| B. Ungesehene Armee auf dem Weg | Option 1: Planen mit dem Wissen des Spielers, anhalten vor der ungesehenen Armee. Nachtrag zu ADR 0007. |
| C. Ende | Option 2: Vernichtung oder Rückzug des Angreifers, kein Zeitlimit. |
| D. Was einer Truppe bleibt | Option 1: nur die Zahl der überlebenden Figuren. |
| E. Folgen auf der Weltkarte | wie vorgeschlagen |
| F. Ereignisse | Option 2: `apply()` gibt Ereignisse zurück. Nachtrag zu ADR 0002. |

## Folgen

- Neue Commands: `AttackArmyCommand` und `BattleResolvedCommand`. Bots nutzen dieselben.
- Der `BattleResolvedCommand` prüft sein Ergebnis gegen das offene Gefecht (nur beteiligte Truppen, nicht mehr Figuren als vorher).
- Die Gefechtsansicht ändert den `GameState` nicht. Sie liefert nur den `BattleResolvedCommand`.
- Der einfache Bot aus Phase 1 erkundet nur. Ob und wann er angreift, ist eine kleine Regel für den Prototyp (angreifen, wenn eine fremde Armee in Reichweite sichtbar ist). Ein besserer Bot kommt in Phase 3.
- Stadtgefechte und der Rückzug des Verteidigers kommen mit den Städten in Phase 3.
