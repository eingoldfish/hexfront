# ADR 0018 – Städte: Herkunft, Gebiet, Einnahme und Miliz

- **Status:** Angenommen
- **Datum:** 2026-11-18
- **Entschieden von:** Philipp

## Kontext

Phase 3 bringt den Spielkreislauf: Städte erobern, produzieren, forschen, gewinnen. Das Konzept
sagt zu Städten: Man erobert sie wie bei Polytopia, eine leere Stadt verteidigt eine Miliz
(Entscheidung 8), und jede Stadt hat eine Moral. Wie Städte entstehen, was ihnen gehört und wie
sie wachsen, ist offen.

Fragen, die du schon beantwortet hast, stehen trotzdem hier, mit dem Vermerk **(schon entschieden, bitte bestätigen)**. Alle Zahlen sind Startwerte in `data/`, kein Balancing.

## Offene Fragen

### A. Woher kommen Städte?

1. **Der Kartengenerator verteilt sie.** Jeder Spieler beginnt mit einer Hauptstadt. Dazu gibt es neutrale Städte, die man erobert. Wie bei Polytopia.
2. **Spieler gründen Städte selbst** mit einer Siedler-Truppe. Wie bei Civilization. Braucht eine weitere Truppe, mehr Regeln und einen klügeren Bot.
3. **Beides.**

**Empfehlung: Option 1.**


### B. Wie dicht stehen Städte?

1. **Wenige:** etwa eine Stadt je 60 Landfelder. Lange Wege, wenige große Gefechte.
2. **Mittel:** etwa eine Stadt je 35 Landfelder. Auf der kleinen Karte rund 8 bis 10 Städte.
3. **Viele:** etwa eine Stadt je 20 Landfelder. Schnelles Erobern, viele kleine Gefechte.

**Empfehlung: Option 2.** Der Wert steht in den Daten des Kartengenerators.

### C. Womit beginnt ein Spieler?

1. **Hauptstadt und eine Truppe Infanterie.**
2. **Hauptstadt und zwei Truppen Infanterie.**
3. **Hauptstadt und die gemischte Armee von heute** (zwei Infanterie, Kavallerie, Artillerie). Die gibt es nur zum Testen des Prototyps.

**Empfehlung: Option 2.** Kavallerie und Artillerie kommen dann über Produktion und Forschung (ADR 0020, ADR 0021).

### D. Was gehört zu einer Stadt?

1. **Nur ihr eigenes Feld.**
2. **Ein Gebiet:** alle Felder im Umkreis von einem Feld, später zwei. Die Felder im Gebiet liefern die Rohstoffe (ADR 0019). Grenzen werden auf der Karte gezeichnet. Überschneiden sich zwei Gebiete, gehört ein Feld der näheren Stadt.
3. **Ein Gebiet, das der Spieler Feld für Feld erweitert.**

**Empfehlung: Option 2.**


### E. Wachsen Städte?

1. **Nein.** Jede Stadt ist gleich.
2. **Ausbaustufen 1 bis 3.** Der Spieler bezahlt den Ausbau mit Rohstoffen. Eine höhere Stufe bringt mehr Ertrag, ein größeres Gebiet und eine stärkere Miliz. Keine Bevölkerung, keine Gebäude.
3. **Wachstum durch Bevölkerung**, die von Nahrung abhängt. Näher an Civilization, aber mehr Verwaltung.

**Empfehlung: Option 2.**


### F. Gibt es Gebäude in Städten?

1. **Keine.** Alles steckt in der Ausbaustufe.
2. **Wenige feste Ausbauten** (zum Beispiel Sägewerk, Mine, Markt), je einmal baubar, die einen Ertrag erhöhen.
3. **Ein freies Bausystem.**

**Empfehlung: Option 1 in Phase 3.** Das Konzept will keine Verwaltungssimulation. Option 2 lässt sich später über den Entwicklungsbaum ergänzen.

