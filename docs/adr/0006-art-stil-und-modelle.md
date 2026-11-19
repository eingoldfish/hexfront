# ADR 0006 – Art-Stil, Herkunft der 3D-Modelle und Kartenansicht

- **Status:** Angenommen
- **Datum:** 2026-11-16
- **Entschieden von:** Philipp

## Kontext

Claude Code kann Code schreiben, aber keine guten 3D-Modelle bauen (Roadmap, Abschnitt
„Risiken“). Der Stil soll stilisiertes Low-Poly mit klaren Farben und gut lesbaren Einheiten
sein. Die endgültige Herkunft der Modelle lässt sich erst sinnvoll entscheiden, wenn der
Gefechts-Prototyp (Phase 2) zeigt, wie viel Detail die Einheiten brauchen.

## Optionen

| Option | Kosten / Lizenz | Bewertung |
| --- | --- | --- |
| Kenney-Asset-Packs | kostenlos, CC0 | einheitlich, sofort verfügbar, aber sehr simpel und weit verbreitet |
| Synty (POLYGON-Reihe) | einmaliger Kauf, Lizenz pro Entwickler | professionell, Militär-Packs vorhanden; wirkt oft „schon gesehen“ |
| Eigene Modelle (Blender) | Zeit oder Auftragskosten | eigener Stil, größter Aufwand |
| KI-generierte Modelle | günstig | uneinheitlicher Stil, Lizenzlage teils unklar |

## Entscheidung

### Zwei Stufen

1. **Gelände wird prozedural im Code erzeugt.**
   - Flach schattierte Low-Poly-Hexfelder mit fester Farbpalette.
   - Dazu einfache Formen für Wald (Bäume), Hügel, Gebirge und Hochgebirge.
   - Kostet nichts und lässt sich per Screenshot automatisch prüfen.
2. **Truppen und Städte bekommen vorerst Kenney-Platzhalter** (CC0).
   - Die endgültige Quelle entscheiden wir nach dem Gefechts-Prototyp in Phase 2.
   - Zur Wahl stehen Synty, eigene Modelle oder ein Auftrag.

### Austauschbar von Anfang an

Die Darstellung kennt keine konkreten Modelle, sondern nur **Visual-Sets** als Godot-Ressourcen (`.tres`):

- `TerrainVisualSet` ordnet jeder Kombination aus Klima/Boden, Relief und Wald ein Mesh zu, dazu optionale Deko-Meshes wie Bäume oder Felsen.
  - Woher ein Mesh kommt, ist der Darstellung egal: prozedural erzeugt oder aus einer importierten `.glb`-Datei.
  - Die Weltkarte füttert damit ihre MultiMeshes.
- `UnitVisualSet` (ab Phase 2) und `CityVisualSet` (ab Phase 3) funktionieren genauso. Sie ordnen jeder Truppen- oder Stadtart eine Szene zu.
- Das aktive Set wird an genau einer Stelle gewählt.
  - Ein Wechsel auf andere Modelle heißt: neues Set anlegen und dort eintragen.
  - Spiellogik und Darstellungscode bleiben unverändert.
- Die Sets liegen in `assets/visual_sets/` und gehören zur Darstellung, nicht zu den Spielinhalten in `data/`.

### Kartenansicht

- Die Weltkarte wird **schräg von oben** gezeigt, wie bei Polytopia:
  - feste Blickrichtung, 40° geneigt (bis 2026-11-19 ungefähr 50°; von Philipp mit den Debug-Reglern ausprobiert und geändert)
  - kein Drehen der Kamera
- **Orthografische Projektion:**
  - Felder sind vorn und hinten gleich groß, wie bei Polytopia.
  - Das hält die Karte auf dem kleinen Bildschirm gut lesbar.
- **Bedienung:**
  - Mit einem Finger wird geschwenkt.
  - Zoomen geht per Pinch, am Desktop per Mausrad.
  - Die Kamera bleibt innerhalb der Karte.
  - Beim stärksten Zoom ist ein Feld mindestens etwa 48 dp groß (Touch-Ziel laut CLAUDE.md).
- Die Gefechtsansicht (Phase 2) bekommt eine eigene Kamera. Für ihre Steuerung gibt es dann ein eigenes ADR.

## Folgen

- Bis Phase 2 sehen Truppen und Städte bewusst nach Platzhaltern aus.
- Ein späterer Modellwechsel betrifft nur `assets/` und die Visual-Sets. Für eine gekaufte Lizenz (z. B. Synty) braucht es dann ein kurzes ADR mit den Lizenzbedingungen.
- Kenney-Assets landen unverändert in `assets/` mit ihrer Lizenzdatei.
