# Character Editor

Pose and timeline editor for a procedural mannequin, built with
[Godot 4](https://godotengine.org/). Slice 1: pose a mannequin, save
poses to a catalogue, sequence poses/camera/property tracks on a
timeline, with a spring-chain secondary-motion demo.

> Status: slice 1, freshly extracted as a standalone tool. Headless
> tests pass in CI; not yet playtested end-to-end by the owner. The
> mannequin is procedural (capsules built in code) — a rigged
> character with morphs/clothing is future work, not in this slice.

## Run

Requires Godot 4.7.2.

```bash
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
- **Spring amount** slider scales the secondary-motion demo chain
  anchored at the chest.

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

Model modules are scene-free and covered by headless tests:

```bash
godot --headless --path . --import
godot --headless --path . scenes/test_suite.tscn
```

## Licence

MIT — see [LICENSE](LICENSE). Asset provenance: [NOTICE](NOTICE)
(everything here is original/procedural; no external assets).