### G. Wie nimmt man eine Stadt ein? (schon entschieden, bitte bestätigen)

1. **Eine Armee zieht auf das Stadtfeld.** Steht dort eine fremde Armee, kämpft sie. Ist die Stadt leer, kämpft eine Miliz. Wer gewinnt, besitzt die Stadt sofort.
2. **Wie 1, aber die Einnahme dauert:** Die Armee muss eine volle Runde auf dem Stadtfeld stehen bleiben, wie bei Polytopia.

**Empfehlung: Option 1.** Das Gefecht ist schon die Hürde.

### H. Wann kämpft die Miliz? (schon entschieden, bitte bestätigen)

1. **Nur wenn die Stadt leer ist** (Konzept-Entscheidung 8).
2. **Immer:** Sie verstärkt auch eine Armee, die in der Stadt steht.

**Empfehlung: Option 1.**


### I. Wie stark ist die Miliz?

1. **Immer gleich:** eine schwache Truppe Infanterie.
2. **Nach Ausbaustufe:** eine Truppe je Stufe. Sie ist eine eigene Truppenart in den Daten, schwächer als Infanterie.
3. **Nach Moral der Stadt** (Phase 4).

**Empfehlung: Option 2.** Nach dem Gefecht ist die Miliz in der nächsten Runde wieder voll da.

### J. Wie sieht ein Gefecht um eine Stadt aus?

1. **Wie jedes andere,** auf dem Gelände des Feldes.
2. **Mit Häusern:** Die Gefechtsumgebung bekommt in der Mitte Häuser als Hindernisse und Deckung. Das ist ein weiterer Erzeuger und eine Geländeart in den Daten.
3. **Mit Mauern und Toren.** Das wäre eine neue Gefechtsmechanik.

**Empfehlung: Option 2.**


### K. Können Truppen in Städten aufgefüllt werden?

1. **Nein.** Verluste bleiben für immer.
2. **Ja, in eigenen Städten:** Eine Truppe, die eine ganze Runde in einer eigenen Stadt steht, bekommt ihre Figuren zurück. Das kostet Rohstoffe, anteilig zum Preis der Truppe.
3. **Ja, überall im eigenen Gebiet,** langsam und kostenlos.

**Empfehlung: Option 2.**


### L. Sehen Städte?

1. **Ja.** Eine Stadt deckt ihr Gebiet und ein Feld darüber hinaus dauerhaft auf (ADR 0007 hat das für Phase 3 vorgesehen).
2. **Nein,** nur Armeen sehen.

**Empfehlung: Option 1.**


### M. Moral und Aufstände

1. **Erst in Phase 4,** wie in der Roadmap. In Phase 3 hat eine Stadt keine Moral.
2. **Schon jetzt eine einfache Fassung.**

**Empfehlung: Option 1.** Die Konzeptpunkte 13 und 15 sind noch offen und brauchen dann ein eigenes ADR.

## Entscheidung

Philipp hat am 2026-11-18 entschieden. Wo er von der Empfehlung abweicht, steht es dabei. Die Fragen oben zeigen den Stand des Vorschlags, es gilt diese Tabelle.

