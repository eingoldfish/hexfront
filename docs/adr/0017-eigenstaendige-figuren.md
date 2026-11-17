# ADR 0017 – Eigenständige Figuren: Verhalten und Befehle

- **Status:** Angenommen
- **Datum:** 2026-11-17
- **Entschieden von:** Philipp

## Kontext

Philipp hat am 2026-11-17 entschieden:

- **Jede Figur bewegt sich einzeln** und hat ihr eigenes „Bot-System“. Reiter einer Truppe können sich aufteilen.
- Figuren handeln **von sich aus**. Der Spieler kann sie auf Gegner ansetzen oder an Orte schicken.
- Sich selbst überlassene Figuren dürfen sich auch einzeln voneinander trennen.
- **Jede Truppenart bekommt ihr eigenes Verhalten.** Ob als KI oder als Entscheidungsbaum, ist offen.
- Unten gibt es Knöpfe für alle Figuren einer Truppe und für alle Figuren einer Truppenart (ADR 0013).

Das ändert das Konzept an einer Stelle: Dort heißt es, die Steuerung sei bewusst gröber als in
Thronefall, ohne Mikromanagement. Grob bleibt sie, weil Figuren ohne Befehl sinnvoll handeln.
Der Spieler **kann** einzelne Figuren führen, **muss** es aber nicht.

Dieses ADR legt fest, wie das Verhalten gebaut ist und wie es mit Befehlen zusammenspielt.

## Offene Fragen

### A. Woraus besteht das Verhalten einer Figur?

1. **Ein frei geschriebenes Skript je Truppenart.** Schnell für drei Truppen. Jede weitere Truppe braucht wieder Code, und gleiche Teile werden kopiert.
2. **Entscheidungsliste aus Bausteinen, als Daten.** Das Verhalten einer Truppenart ist eine geordnete Liste von Regeln. Jede Regel besteht aus Bedingungen und einer Handlung. Die erste passende Regel gilt. Bedingungen und Handlungen sind kleine, wiederverwendbare Skripte. Das ist ein Entscheidungsbaum in flacher, gut lesbarer Form.
3. **Ein Addon für Verhaltensbäume.** Solche Addons arbeiten mit Nodes und oft mit nativen Erweiterungen. Das verletzt Architekturregel 1 und bräuchte ein ADR für das Addon.
4. **Gelernte KI** (neuronales Netz). Braucht Trainingswerkzeuge, ist schwer zu prüfen und zu ändern, und das Ergebnis ist nicht erklärbar. Für dieses Spiel nicht sinnvoll.

**Empfehlung: Option 2.** Das Verhalten liegt in `data/` und ist ein Baustein der Truppenart
(ADR 0016). Wer eine Truppe anders handeln lassen will, ordnet Regeln um oder ändert Werte.
Reicht das einmal nicht, ist eine neue Bedingung oder Handlung ein kleines Skript.

So könnte das Verhalten der drei Truppen im Prototyp aussehen. Die Listen sind Daten, keine
Festlegung im Code:

| Truppenart | Regeln von oben nach unten |
| --- | --- |
| Infanterie | 1. Befehl ausführen. 2. Gegner in Reichweite: stehen bleiben und schießen. 3. Nächsten Gegner suchen und bis auf Schussweite herangehen, bevorzugt in Deckung. |
| Kavallerie | 1. Befehl ausführen. 2. Ziel mit Merkmal `gun` erreichbar: angreifen. 3. Einzelne oder schwache Figuren angreifen. 4. Abstand zu Infanterie halten, die nicht im Nahkampf steht. |
| Artillerie | 1. Befehl ausführen. 2. Ziel mit freier Sicht in Reichweite: aufbauen und schießen. 3. Gegner zu nah: zurückweichen. 4. Sonst stehen bleiben. |

Vorhandene Bausteine für Bedingungen wären zum Beispiel „Gegner mit Merkmal X in Entfernung Y“,
„habe Befehl“, „werde im Nahkampf angegriffen“. Handlungen wären „gehe zu“, „greife an“,
„halte Abstand“, „bleibe stehen“.

### B. Wie stark bindet ein Befehl?

1. **Der Befehl gilt absolut.** Die Figur tut nichts anderes, bis er erfüllt ist. Sie läuft dann auch an Gegnern vorbei, die auf sie einschlagen.
2. **Der Befehl gibt das Ziel vor, die Figur regelt die Einzelheiten.** Sie sucht selbst den Weg, wählt im angegriffenen Gegner ihr eigenes Ziel und wehrt sich, wenn sie im Nahkampf steht.
3. **Der Befehl ist nur ein Vorschlag.** Die Figur kann ihn verwerfen. Das fühlt sich an, als höre das Spiel nicht zu.

**Empfehlung: Option 2.** Im Einzelnen:

