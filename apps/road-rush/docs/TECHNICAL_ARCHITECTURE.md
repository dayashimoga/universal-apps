# Road Rush — Technical Architecture

## 1. Layered Separation (`sim/` vs `render/` vs `ui/`)

```text
+-------------------+     +------------------------------------------+
| src/input/        | --> | src/sim/Simulation (60 Hz deterministic) |
| InputNormalizer   |     |  - GameConfig, SeededRng, VehicleState   |
+-------------------+     |  - CollisionDetector, FairTrafficGen     |
                          +--------------------+---------------------+
                                               | immutable snapshot Dictionary
                                               v
                          +--------------------+---------------------+
                          | src/render/RendererBridge (Node2D)       |
                          |  - 2.5D Neon Highway, Vehicles, Trails   |
                          +--------------------+---------------------+
                                               | HUD telemetry
                                               v
                          +--------------------+---------------------+
                          | src/ui/HudController + scenes/Main.tscn  |
                          +------------------------------------------+
```

## 2. Solvability Invariant (`src/sim/traffic_gen.gd`)
At any spawn depth `z`, `traffic_gen.gd` computes all traffic boxes overlapping `[z - MIN_GAP_Z, z + CAR_LEN + MIN_GAP_Z]`. At most `LANE_COUNT - 1` lanes may be occupied within a conflict window, ensuring `compute_passable_lanes()` is **never empty** across arbitrary run lengths and speeds.

## 3. Headless Testing & Persistence
Because `src/sim/` extends `RefCounted` without UI scene dependencies, the full physics, swept-AABB collision, 10,200-tick traffic-fairness invariants, garage/pickup/shield mechanics, boss warning phases, and deterministic replay execute in milliseconds under `godot --headless`. Save payloads under `user://` use `RRSaveStore` SHA-256 envelope checksums (`src/persistence/save_store.gd`).
