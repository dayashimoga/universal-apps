# Road Rush

Neon 2D/2.5D arcade car-obstruction avoidance game built in **Godot 4.3** using pure **GDScript** with a deterministic simulation core (`src/sim/`) decoupled from the `RendererBridge` visual layer (`src/render/`).

## Quick Start

```bash
# Lint GDScript sources and tests
gdlint src/ tests/

# Run headless GUT test suite (run --import once on a fresh checkout)
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit
```

## Architecture Highlights
- `src/sim/` — Frame-rate-independent (`60 Hz`) simulation (`simulation.gd`, `traffic_gen.gd`, `collision.gd`, `vehicle_state.gd`, `prng.gd`, `game_config.gd`) with **provably fair corridor traffic generation**.
- `src/input/` — Multi-input normalizer (`input_normalizer.gd`) supporting keyboard, swipe/dual-zone touch, and controller deadzones/sensitivity.
- `src/render/` — `RendererBridge` (`renderer_bridge.gd`) rendering deep-indigo asphalt, glowing magenta 2.5D lane dividers/shoulders, vehicle trails, and camera trauma.
- `src/ui/` & `scenes/` — Responsive HUD, dual-touch zones, pause/retry controls, and `Main.tscn` orchestrator.

## Documentation
- [Product Requirements](docs/PRODUCT_REQUIREMENTS.md)
- [Technical Architecture](docs/TECHNICAL_ARCHITECTURE.md)
- [UI/UX & Design System](docs/UI_SPEC.md)
- [Security & Privacy](docs/SECURITY.md)
- [Changelog](CHANGELOG.md)