| Frage | Entscheidung |
| --- | --- |
| A. Herkunft | Option 1: Der Kartengenerator verteilt Städte. Jeder Spieler beginnt mit einer Hauptstadt, dazu gibt es neutrale Städte. |
| B. Dichte | Option 2: mittel, etwa eine Stadt je 35 Landfelder. |
| C. Start | Option 2: Hauptstadt und zwei Truppen Infanterie. **Zusatz:** Alle Spieler starten gleich. Später vielleicht drei Zivilisationen zur Wahl mit eigenem Forschungsstand und eigenen Starttruppen. |
| D. Gebiet | Option 2, **geändert:** anfangs ein Umkreis von einem Feld. Der Einflussbereich wächst erst nach zwei bis drei Ausbauten. |
| E. Wachstum | **Abweichend von der Empfehlung:** Bauten im Gebiet lassen die Population wachsen. Ist sie gewachsen, baut der Spieler die Stadt mit Holz und Eisen aus. Es gibt mehrere Stufen. Bei jedem Ausbau wählt der Spieler zwischen verschiedenen Verbesserungen. Gold kommt aus der Population. |
| F. Gebäude | **Abweichend von der Empfehlung:** Bauten stehen im Gebiet der Stadt (Felder, Sägewerk, Minen, ADR 0019). Dazu kommen Befestigungen wie eine Verteidigungsmauer. |
| G. Einnahme | Option 1: Wer das Gefecht auf dem Stadtfeld gewinnt, besitzt die Stadt sofort. |
| H. Miliz | Option 1: Sie kämpft nur, wenn die Stadt leer ist. |
| I. Stärke der Miliz | Option 2: eine Truppe je Ausbaustufe, schwächer als Infanterie. |
| J. Stadtgefecht | Option 2: mit Häusern. **Zusatz:** Befestigungen wie eine Mauer sind gewollt, die Einzelheiten werden später festgelegt. |
| K. Auffüllen | Option 2: in eigenen Städten, gegen Rohstoffe. |
| L. Sicht | Option 1: Eine Stadt deckt ihr Gebiet und ein Feld darüber hinaus auf. |
| M. Moral und Aufstände | Option 1: erst in Phase 4. |

Noch offen und vor der Umsetzung des jeweiligen Teils zu klären:

- Welche Verbesserungen beim Ausbau zur Wahl stehen und wie viel Population eine Stufe braucht (Startwerte, Vorschlag folgt mit dem PR).
- Befestigungen: Kosten und Wirkung im gespielten und im berechneten Gefecht. Mauern sind eine neue Gefechtsmechanik und bekommen ein eigenes ADR.
- Die Miliz als automatische Verteidigung und eine ausbildbare leichte Infanterie aus Philipps Truppen-Ideen brauchen zwei Namen.

## Folgen

- `City` kommt in den `GameState` und in den Spielstand (Format ändert sich, vor dem ersten Release erlaubt).
- Der Kartengenerator verteilt Städte nach dem Seed. Startpositionen werden zu Hauptstädten.
- Neue Commands: Stadt ausbauen, Truppe auffüllen. Die Einnahme läuft über das vorhandene Gefecht.
- Auf der Weltkarte: Stadt-Modelle (`CityVisualSet`, ADR 0006), Grenzen, ein Stadt-Dialog.

Durch die Entscheidung kommt dazu:

- `City` bekommt Population, Ausbaustufe und die gewählten Verbesserungen. Verbesserungen sind Daten mit Wirkungen als Bausteine.
- Die Liste der Commands wächst um die Wahl der Verbesserung beim Ausbau.

## Nachtrag 2026-11-19: Ausbau zuerst, Wahl danach, Stufen ohne Ende

Entscheidung von Philipp nach dem ersten Blick auf das Ausbau-Menü:

- **Erst ausbauen, dann wählen.** Die Stadt hat einen einzigen Knopf „Ausbauen“. Ist sie ausgebaut, erscheint ein Menü mit allen Verbesserungen, die sie noch bekommen kann. Die Wahl kann warten: Sie bleibt offen, auch über das Speichern, und ist am Stadtfeld über „Verbesserung wählen“ erreichbar.
- **Städte lassen sich ohne Ende ausbauen.** Nach den festgelegten Stufen kostet jeder weitere Ausbau etwas mehr als der vorige und braucht dieselbe Bevölkerung wie der letzte festgelegte.
- **Irgendwann gibt es nur noch Gold.** Hat eine Stadt alle Verbesserungen, bringt jeder weitere Ausbau mehr Gold je Runde. Der genaue Verlauf wird später geregelt.

Startwerte dazu in `data/rules/city_rules.tres`: jeder Ausbau jenseits von Stufe 4 kostet je 6 Holz und 6 Eisen mehr als der vorige, ein Ausbau ohne Verbesserung bringt 2 Gold je Runde.

