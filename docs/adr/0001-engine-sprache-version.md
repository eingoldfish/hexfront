# ADR 0001 – Engine, Sprache und Version

- **Status:** Angenommen
- **Datum:** 2026-11-16
- **Entschieden von:** Philipp

## Kontext

Hexfront ist ein rundenbasiertes 4X-Spiel mit einer Echtzeit-Gefechtsansicht in 3D (Low-Poly).
Zuerst erscheint es für Android, danach für iOS und Desktop. Claude Code ist Hauptentwickler und
muss möglichst ohne Klicks im Editor bauen, testen und prüfen können. Die Begründung der
Engine-Wahl steht in `docs/roadmap.pdf` (Abschnitt „Engine-Optionen“).

## Optionen

| Thema | Optionen |
| --- | --- |
| Engine | Godot 4.7 · Unity 6 · Unreal 5 · Bevy · Defold |
| Sprache | GDScript (statisch typisiert) · C# |
| Renderer | Mobile (Vulkan) · Compatibility (OpenGL ES 3) |
| Testframework | GUT · gdUnit4 |

## Entscheidung

- **Engine: Godot 4.7.2** im Standard-Build, nicht .NET.
  - Patch-Updates innerhalb von 4.7.x sind ohne ADR erlaubt.
  - Für sie müssen lokal und in der CI dieselben Versionen laufen.
  - Ein Wechsel auf 4.8 oder neuer braucht ein neues ADR.
- **Sprache: GDScript, durchgehend statisch typisiert.** Kein C#.
  - C#-Exporte für Mobile waren lange experimentell, das ist für ein Android-first-Spiel zu riskant.
  - Rechenintensive Teile können später gezielt per GDExtension ausgelagert werden. Dafür ist ein eigenes ADR nötig.
- **Renderer: Mobile.**
  - Ziel sind Android-Geräte der Mittelklasse mit Vulkan.
  - In Phase 6 prüfen wir auf einem schwachen Gerät, ob Compatibility als Ausweich-Renderer nötig ist.
- **Testframework: GUT** in `addons/gut/`.
  - Die Simulation ist reines GDScript ohne Szenen, deshalb reicht GUT.
  - GUT lässt sich einfach headless in der CI starten.

## Folgen

- `project.godot` bleibt bei `config/features=PackedStringArray("4.7", "Mobile")`.
- Die CI lädt genau Godot 4.7.2 und die passenden Export-Templates.
- Effekte, die nur unter Forward+ verfügbar sind, kommen nicht in Frage.
