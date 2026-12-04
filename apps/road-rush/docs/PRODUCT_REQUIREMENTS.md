# Road Rush — Product Requirements Specification

## Core Requirements (`RR-01` .. `RR-10`)
- **`RR-01` Decoupled Godot 4 Architecture:** Pure GDScript simulation under `src/sim/` independent of Godot rendering nodes so future 3D visualizers can swap behind `RendererBridge`.
- **`RR-02` Multi-Input Controls:** Smooth steering via keyboard (`A/D`, `Left/Right`), boost/brake (`W/Up/Space`, `S/Down`), swipe & left/right dual-touch zones, and analog gamepads with configurable deadzone & sensitivity.
- **`RR-03` Vehicle Kinematics & Accurate Collisions:** Continuous lateral lane interpolation, tilt feedback, speed/boost dynamics, and fair arcade swept-AABB hitboxes (`0.84` forgiveness scale) + near-miss detection.
- **`RR-04` Provably Fair Traffic Generation:** Procedural multi-vehicle traffic waves (sedan, coupe, truck, bus, motorcycle) enforcing at least one passable corridor across any longitudinal conflict window plus safe reaction headway.
- **`RR-05` Progressive Difficulty & Scoring:** Speed ramp tiers, survival/distance points, near-miss streaks & combo multipliers.
- **`RR-06` Modes & Progression (Stage 5):** Endless, Levels, Missions (`Dual Control`, `Boss Escape`, `Slalom`), Time Trials, and Daily Curated Challenge.
- **`RR-07` Vehicle Garage (Stage 5):** Unlockable chassis, neon liveries/trails, and functional stat upgrades backed by telemetry.
- **`RR-08` Dynamic Environments & FX (Stage 5):** Synthwave/cyberpunk road themes, weather, particles, dynamic lighting, layered SFX, and haptics.
- **`RR-09` Replay & Offline Persistence (Stage 5–6):** Near-miss slow-mo, deterministic seed/input replay & ghost racer, integrity-checked local saves, offline-first play.
- **`RR-10` Accessibility, Onboarding & 60 FPS Target:** Colorblind/reduced-shake/reduced-flash options, visual cues, responsive HUD, and stable 60 FPS pacing.