Zwei Folgen, die ich dabei festgelegt habe:

- Die Miliz hat höchstens vier Truppen, weil sie als eine Armee kämpft. Sonst hätte eine Stadt hoher Stufe mehr Truppen als eine Armee fassen kann.
- Das Gebiet wächst nach Stufe 3 nicht weiter.

Als Idee für später festgehalten, noch nicht entschieden: Bauten wie Sägewerk und Feld bekommen über den Entwicklungsbaum mehrere Stufen und lassen sich dann selbst ausbauen (ADR 0021).

## Nachtrag 2026-11-19: Stadtmauer als Verbesserung

Entscheidung von Philipp: Beim Ausbau einer Stadt steht auch eine Stadtmauer zur Wahl. Sie ist die sechste Verbesserung und kommt ohne neue Gefechtsmechanik aus, deshalb steht sie hier und nicht in einem eigenen ADR.

So wirkt sie in der ersten Fassung (Startwerte, von mir gewählt):

- **Im gespielten Gefecht:** Ein Ring aus Mauerstücken umgibt die Häuser, mit drei Toren von je 9 Metern Breite, gleichmäßig verteilt und je Stadt zufällig gedreht. Mauerstücke sind Hindernisse wie Häuser: Niemand geht hindurch, niemand schießt hindurch, auch der Verteidiger nicht. Der Angreifer muss durch ein Tor. Wo ein Fluss oder ein Ufer liegt, hat die Mauer eine Lücke.
- **Im berechneten Gefecht:** Wer die Stadt verteidigt, bekommt 50 % Schutz zusätzlich zum Gelände. Das gilt für die Miliz und für eine Armee in der Stadt.
- Die Mauer schützt jeden, der die Stadt verteidigt, also nach einer Eroberung den neuen Besitzer.

Offen für später: Mauern beschädigen oder mit Artillerie einreißen, Schießen von der Mauer herab, die Darstellung der Mauer auf der Weltkarte.

## Nachtrag 2026-11-19: Die ersten zwei Ausbauten ohne Eisen

Entscheidung von Philipp: Eisen ist am Anfang schwer zu bekommen. Die ersten zwei Ausbauten einer Stadt kosten deshalb nur Holz (5 und 10). Ab dem dritten Ausbau kommt Eisen dazu (16 Holz, 14 Eisen), danach wie gehabt je 6 Holz und 6 Eisen mehr.

## Nachtrag 2026-11-19: Mehr Städte

Entscheidung von Philipp: Städte sollen häufiger vorkommen. Statt etwa einer Stadt je 35 Landfelder (Frage B) gibt es jetzt etwa eine je 22. Der Mindestabstand von 4 Feldern bleibt.

Gemessen über je sechs Karten, Hauptstädte mitgezählt:

| Kartengröße | Vorher | Jetzt |
| --- | --- | --- |
| klein | 7 | 11 |
| mittel | 18 | 28 |
| groß | 34 | 54 |

## Nachtrag 2026-11-19: Gebiet mit drei Feldern Umkreis

Von Philipp entschieden: Mit dem letzten Stufenausbau wächst das Gebiet einer Stadt noch einmal um ein Feld, auf drei Felder Umkreis.

Von Claude ergänzt: Städte lassen sich ohne Ende ausbauen, einen festen letzten Ausbau gibt es also nicht. Als letzter Stufenausbau gilt der, mit dem die Stadt ihre letzte Verbesserung bekommt: bei sechs Verbesserungen ist das Stufe 7. Alle Ausbauten danach bringen wie bisher nur Gold und ändern das Gebiet nicht mehr. Die Sicht der Stadt reicht weiter ein Feld über ihr Gebiet hinaus und wächst deshalb mit. Der Wert steht in `data/rules/city_rules.tres` (`territory_radius_by_level`).
