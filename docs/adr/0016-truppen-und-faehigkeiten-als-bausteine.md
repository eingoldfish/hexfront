# ADR 0016 – Truppen und Fähigkeiten als Bausteine

- **Status:** Angenommen
- **Datum:** 2026-11-17
- **Entschieden von:** Philipp

## Kontext

Neue Truppen sollen sich später leicht hinzufügen lassen, auch mit neuen Funktionen. In
Simulation, KI und Ansicht darf kein Truppenname fest verdrahtet sein (Architekturregel 6).
Weitere Truppen kommen über den Entwicklungsbaum (ADR 0011).

Im ersten Prototyp war eine Truppenart eine flache Liste von Werten (`range_max`,
`fire_interval`, `blast_radius`, `indirect_fire` …). Jede neue Funktion hieß: ein neuer Wert
in `UnitType` und eine neue Abfrage in `BattleSim`. Das wächst mit jeder Truppe an einer
einzigen Stelle zusammen.

## Offene Fragen

### A. Wie kommen neue Funktionen dazu?

1. **Nur Werte und Schalter in `UnitType`.** Wie im ersten Prototyp. Eine neue Truppe mit bekannten Funktionen ist nur eine Datei. Jede neue Funktion ändert aber `BattleSim`.
2. **Bausteine.** Eine Truppenart ist in den Daten aus Teilen zusammengesetzt: Grundwerte, Merkmale, eine Liste von Fähigkeiten und ein Verhalten. Jeder Baustein-Typ ist ein kleines eigenes Skript mit eigenen Tests. `BattleSim` ruft die Bausteine über eine feste Schnittstelle auf und kennt ihren Inhalt nicht.
3. **Ein eigenes Skript je Truppenart.** Sehr frei, aber gleiche Logik wird kopiert, und zwei Truppen lassen sich nicht aus denselben Teilen mischen.
4. **Regeln ganz als Daten,** ohne Skripte, mit einer eigenen kleinen Regelsprache. Viel Aufwand für wenig Nutzen.

**Empfehlung: Option 2.**

### Vorgeschlagener Aufbau

Eine Truppenart (`UnitType` in `data/units/`) behält ihre Werte für die Weltkarte
(Bewegungspunkte, Sichtweite, Gebirgsfähigkeit) und bekommt einen Teil für das Gefecht:

| Teil | Inhalt | Beispiel |
| --- | --- | --- |
| Grundwerte | Zahl der Figuren, Lebenspunkte je Figur, Tempo, Platzbedarf | 5 Figuren, schnell |
| Merkmale (`tags`) | freie Kennzeichen aus den Daten | `mounted`, `foot`, `gun` |
| Fähigkeiten (`BattleAbility`) | was eine Figur tun kann | Musketensalve, Säbelhieb, Kanonenschuss |
| Verhalten (`FigureBehavior`) | wie eine Figur selbst entscheidet (ADR 0017) | „sucht Geschütze“ |

**Merkmale statt Namen.** Wo Regeln von der Art des Ziels abhängen, fragen sie Merkmale ab, nie
den Namen der Truppe: Wirkung gegen `mounted`, langsamer im Wald für `mounted`, Vorliebe für
Ziele mit `gun`. Eine neue Truppe mit dem Merkmal `mounted` verhält sich sofort richtig.

**Fähigkeiten** sind Ressourcen mit Skript. Die Simulation fragt jede Fähigkeit: „Kannst du
jetzt etwas tun?“ und „Dann tu es.“ Die Fähigkeit wirkt nur über eine schmale Schnittstelle
auf das Gefecht (Schaden zufügen, Geschoss abschicken, Zustand setzen). Sie greift nicht in
die Innereien der Simulation.

Für den Prototyp reicht **ein** Fähigkeiten-Typ, der Angriff:

- Reichweite (kleinste und größte), Zeit zwischen zwei Angriffen, Aufbauzeit nach einer Bewegung
- Trefferchance, Schaden, Wirkung je Merkmal des Ziels
- braucht freie Sicht ja/nein
- Wirkung: eine Figur oder eine Fläche, sofort oder nach Flugzeit

