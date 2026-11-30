# ADR 0022 – Transport von Armeen über Wasser

- **Status:** Angenommen
- **Datum:** 2026-11-18
- **Entschieden von:** Philipp

## Kontext

ADR 0011 hat entschieden: In Phase 3 kommt der Transport von Armeen über Wasser, weil Karten mit
mehreren Kontinenten sonst nicht spielbar sind. Segelschiffe befahren zuerst flaches Wasser,
später tiefes. Kriegsschiffe, Küstenbeschuss und Seegefechte kommen in Phase 5. Wie eine Armee
aufs Wasser kommt und was dort passiert, ist offen.

Fragen, die du schon beantwortet hast, stehen trotzdem hier, mit dem Vermerk **(schon entschieden, bitte bestätigen)**. Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Wie kommt eine Armee aufs Wasser?

1. **Sie zieht von einem Küstenfeld aufs Wasser** und fährt dort als Schiff weiter, sobald die Technologie erforscht ist. Kein eigenes Schiff zu bauen. Wie bei Polytopia.
2. **Nur von einer eigenen Küstenstadt aus.**
3. **Mit einem Schiff,** das in einer Küstenstadt gebaut wird und Armeen einlädt.

**Empfehlung: Option 1.** Am wenigsten Bedienung, und Bots kommen damit zurecht.

### B. Was kostet Ein- und Ausschiffen?

1. **Nichts Besonderes.**
2. **Die restlichen Bewegungspunkte der Runde,** beim Einschiffen und beim Landen.
3. **Holz** je Einschiffen.

**Empfehlung: Option 2.** Eine Landung ist dann nie ein Überfall aus dem Nichts.

### C. Flaches und tiefes Wasser (schon entschieden, bitte bestätigen)

1. **Erst flaches Wasser, mit einer zweiten Technologie tiefes** (ADR 0011).
2. **Beides sofort.**

**Empfehlung: Option 1.**


### D. Wie schnell ist eine Armee auf dem Wasser?

1. **So schnell wie an Land.**
2. **Ein fester Wert für alle Armeen,** schneller als an Land. Dampfschiffe erhöhen ihn später.

**Empfehlung: Option 2.**


### E. Was passiert, wenn sich Armeen auf dem Wasser begegnen?

1. **Nichts:** Auf dem Wasser kann niemand angreifen.
2. **Ein berechnetes Gefecht,** nie ein gespieltes. Eingeschiffte Armeen kämpfen mit verminderter Stärke.
3. **Ein gespieltes Seegefecht.** Das ist laut ADR 0011 ein späteres, eigenes Vorhaben.

**Empfehlung: Option 2.**


### F. Kann man vom Wasser aus direkt an Land angreifen?

1. **Nein.** Erst landen, in der nächsten Runde angreifen.
2. **Ja, mit Nachteil** für den Angreifer.
3. **Ja, ohne Nachteil.**

**Empfehlung: Option 1 in Phase 3.** Landungsangriffe passen zu Kriegsschiffen und Küstenbeschuss in Phase 5.

### G. Kann eine Armee auf dem Wasser angegriffen werden, wenn der Angreifer an Land steht?

1. **Nein.**
2. **Ja, nur durch Artillerie** (Phase 4, Beschuss auf der Karte).

**Empfehlung: Option 1 in Phase 3.**


## Entscheidung

Philipp hat am 2026-11-18 entschieden. Wo er von der Empfehlung abweicht, steht es dabei. Die Fragen oben zeigen den Stand des Vorschlags, es gilt diese Tabelle.

| Frage | Entscheidung |
| --- | --- |
| A. Aufs Wasser | **Abweichend von der Empfehlung:** Eine Armee zieht auf einen Hafen und bekommt dort ein kleines Schiff, kostenlos. Beim Anlanden verschwindet das Schiff. In Phase 3 gibt es nur dieses kleine Schiff, das ganze Seesystem kommt später. |
| B. Kosten | Option 2: Ein- und Ausschiffen kosten die restlichen Bewegungspunkte der Runde. |
| C. Gewässer | Option 1: erst flaches Wasser, mit einer zweiten Technologie tiefes. |
| D. Tempo | Option 2: ein fester Wert, schneller als an Land. Fortgeschrittene Schiffe können später schneller sein. In der Zusammenfassung nicht eigens genannt, gilt als Startannahme. |
| E. Begegnung auf dem Wasser | Option 2: ein berechnetes Gefecht. **Zusatz:** Schiffe kämpfen nur gegen andere Schiffe. Später vielleicht ein hineingezoomtes Seegefecht wie an Land. |
| F. Vom Wasser an Land | Option 1, **verschärft:** Zwischen Schiffen und Truppen an Land gibt es keinen Kampf. Gelandet wird nur auf einem freien Feld. Eine Armee greift erst an, wenn sie an Land steht. |
| G. Vom Land aufs Wasser | Option 1, **verschärft:** Truppen an Land können Schiffe nicht angreifen. Der Beschuss durch Artillerie (Option 2) entfällt. |
| Rückweg | **Zusatz:** Eine gelandete Armee sitzt fest, bis sie wieder einen Hafen hat. Das ist gewollt. |
| Größere Schiffe | **Zusatz, für später:** Mit Kanonen (gegen andere Schiffe) oder höherem Tempo. Dafür muss man forschen und bezahlen. |

