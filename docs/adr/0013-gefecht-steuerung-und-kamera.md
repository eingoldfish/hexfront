# ADR 0013 – Steuerung und Kamera im Gefecht

- **Status:** Angenommen
- **Datum:** 2026-11-17
- **Entschieden von:** Philipp

## Kontext

Im ersten Prototyp passte die Arena auf einen Bildschirm, die Kamera stand fest, und jede
Berührung war ein Befehl. Das gilt nicht mehr:

- Die Gefechtsumgebung ist größer als ein Bildschirm (ADR 0014).
- Die Kamera schaut schräg von oben in 3D wie bei Thronefall und lässt sich wischen und zoomen wie auf der Weltkarte.
- Figuren bewegen sich einzeln und handeln selbstständig (ADR 0017). Der Spieler greift mit Befehlen ein.
- Unten gibt es Knöpfe, um alle Figuren einer Truppe oder alle Figuren einer Truppenart zu wählen.
- In der Pause gibt es keine Befehle (Konzept-Entscheidung 1).

Damit teilen sich Kamera und Befehle denselben Finger. Dieses ADR legt fest, welche Geste was bedeutet.

Begriffe: Eine **Truppe** (`Unit`, bei dir auch „Bataillon“) besteht im Gefecht aus mehreren
**Figuren**. Eine **Truppenart** ist zum Beispiel Kavallerie.

## Offene Fragen

### A. Wischen und Zoomen gegen Antippen als Befehl

1. **Wie auf der Weltkarte.** Ein Finger ziehen schwenkt, zwei Finger zoomen, kurzes Antippen ist Auswahl oder Befehl. Die Grenze zwischen Antippen und Ziehen ist dieselbe wie auf der Weltkarte (24 Pixel Weg).
2. **Ein Finger zieht einen Auswahlrahmen, zwei Finger schwenken.** Gut für viele einzelne Figuren, aber die Kamera bedient sich anders als auf der Weltkarte.
3. **Umschalter „Kamera / Befehl“.** Eindeutig, aber ein Knopfdruck mehr bei jeder Aktion.
4. **Ziehen von einer gewählten Truppe aus ist ein Befehlspfeil, sonst Schwenken.** Schnell, aber der Finger verdeckt das Ziel, und kleine Figuren sind schwer zu treffen.

**Empfehlung: Option 1.** Die Bedienung ist dieselbe wie auf der Weltkarte, und der Code für
die Gesten wird geteilt. Ausgewählt wird vor allem über die Leiste unten, damit niemand kleine
Figuren treffen muss.

### B. Was wählt ein Antippen im Gefecht?

1. **Erstes Antippen wählt die ganze Truppe der Figur, ein zweites Antippen auf eine Figur dieser Truppe wählt nur diese Figur.** Der häufige Fall ist ein Antippen, der feine Fall zwei.
2. **Antippen wählt die einzelne Figur, Doppeltippen die Truppe.** Der feine Fall ist der schnellere.
3. **Antippen wählt immer die Truppe.** Einzelne Figuren lassen sich nicht befehligen.

**Empfehlung: Option 1.** Getroffen ist die Figur, die dem Finger am nächsten ist, innerhalb
eines Kreises von etwa 48 dp.

Die Leiste unten bietet immer:

- einen Knopf je eigener Truppe (Symbol der Truppenart, Zahl der lebenden Figuren)
- einen Knopf je Truppenart, die in der Armee vorkommt („alle Reiter“)
- „Alle“ und „Auswahl aufheben“

Die Knöpfe entstehen aus den Daten der Armee. Im Code steht kein Truppenname. Zweimal auf
einen Truppen-Knopf tippen fährt die Kamera zu dieser Truppe.

### C. Wie teilt man eine Truppe auf?

1. **Nur über einzelne Figuren.** Figur wählen, Befehl geben. Für zwei oder drei Figuren reicht das.
2. **Zusätzlich ein Knopf „Hälfte“,** der die Auswahl halbiert.
3. **Zusätzlich ein Auswahlrahmen** über einen eigenen Knopf „Rahmen ziehen“.

**Empfehlung: Option 1 für den Prototyp.** Figuren trennen sich ohnehin selbstständig
(ADR 0017). Ob 2 oder 3 nötig sind, zeigt der Test auf dem Handy.

### D. Welche Befehle gibt es im Prototyp?

1. **Bewegen und Angreifen.** Boden antippen: Die Auswahl geht dorthin. Gegner antippen: Die Auswahl greift dessen Truppe an.
2. **Dazu „Frei“.** Der Knopf nimmt den Befehl zurück. Die gewählten Figuren handeln wieder ganz selbstständig.
3. **Dazu „Halten“ und weitere Haltungen** (zum Beispiel „nicht schießen“).

**Empfehlung: Option 2.** „Frei“ gehört zu deiner Vorgabe, dass Figuren sich selbst überlassen
werden können. Was eine Figur mit und ohne Befehl tut, steht in ADR 0017.

Weiter gilt:

- Ein neuer Befehl ersetzt den alten. Keine Befehlsketten.
- Bei einem Bewegungsbefehl für mehrere Figuren verteilt die Simulation die Figuren um den Zielpunkt. Sie laufen nicht alle auf denselben Punkt.
- Die Auswahl bleibt nach einem Befehl bestehen.
- Befehle gehen als Daten an die Simulation (`BattleOrder`). Die Ansicht ändert Figuren nie direkt.