Daraus entstehen Muskete, Säbel und Kanone nur durch Werte. Später kommen weitere Typen dazu,
ohne dass `BattleSim` sich ändert:

| Spätere Fähigkeit | Art |
| --- | --- |
| Sturmangriff | Bonus nach Anlauf |
| Karree | vom Spieler ausgelöst, ändert Zustand der Truppe |
| Bogenschuss (Haubitze, Mörser) | Angriff ohne freie Sicht |
| Verschanzen, Heilen, Moral | Zustände und Wirkungen |

Jede davon bräuchte nach ADR 0011 ein eigenes ADR zum Spieldesign. Die Technik dafür liegt dann bereit.

**Vom Spieler ausgelöste Fähigkeiten** bringen in ihren Daten Symbol und Beschriftung mit. Die
Leiste im Gefecht erzeugt daraus Knöpfe (ADR 0013). Im Prototyp gibt es noch keine.

**Darstellung.** Das `UnitVisualSet` aus ADR 0006 ordnet jeder Truppenart über ihre Kennung eine
Szene zu. Fähigkeiten nennen in den Daten einen Schlüssel für ihre Darstellung (Rauch,
Geschoss). Die Ansicht schlägt nur nach. Fehlt ein Eintrag, zeigt sie einen neutralen
Platzhalter und stürzt nicht ab.

### B. Was kostet eine neue Truppe?

Das Ziel dieses ADR, zum Nachprüfen:

| Fall | Arbeit |
| --- | --- |
| Neue Truppe aus bekannten Bausteinen (zum Beispiel Jäger mit weiter reichender Muskete) | eine `.tres`-Datei, ein Eintrag im Katalog, ein Eintrag im Visual-Set. Kein Code. |
| Neue Truppe mit neuer Funktion | ein neues Fähigkeiten-Skript mit Tests, dann wie oben. `BattleSim`, KI und Ansicht bleiben unverändert. |
| Neue Art zu entscheiden | ein neuer Baustein für das Verhalten (ADR 0017) |

### C. Wie stellen wir sicher, dass keine Namen im Code landen?

1. **Nur durch Review.**
2. **Durch zwei Tests.** Ein Test durchsucht `src/` nach den Kennungen aus `data/units/` und schlägt fehl, wenn eine im Code steht. Ein zweiter Test baut eine erfundene vierte Truppenart nur aus Testdaten und lässt sie ein Gefecht bestreiten.

**Empfehlung: Option 2.** Das kostet wenig und hält die Regel dauerhaft.

Heute steht `infantry` nur in `data/rules/army_rules.tres` (Startarmee). Das sind Daten und bleibt so.

### D. Wo liegen die Bausteine?

Vorschlag ohne Alternativen:

```
src/sim/combat/abilities/    # Fähigkeiten-Typen
src/sim/combat/behaviors/    # Bausteine für das Verhalten (ADR 0017)
data/units/                  # Truppenarten, setzen Bausteine zusammen
data/battle/                 # Gefechtsregeln, Geländearten (ADR 0014)
```

Alle Bausteine erben von `Resource` oder `RefCounted`, nie von `Node` (Architekturregel 1).

## Entscheidung

Philipp hat am 2026-11-17 alle Empfehlungen angenommen:

| Frage | Entscheidung |
| --- | --- |
| A. Neue Funktionen | Option 2: Bausteine. |
| B. Aufwand je Truppe | wie beschrieben, als Maßstab |
| C. Namen im Code | Option 2: zwei Tests. |
| D. Ordner | wie vorgeschlagen |

## Folgen

- `UnitType` wird größer, bleibt aber für die Weltkarte unverändert nutzbar.
- Ein Gefecht wird nicht zwischengespeichert (ADR 0012). Fähigkeiten müssen also nicht serialisierbar sein.
- Der Prototyp bringt drei Truppenarten mit: Infanterie, Kavallerie, Artillerie. Sie unterscheiden sich nur durch Daten.
- Die Startwerte werden grob eingestellt, sodass alle drei Truppen brauchbar sind. Feines Balancing kommt später.
