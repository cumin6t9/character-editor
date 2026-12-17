# Contributing to character-editor

Thanks for your interest. Issues and pull requests are welcome.

## Setup

Requires Godot **4.7.2 stable**.

```sh
git clone https://github.com/cumin6t9/character-editor.git
cd character-editor
godot --headless --path . --import   # once, fresh clone: build class cache
godot --path .
```

## Tests

```sh
godot --headless --path . --import
godot --headless --path . scenes/test_suite.tscn
```

Model modules are scene-free by design; keep new logic in model modules where possible and cover it with headless checks. CI runs the same import + suite on every push and
pull request; please make sure it passes locally before opening a PR.

## Pull requests

- Keep changes scoped: one fix or feature per PR, with a short
  explanation of what changed and why.
- Match the existing GDScript style; no new addons/dependencies without
  discussing it in an issue first.
- Update docs (README / docs/STATUS.md) when behaviour or controls change.
- Note honestly what you verified: headless tests, editor run, playtest.

## Licence of contributions

This project is MIT-licensed (see LICENSE). By contributing you agree your contribution is licensed under MIT. Everything in the repo is original/procedural; do not add external assets without recorded provenance and a compatible licence in NOTICE.
