CASTLE GUARDIANS 3D - PROTOTYP (Godot 4)

INSTALLATION:
1. ZIP-Datei vollstaendig entpacken.
2. Godot 4 starten.
3. Im Projektmanager auf "Import" klicken.
4. Die Datei project.godot im entpackten Ordner auswaehlen.
5. "Import & Edit" anklicken.
6. Im Editor F6 oder den Play-Button druecken.

NEUE FUNKTIONEN:
- 3D-Spielfeld mit schraeg/isometrischer Kamera.
- Burg, Weg, Spawnpunkt und Bauplaetze in 3D.
- Held auf einem Tiger (prozedurale Platzhalter-Modelle).
- Goldener Kreis zeigt den automatischen Angriffsbereich.
- Held greift Gegner automatisch an, sobald sie im Kreis sind.
- Tuerme koennen gebaut und bis Stufe 3 verbessert werden.
- Upgrades veraendern sichtbar Hoehe, Dachfarbe, Ringe, Flagge und Kristall.
- Gegnerwellen, Gold und Burg-Lebenspunkte.

STEUERUNG:
- WASD oder Pfeiltasten: Held bewegen.
- Klick auf einen goldenen Bauplatz: Turm bauen (60 Gold).
- Klick auf einen Turm: Upgrade (50 Gold fuer Stufe 2, 100 Gold fuer Stufe 3).
- Leertaste oder Button oben rechts: naechste Welle starten.
- R: nach Niederlage neu starten.

HINWEIS:
Dies ist ein 3D-Prototyp mit aus Grundformen zusammengesetzten Modellen.
Die Kamera ist isometrisch angelehnt. Die Modelle sind noch keine finalen
hochaufloesenden 3D-Assets. Touch-Steuerung fuer Android/iOS wird in einem
spaeteren Schritt ergaenzt.

FIX 3: Kamerawinkel wird direkt ueber rotation_degrees gesetzt; look_at() wird nicht mehr verwendet.