| Befehl | Was die Figur tut | Wann der Befehl endet |
| --- | --- | --- |
| Bewegen | geht zum Ort, bleibt dort und bekämpft von dort aus, was in Reichweite kommt. Sie verfolgt nicht. | bei einem neuen Befehl oder „Frei“ |
| Angreifen | greift Figuren der angegebenen Truppe an und folgt ihnen | wenn die Truppe vernichtet ist, dann ist die Figur wieder frei |
| Frei | handelt nur nach ihrem Verhalten | – |

Ein gespieltes Gefecht beginnt pausiert (ADR 0014, Frage G). Zu Beginn halten die Figuren des
Spielers ihren Platz, als hätten sie einen Bewegungsbefehl auf ihren Startpunkt. Sonst würden
sie losstürmen, bevor der Spieler etwas befehlen kann. Die Figuren eines Bots sind sofort frei.

### C. Wie weit dürfen sich freie Figuren von ihrer Truppe entfernen?

1. **Gar keine Bindung.** Jede Figur entscheidet nur für sich. Truppen lösen sich schnell auf.
2. **Lockerer Zusammenhalt als Teil des Verhaltens.** Eine Regel „bleibe in der Nähe meiner Truppe“ mit einem Abstand als Wert. Sie steht je Truppenart in den Daten und kann fehlen. Kavallerie bekäme einen großen Abstand oder gar keinen, Infanterie einen kleineren.
3. **Feste Formation.** Widerspricht deiner Vorgabe.

**Empfehlung: Option 2.** Der Zusammenhalt ist kein Gesetz der Simulation, sondern eine Regel im
Verhalten. Figuren mit eigenem Befehl sind davon ausgenommen. So können sich Reiter trennen,
ohne dass sich jede Truppe sofort über das ganze Feld verstreut.

### D. Gibt es über den Figuren einen „Anführer“ für den Gegner?

1. **Nein.** Die Figuren des Gegners handeln nur nach ihrem Verhalten.
2. **Ja, ein Gefechts-Bot gibt Befehle wie der Spieler.** Er nutzt dieselben `BattleOrder`. Der Gegner wird planvoller, zum Beispiel beim Sturm auf eine Hochfläche.

**Empfehlung: Option 1 für den Prototyp.** Weil Befehle eine feste Schnittstelle sind, kann
Option 2 später ohne Umbau dazukommen. Wer Befehle gibt (Mensch oder Bot), ist der Simulation gleich.

### E. Was weiß eine Figur?

1. **Alles in der Umgebung.** Jede Figur kennt die Position aller anderen. Es gibt keinen Nebel im Gefecht.
2. **Nur, was sie oder ihre Truppe sieht.** Wald würde Figuren verbergen. Das ermöglicht Hinterhalte, kostet aber Rechenzeit und braucht eine Anzeige für den Spieler.

**Empfehlung: Option 1 für den Prototyp.** Freie Sicht zählt nur beim Schießen (ADR 0015).

### F. Wie oft entscheidet eine Figur?

Vorschlag ohne Alternativen: Figuren entscheiden etwa zweimal
pro Sekunde, zeitlich versetzt, damit das Gefecht auch mit vielen Figuren flüssig läuft. Der Wert steht in `data/`. Bewegung und Angriffe laufen in jedem
Schritt. Ein Befehl des Spielers wirkt sofort, nicht erst bei der nächsten Entscheidung.

## Entscheidung

Philipp hat am 2026-11-17 alle Empfehlungen angenommen:

| Frage | Entscheidung |
| --- | --- |
| A. Aufbau des Verhaltens | Option 2: Entscheidungsliste aus Bausteinen, als Daten. |
| B. Bindung eines Befehls | Option 2: Der Befehl gibt das Ziel vor, die Figur regelt die Einzelheiten. |
| C. Zusammenhalt | Option 2: lockerer Zusammenhalt als Regel im Verhalten. |
| D. Anführer für den Gegner | Option 1: keiner im Prototyp. |
| E. Wissen | Option 1: alles in der Umgebung. |
| F. Entscheidungstakt | wie vorgeschlagen |
| Beginn des Gefechts | **Zusatz:** Die Figuren des Spielers halten zu Beginn ihren Platz und wehren sich nur. Sie handeln erst nach einem Befehl oder nach „Frei“. Die Figuren eines Bots sind sofort frei. |

## Folgen

- Das Verhalten nutzt nur den Zustand des Gefechts und den Gefechts-Seed. Es bleibt damit deterministisch.
- Jeder Baustein für Bedingungen und Handlungen bekommt eigene Tests. Dazu kommen kleine Szenen-Tests, zum Beispiel „eine freie Figur mit der Regel ‚Geschütze suchen‘ läuft auf ein Geschütz zu“.
- Die Auswahl nach Truppe und nach Truppenart ergibt sich aus den Daten der Figuren (ADR 0013).
- `docs/konzept-aenderungen.md` hält fest, dass Figuren einzeln handeln.
- Wie gut sich das anfühlt, lässt sich nur auf dem Handy beurteilen. Die Listen in `data/` sind dafür gedacht, schnell geändert zu werden.
