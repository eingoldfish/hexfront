# ADR 0022 – Transport von Armeen über Wasser

- **Status:** Vorgeschlagen
- **Datum:** 2026-11-17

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


## Folgen

- `ArmyMovement` bekommt Kosten für Wasser, abhängig von den Technologien des Besitzers. Eine Armee merkt sich nicht, ob sie ein Schiff ist: Es folgt aus dem Feld, auf dem sie steht.
- Auf der Weltkarte wird eine Armee auf Wasser als Schiff gezeichnet (`ArmyVisualSet`).
- Auto-Resolve bekommt einen Wert für die verminderte Stärke auf See.
- Der Bot muss Küsten erkennen und übersetzen können (ADR 0024).
