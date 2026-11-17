# ADR 0010 – Kampfformel und Auto-Resolve

- **Status:** Angenommen
- **Datum:** 2026-11-17
- **Entschieden von:** Philipp

## Kontext

Architekturregel 5 verlangt eine einzige Kampfformel für das gespielte Gefecht und für
Auto-Resolve. Die Abnahme von Phase 2 verlangt, dass Auto-Resolve im Mittel kaum vom gespielten
Ergebnis abweicht. An dieser Formel hängt später die Balance aller Epochen.

Phase 2 bringt drei Truppenarten der Epoche 1: Infanterie, Maschinengewehr und Artillerie.

## Optionen

### A. Wie rechnet Auto-Resolve?

1. **Geschlossene Formel.** Aus den Werten beider Armeen wird in wenigen Rechenschritten ein Ergebnis bestimmt. Das ist sehr schnell. Es ist aber eine zweite Berechnung neben dem Gefecht, die dauerhaft gegen das Gefecht abgeglichen werden muss und bei jeder neuen Truppenart auseinanderlaufen kann.
2. **Dieselbe Gefechts-Simulation ohne Bild.** Auto-Resolve spielt das Gefecht mit der Gefechts-KI auf beiden Seiten durch, nur ohne Darstellung und so schnell wie möglich. Es gibt dann nur eine Berechnung. Der Unterschied zum gespielten Gefecht ist allein, wie gut der Mensch gegenüber der KI spielt.

### B. Zufall im Schaden

1. **Fester Schaden pro Schuss.** Gut vorhersehbar, aber gleiche Gefechte verlaufen immer gleich.
2. **Trefferwurf pro Figur.** Jede Figur trifft mit einer Wahrscheinlichkeit, ein Treffer macht festen Schaden. Deckung und Entfernung ändern die Trefferchance. Das Ergebnis streut leicht, die Wirkung von Deckung ist gut ablesbar.

## Entscheidung

### Eine Simulation für beide Wege (Option A2)

- Das Gefecht läuft in `src/sim/combat/` als Simulation in festen Schritten (10 pro Sekunde).
- Alle Werte sind ganze Zahlen, auch die Positionen (in Zentimetern). Damit ist ein Gefecht bei gleichen Befehlen auf jedem Gerät gleich.
- Die Gefechtsansicht lässt die Schritte in Echtzeit laufen und bewegt die Figuren dazwischen weich. Beim Vorspulen (2-fach, 5-fach, ADR 0009) laufen pro Sekunde entsprechend mehr Schritte. Auto-Resolve lässt dieselben Schritte ohne Bild durchlaufen.
- Zufall kommt aus einem eigenen Strom der `GameRng`, abgeleitet aus Runde und Gefecht. Der Hauptstrom der Partie wird nicht verbraucht.
- ADR 0002 bleibt gültig: In Spielstand und Replay steht nur das Ergebnis (`BattleResolvedCommand`), nicht der Verlauf.

### Werte einer Truppenart (in `data/units/`)

| Wert | Bedeutung |
| --- | --- |
| `figures` | Zahl der Figuren im Trupp |
| `hit_points_per_figure` | Lebenspunkte je Figur |
| `battle_speed` | Tempo im Gefecht |
| `range_min`, `range_max` | Reichweite, mit Mindestabstand für Artillerie |
| `fire_interval` | Zeit zwischen zwei Salven |
| `accuracy_percent` | Trefferchance auf freiem Feld |
| `damage` | Schaden je Treffer |
| `setup_time` | Aufbauzeit nach einer Bewegung, bevor geschossen wird |
| `blast_radius` | Flächenwirkung (nur Artillerie) |
| `effectiveness` | Schaden in Prozent gegen jede Zielklasse |

### Ablauf einer Salve (Option B2)

1. Ein Trupp schießt nur im Stehen, nach Ablauf seiner Aufbauzeit und wenn er das Ziel sieht.
2. **Jede lebende Figur** macht einen Trefferwurf. Ein halb aufgeriebener Trupp schießt also halb so stark.
3. Trefferchance = `accuracy_percent` × Deckung des Ziels × Abzug bei großer Entfernung.
4. Schaden je Treffer = `damage` × `effectiveness` gegen die Zielklasse.
5. Der Schaden geht auf die Lebenspunkte des Trupps. Sinken sie unter eine Figurengrenze, fällt eine Figur aus.
6. Artillerie trifft eine Fläche. Die Granate schlägt mit Verzögerung dort ein, wo das Ziel beim Abschuss stand.

### Gelände

| Gelände | Wirkung |
| --- | --- |
| Wald | Trefferchance auf Truppen im Wald deutlich geringer. Durch Wald hindurch gibt es keine Sicht. |
| Hügel | Größere Reichweite für Truppen auf der Höhe. |
| Fluss | Halbes Tempo beim Durchqueren, keine Deckung. |

Die Prozentwerte stehen in `data/`, nicht im Code.

### Rollen der drei Truppenarten

