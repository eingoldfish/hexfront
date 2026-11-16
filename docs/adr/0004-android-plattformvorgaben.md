# ADR 0004 – Android-Plattformvorgaben

- **Status:** Angenommen
- **Datum:** 2026-11-16
- **Entschieden von:** Philipp

## Kontext

Android ist die erste Zielplattform. Schon in Phase 0 baut die CI bei jedem Push eine Debug-APK.
Dafür braucht es ein Export-Preset mit festen Grundwerten. Einige davon lassen sich später
nicht mehr ändern.

## Entscheidung

- **Studio und Spiel:** Sandhuber Interactive · **Hexfront**
- **Paketname:** `com.sandhuber.hexfront`
  - Er lässt sich nach dem ersten Upload in die Play Console **nie mehr ändern**.
  - Für Debug-Builds hängt das Preset kein Suffix an. Debug- und Release-Build ersetzen sich deshalb auf dem Gerät gegenseitig.
- **Ausrichtung:** Querformat mit Drehung nach Lage-Sensor (`sensor_landscape`), also links oder rechts herum.
- **Architektur:** nur `arm64-v8a`.
  - Google Play verlangt 64 Bit.
  - 32-Bit-Geräte (`armeabi-v7a`) werden bewusst nicht unterstützt. Das hält die APK kleiner und den Build schneller.
- **Texturkompression:** `import_etc2_astc=true`. Ohne diese Einstellung bricht Godot den Android-Export ab.
- **Build-Art:**
  - Bis Phase 5 bauen wir mit Godots fertigem Template ohne Gradle. Das ist schnell und einfach in der CI.
  - Für die Veröffentlichung (Phase 6) brauchen wir ein App Bundle (AAB). Dafür richten wir den Gradle-Build ein, das geschieht in einem eigenen PR.
- **Signierung:**
  - Debug-Builds nutzen einen Debug-Keystore. In der CI wird er bei jedem Lauf neu erzeugt.
  - Der Release-Keystore kommt nie ins Repository, nur als GitHub-Secret und bei Philipp lokal gesichert.
  - Er wird erst in Phase 6 erstellt.
- **Immersive Mode:** an. Die System-Leisten sind ausgeblendet.

## Folgen

- `export_presets.cfg` wird mit committet und enthält keine Passwörter oder Keystore-Pfade.
- Die Mindest- und Ziel-SDK-Version bleiben vorerst auf Godots Standard. Vor Phase 6 prüfen wir die aktuellen Play-Store-Vorgaben.
- Weitere Plattformen (iOS, Desktop) bekommen eigene Presets, ohne diese Werte zu berühren.
