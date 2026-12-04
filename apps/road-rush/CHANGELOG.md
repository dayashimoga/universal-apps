# Road Rush Changelog

Append-only history for `apps/road-rush`.

## [Unreleased]

### 2026-12-04 — Stage 4 / Phase 4.1 / Subphase 4.1.1 (Foundation)
- Authored standalone documentation (`README.md`, `CHANGELOG.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/TECHNICAL_ARCHITECTURE.md`, `docs/UI_SPEC.md`, `docs/SECURITY.md`).
- Initialized Godot 4.3 project (`project.godot`, `export_presets.cfg`, `.gitignore`) and headless test runner (`addons/gut/`).
- Implemented decoupled 60 Hz deterministic simulation core (`src/sim/game_config.gd`, `prng.gd`, `vehicle_state.gd`, `collision.gd`, `traffic_gen.gd`, `simulation.gd`) with swept-AABB hitboxes and provably fair open-corridor traffic invariants.
- Implemented unified input normalizer (`src/input/input_normalizer.gd`), neon 2.5D `RendererBridge` (`src/render/renderer_bridge.gd`), HUD controller (`src/ui/hud_controller.gd`), and playable `scenes/Main.tscn` (`src/main.gd`).
- Verified headless Godot tests (including 10,000-tick solvability invariant) and `gdlint` cleanly.