| Truppe | Stärke | Schwäche |
| --- | --- | --- |
| Infanterie | beweglich, keine Aufbauzeit, nutzt Deckung | verliert im offenen Anlauf gegen das MG |
| Maschinengewehr | hohe Feuerrate, hält offene Flächen | langsam, lange Aufbauzeit, wird von Artillerie überreicht |
| Artillerie | sehr große Reichweite, Flächenschaden | Mindestabstand, langsame Salven, trifft bewegte Ziele schlecht, wehrlos im Nahbereich |

Daraus ergibt sich ein Kreis: Infanterie schlägt Artillerie, wenn sie herankommt. Das MG schlägt
anlaufende Infanterie. Artillerie schlägt das aufgebaute MG.

### Zahlen

Dieses ADR legt die Struktur fest, nicht die endgültigen Zahlen. Die Startwerte werden so
gewählt, dass ein Gefecht vier gegen vier Truppen bei normalem Tempo etwa zwei Minuten dauert. Danach werden sie mit
vielen berechneten Gefechten und Philipps Handy-Tests eingestellt. Änderungen an den Zahlen in
`data/` brauchen kein neues ADR, Änderungen am Ablauf der Salve schon.

### Folgen auf der Weltkarte

- Jede Truppe (`Unit`) bekommt Lebenspunkte, die im Spielstand stehen. Das ändert das Speicherformat. Nach dem Nachtrag zu ADR 0003 darf Version 1 dafür direkt geändert werden.
- Eine Truppe ohne Lebenspunkte wird aus der Armee entfernt, eine Armee ohne Truppen von der Karte.

## Folgen

- Gefechte lassen sich vollständig headless testen. Die CI kann viele Gefechte durchrechnen.
- Ein Balance-Test prüft den Kreis der drei Truppenarten und die Gefechtsdauer.
- Die Abnahme „Auto-Resolve weicht kaum ab“ wird messbar: gespielte Gefechte gegen berechnete Gefechte derselben Aufstellung.
- Rechenzeit: Drei Minuten Gefecht sind 1.800 Schritte mit höchstens acht Trupps. Das ist auch bei vielen Bot-Gefechten pro Runde unkritisch und wird gemessen.
- Spätere Truppenarten (Panzer, Flugzeuge) brauchen neue Zielklassen in `effectiveness`, aber keine neue Formel.

## Nachtrag 2026-11-17: Artillerie trifft vorrückende Infanterie

Entscheidung von Philipp nach dem Abgleich auf echten Arenen:

- Die Flugzeit einer Granate beträgt 1,0 statt 1,5 Sekunden. Infanterie im normalen Tempo kommt damit nicht mehr rechtzeitig aus dem Einschlag.
- Die Schwäche „trifft bewegte Ziele schlecht“ aus der Rollentabelle gilt nur noch für Truppen, die schneller sind als Infanterie. Die übrigen Schwächen der Artillerie bleiben: Mindestabstand, langsame Salven, wehrlos im Nahbereich.
- Grund: Ohne diese Änderung überrannten vier Infanterie-Trupps eine gemischte Armee in 85 % der berechneten Gefechte, weil die Artillerie gegen sie wirkungslos war.
- Ebenfalls eingestellt: 60 statt 40 Lebenspunkte je Figur bei MG und Artillerie, 200 statt 150 % Wirkung der Artillerie gegen MG-Besatzungen.
- Der Ablauf einer Salve ist unverändert. Geändert wurden nur Werte in `data/`.

## Nachtrag 2026-11-17: Truppen des einen Zeitalters (ADR 0011)

Mit ADR 0011 spielt das Spiel im Zeitalter der Musketen. Für die Kampfformel heißt das:

- **Unverändert:** eine Simulation für gespieltes und berechnetes Gefecht, der Ablauf einer Salve, die Wirkung des Geländes.
- **Rollentabelle ersetzt:** Das Maschinengewehr entfällt, die Kavallerie kommt dazu.

| Truppe | Stärke | Schwäche |
| --- | --- | --- |
| Infanterie | schwere Musketensalve, hält Kavallerie auf | lädt lange nach, kurze Reichweite, leidet unter Artillerie |
| Kavallerie | sehr schnell, stark im Nahkampf, reitet Geschütze nieder | wenige Figuren, verliert gegen die Salve der Infanterie |
| Artillerie | große Reichweite, Flächenschaden gegen Infanterie | Aufbauzeit, braucht freie Sicht, im Nahkampf wehrlos |

- **Neuer Kreis:** Infanterie schlägt Kavallerie, Kavallerie schlägt Artillerie, Artillerie schlägt Infanterie.
- **Nahkampf** ist keine eigene Regel, sondern eine Waffe mit sehr kurzer Reichweite (2,5 m).
- **Freie Sicht:** Neuer Wert `indirect_fire` je Truppenart. Kanonen haben ihn nicht und brauchen wie Musketen freie Sicht. Wald zwischen Geschütz und Ziel schützt also.
- Die Nachträge zur Granaten-Flugzeit und zu den Lebenspunkten der Geschützbesatzung gelten weiter.