Damit entfällt der Küstenbeschuss aus ADR 0011 vorerst.

Noch offen und vor der Umsetzung zu klären:

- **Was ist ein Hafen?** Vorschlag: ein Bau auf einem Küstenfeld im Gebiet einer Stadt (ADR 0019).
- **Armee auf einem Schiff, das ein Seegefecht verliert.** Vorschlag: Sie geht mit dem Schiff unter, wie eine besiegte Armee an Land.

## Folgen

- `ArmyMovement` bekommt Kosten für Wasser, abhängig von den Technologien des Besitzers. Eine Armee merkt sich nicht, ob sie ein Schiff ist: Es folgt aus dem Feld, auf dem sie steht.
- Auf der Weltkarte wird eine Armee auf Wasser als Schiff gezeichnet (`ArmyVisualSet`).
- Auto-Resolve bekommt einen Wert für die verminderte Stärke auf See.
- Der Bot muss Küsten erkennen und übersetzen können (ADR 0024).

Durch die Entscheidung kommt dazu:

- Der erste Punkt oben ändert sich: Eine Armee kommt nur über einen Hafen aufs Wasser, nicht von jedem Küstenfeld.
- `AttackArmyCommand` lehnt Angriffe zwischen Land und Wasser ab. Das Landen auf einem besetzten Feld ist kein gültiger Zug.

## Nachtrag 2026-11-19: Die zwei offenen Punkte sind entschieden, und so ist es umgesetzt

Philipp hat am 19.11.2026 beide Vorschläge angenommen:

- **Hafen:** ein Bau auf einem Küstenfeld im Gebiet einer eigenen Stadt.
- **Verlorenes Seegefecht:** Die Armee wird mit ihrem Schiff zerstört.

Umsetzung mit Schritt 7 (Startwerte in `data/rules/naval_rules.tres`, `data/buildings/harbor.tres` und `data/techs/`):

| Thema | Regel |
| --- | --- |
| Hafen | Kostet 6 Holz, bringt 1 Gold je Runde und einen Einwohner. Braucht die Technologie „Hafen und Segelschiffe“ und ein Landfeld mit Wasser daneben. |
| Einschiffen | Die Armee steht auf einem eigenen Hafen und zieht auf das Wasserfeld daneben. Das Schiff ist kostenlos. |
| Fahren | Ein Schiff hat 6 Bewegungspunkte, ein Wasserfeld kostet 1. Das ist für jede Armee gleich, egal welche Truppen sie hat. |
| Gewässer | „Hafen und Segelschiffe“ (12 Gold, 2 Runden) öffnet flaches Wasser, „Hochseefahrt“ (25 Gold, 3 Runden) tiefes. |
| Landen | Auf ein freies Landfeld neben dem Wasser. Das Schiff ist danach weg. |
| Kosten | Einschiffen und Landen beenden den Zug der Armee. Zum Landen muss sie noch Bewegung übrig haben. |
| Land und Wasser | Kein Kampf über die Küste, in keine Richtung. Gelandet wird nicht auf einem Feld mit einer Armee und nicht in einer fremden Stadt. |
| Seegefecht | Schiff greift Schiff an wie an Land. Das Gefecht wird immer berechnet, „Selbst spielen“ wird nicht angeboten. Der Verlierer geht mit dem Schiff unter. |
| Auf See | Armeen werden auf dem Wasser nicht geteilt oder zusammengelegt, und nur ganze Armeen schiffen sich ein. |

Abweichung von Frage E: Die „verminderte Stärke“ eingeschiffter Armeen ist nicht umgesetzt. Sie träfe beide Seiten gleich und würde am Ergebnis nichts ändern.

Bots fahren noch nicht zur See. Das kommt mit dem Bot für Phase 3 (ADR 0024). Bis dahin kann es Seegefechte nur geben, wenn zwei Menschen spielten; die Regel ist getestet, im Spiel gegen Bots aber noch nicht zu sehen.

Nachtrag 2026-11-30: Seit dem Nachtrag zu ADR 0024 fährt der Bot zur See.
