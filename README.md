# The Blank Atlas / 空白の地図帳

> *"The blank places on the map aren't empty—they're just waiting to be remembered."*  
> *「空白のページは、思い出されるのを待つ場所。」*

A cozy, bilingual (**English / 日本語**) coastal cartography RPG prototype built in **Godot 4.8** (`GL Compatibility`), featuring **Brinewick Coast / 潮風村の海岸** — an exploration diorama with fog-clearing lantern mechanics, Memory Ink restoration, a 3-stage shy tide-pool spirit encounter, and beacon triangulation.

---

## Play & Download

- **Play in Browser (GitHub Pages)**: https://dcpearl84-pixel.github.io/the-blank-atlas/
- **Download Android APK (GitHub Releases)**: https://github.com/dcpearl84-pixel/the-blank-atlas/releases/latest

---

## Prototype Highlights

- **Bilingual Live Toggle (`EN / 日本語`)**: Switch languages seamlessly at any time—even mid-dialogue—backed by [localization.csv](prototype/data/localization.csv).
- **Brinewick Coast 3D Diorama**: Painted watercolor-textured diorama (`diorama_restoration.gdshader`) that blooms from warm sepia sketchbook parchment into full color along a radial **Memory Ink** wavefront.
- **Lantern & Tip-Toe Puzzle**: Toggle **Ember's** lantern to pierce harbor mist and creep gently toward **Pocha** across the Tide Pools without spooking it.
- **Mobile & Desktop Ready**: Supports keyboard/mouse, gamepads, automatic safe-area margins, and an on-screen analog tip-toe thumbstick (`TouchControlsOverlay`, toggleable `Auto / On / Off` in Settings).

## Controls

| Action | Desktop | Touch / Mobile |
|---|---|---|
| Move | `WASD` / Arrow Keys | Virtual Left Thumbstick |
| Tip-Toe (Gentle Walk) | Hold `Shift` | Push thumbstick lightly (`< 55%` inside ring) |
| Interact / Advance Text | `E` / `Space` / Click | `Interact` Button / Tap dialogue box |
| Toggle Ember's Lantern | `Q` / `F` | `Lantern` Button |
| Living Atlas / Settings | `Tab` / `Esc` / `M` | `Atlas` / `Settings` HUD Buttons |

---

## Running & Building Locally (Godot 4.8)

- **Play in Editor / CLI**:
  ```powershell
  Godot_v4.8-stable_win64.exe --path prototype
  ```
- **Run Headless Smoke Tests** (`9/9` verified groups):
  ```powershell
  Godot_v4.8-stable_win64_console.exe --headless --path prototype --import --quit
  Godot_v4.8-stable_win64_console.exe --headless --path prototype --script res://tests/run_smoke_tests.gd
  ```
- **Export Web & Android APK**: Open `prototype/project.godot` in Godot 4.8 with **Export Templates (`4.8.stable`)** and use the configured `Web` and `Android` presets in [export_presets.cfg](prototype/export_presets.cfg).

---

## Design Documentation

- [Concept Brief](concept-brief.md)
- [Opening Scene Script (EN/JA)](opening-scene.md)
- [First Region Design](first-region.md)
- [Party Members](party-members.md)
- [Bilingual Glossary](bilingual-glossary.md)
- [Pitch Sheet](pitch-sheet.md)