### E. Pause und Tempo

1. **In der Pause geht nichts außer „Weiter“.**
2. **In der Pause sind Kamera und Auswahl erlaubt, Befehle nicht.** Der Spieler kann sich umsehen und überlegen.

**Empfehlung: Option 2.** Dazu ein Tempo-Knopf: normal, 2-fach, 4-fach. Befehle sind auch beim
Vorspulen möglich. Das Ergebnis hängt nicht vom Tempo ab, weil nur mehr Schritte pro Sekunde
laufen (ADR 0015).

### F. Projektion der Kamera

1. **Orthografisch wie die Weltkarte,** etwa 50° geneigt. Die Kamera und die Gesten der Weltkarte lassen sich weiterverwenden. Figuren sind überall gleich groß, also überall gleich gut zu treffen.
2. **Perspektivisch.** Mehr räumliche Tiefe, näher an Thronefall. Hinten liegende Figuren sind kleiner, und die Kamera braucht eigenen Code für Zoom und Grenzen.

**Empfehlung: Option 1 für den Prototyp.** Die Projektion betrifft nur die Darstellung. Ein
Wechsel nach dem Handy-Test ändert weder Simulation noch Steuerung.

Für beide Optionen gilt: keine Drehung, die Kamera bleibt innerhalb der Umgebung, sie startet
über den eigenen Truppen. Beim weitesten Zoom ist die ganze Umgebung zu sehen.

### G. Übersicht über das Feld

1. **Keine Hilfen** außer dem weiten Zoom und dem Sprung zur Truppe.
2. **Pfeile am Bildschirmrand** für Truppen außerhalb des Bildes.
3. **Minikarte.**

**Empfehlung: Option 1 jetzt, Option 2 nach dem ersten Handy-Test,** falls Truppen verloren gehen.

## Entscheidung

Philipp hat am 2026-11-17 alle Empfehlungen angenommen:

| Frage | Entscheidung |
| --- | --- |
| A. Gesten | Option 1: wie auf der Weltkarte. |
| B. Antippen | Option 1: erst die Truppe, beim zweiten Antippen die einzelne Figur. Leiste unten mit Knöpfen je Truppe, je Truppenart, „Alle“ und „Auswahl aufheben“. |
| C. Aufteilen | Option 1: nur über einzelne Figuren. Weiteres nach dem Handy-Test. |
| D. Befehle | Option 2: Bewegen, Angreifen, Frei. |
| E. Pause und Tempo | Option 2: in der Pause Kamera und Auswahl, keine Befehle. Tempo normal, 2-fach, 4-fach. |
| F. Projektion | Option 1: orthografisch. Wird nach dem Handy-Test neu betrachtet. |
| G. Übersicht | Option 1 jetzt, Pfeile am Rand nach dem ersten Handy-Test bei Bedarf. |

## Folgen

- Die Gestenerkennung der Weltkarte (`WorldInput`) wird so herausgelöst, dass Weltkarte und Gefecht sie gemeinsam nutzen. Rohe Touch-Events liest weiter nur diese eine Stelle (Architekturregel 7).
- Neue InputMap-Aktionen sind vorerst nicht nötig: `select`, `camera_pan`, `camera_zoom_in`, `camera_zoom_out` und `pause` gibt es schon.
- Oben stehen Pause, Tempo und Rückzug (ADR 0012), unten die Auswahl-Leiste. Alle Knöpfe sind mindestens 48 dp groß.
- Bei vier Truppen und drei Truppenarten hat die Leiste höchstens neun Knöpfe. Wächst die Armeegröße später, wird die Leiste scrollbar.
- Später können Fähigkeiten eigene Knöpfe mitbringen (ADR 0016). Die Leiste ist dafür vorbereitet.

## Nachtrag 2026-11-17: Leiste nach Truppenart

Entscheidung von Philipp nach dem ersten Blick auf die Gefechtsansicht, damit die Leiste übersichtlich bleibt:

- **Keine Knöpfe je Truppe mehr.** Die Leiste hat einen Knopf je Truppenart in der Armee, dazu „Alle“, „Keine“ und „Frei“.
- **Der Knopf einer Truppenart zeigt einen Zähler:** alle lebenden Figuren dieser Art, über alle Truppen hinweg. Das Wort „Alle“ davor entfällt.
- **Truppenarten lassen sich zusammen auswählen.** Ein Druck nimmt die Art zur Auswahl dazu, ein zweiter nimmt sie wieder heraus. So lassen sich zum Beispiel Infanterie und Kavallerie mit einem Antippen gemeinsam bewegen. Ein gewählter Knopf ist als gedrückt dargestellt.
- Eine einzelne Truppe wählt man weiter durch Antippen einer ihrer Figuren, eine einzelne Figur durch ein zweites Antippen (Frage B, unverändert).
- Der Sprung der Kamera zu einer Truppe über ihren Knopf entfällt mit den Knöpfen.

Damit ist der Satz „einen Knopf je eigener Truppe“ unter Frage B überholt.
