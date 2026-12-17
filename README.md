# Character Editor

[![CI](https://github.com/cumin6t9/character-editor/actions/workflows/ci.yml/badge.svg)](https://github.com/cumin6t9/character-editor/actions/workflows/ci.yml)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-green.svg)](LICENSE)
[![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478cbf.svg)](https://godotengine.org/)

**Godot 4 pose editor and animation timeline for a procedural 3D
mannequin** — click/drag joint posing with synced sliders, a pose
catalogue, pose/camera/property keyframe tracks with scrub and loop,
and a spring-chain secondary-motion demo. Pure GDScript, no addons.

> **Status: slice 1, not yet playtested end-to-end by the owner.**
> Headless tests pass in CI. The mannequin is procedural (capsules built
> in code) — a rigged character with morphs/clothing is future work, not
> in this slice. See [`docs/STATUS.md`](docs/STATUS.md).

## Features

- **Pose joint editor** — click a joint marker, drag to rotate, or use
  the XYZ sliders; drag and sliders edit the same state and stay in sync
- **Locks, undo/redo, reset** — pin joints against edits and pose reset
- **Pose catalogue** — save/load/delete named poses with tags,
  favourites, and recent list; crash-safe JSON storage
- **Timeline sequencer** — pose, camera, and property tracks; keyframe
  at the playhead, scrub, loop playback (seeded 2-second wave demo)
- **Spring-chain demo** — verlet secondary motion anchored at the chest,
  amount slider included
- **Orbit camera, persisted settings/keybinds**
- **Scene-free model modules** covered by headless tests — the pose,
  timeline, catalogue, undo, save, and spring logic can be reused
  outside the editor shell

## Quickstart

Requires Godot **4.7.2**.

```bash
git clone https://github.com/cumin6t9/character-editor.git
cd character-editor
godot --path . --import   # first run / fresh clone: build class cache
godot --path .
```

## Controls

- **Click a joint marker** to select it; **drag** to rotate it
  (horizontal = Z, vertical = X). The XYZ sliders edit the same state
  and stay in sync with dragging — use either.
- **Lock joint** pins a joint against edits and pose reset.
- **Undo/Redo** buttons or Ctrl+Z / Ctrl+Y. **R** resets the pose,
  **F** reframes the camera.
- **Right-drag** orbits, **mouse wheel** zooms.
- **Pose catalogue**: name a pose, save it, double-click (or Load) to
  apply, Delete to remove. Stored in `user://catalogue.json`.
- **Timeline**: Space or Play/Pause plays the seeded 2-second loop
  (wave pose + camera move + spring amount). Scrub with the slider;
  **Key pose** / **Key camera** drop keyframes at the playhead.
- **Spring amount** slider scales the secondary-motion demo chain.

## Tests

```bash
godot --headless --path . --import
godot --headless --path . scenes/test_suite.tscn
```

CI runs the same import + suite on every push and pull request.

## Modules

| Path | What |
|---|---|
| `scripts/pose/pose_model.gd` | Joint-rotation pose state, locks, blend, JSON |
| `scripts/pose/mannequin.gd` | Procedural capsule mannequin + joint markers/picking |
| `scripts/timeline/timeline_model.gd` | Tracks (property/pose/camera), keyframes, sampling, loop |
| `scripts/core/catalogue_store.gd` | Named entries, tags, favourites, recent |
| `scripts/core/undo_stack.gd` | Bounded snapshot undo/redo |
| `scripts/core/save_util.gd` | Crash-safe JSON save (temp + rename) |
| `scripts/core/settings.gd` | Settings + keybinds, persisted |
| `scripts/spring/spring_chain.gd` | Verlet spring chain for secondary motion |
| `scripts/ui/main.gd` | Editor shell wiring the modules together |

## Roadmap

1. Owner playtest of drag/slider feel and timeline workflow.
2. Original rigged mannequin asset (blendshapes) to unlock creator
   features: morphs/body sliders, clothing, anti-clip, materials.
3. Animation import/export; screenshot/GIF; web export demo if
   performance allows.

## Contributing

Issues and pull requests are welcome — see
[CONTRIBUTING.md](CONTRIBUTING.md). Good starting points are labelled
[`good first issue`](https://github.com/cumin6t9/character-editor/labels/good%20first%20issue).

## Licence

MIT — see [LICENSE](LICENSE). Asset provenance: [NOTICE](NOTICE)
(everything here is original/procedural; no external assets).
