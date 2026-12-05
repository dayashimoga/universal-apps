# Road Rush Changelog

Append-only history for `apps/road-rush`.

## [Unreleased]

### 2026-12-04 — Stage 4 / Phase 4.1 / Subphase 4.1.1 (Foundation)
- Authored standalone documentation (`README.md`, `CHANGELOG.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/TECHNICAL_ARCHITECTURE.md`, `docs/UI_SPEC.md`, `docs/SECURITY.md`).
- Initialized Godot 4.3 project (`project.godot`, `export_presets.cfg`, `.gitignore`) and headless test runner (`addons/gut/`).
- Implemented decoupled 60 Hz deterministic simulation core (`src/sim/game_config.gd`, `prng.gd`, `vehicle_state.gd`, `collision.gd`, `traffic_gen.gd`, `simulation.gd`) with swept-AABB hitboxes and provably fair open-corridor traffic invariants.
- Implemented unified input normalizer (`src/input/input_normalizer.gd`), neon 2.5D `RendererBridge` (`src/render/renderer_bridge.gd`), HUD controller (`src/ui/hud_controller.gd`), and playable `scenes/Main.tscn` (`src/main.gd`).
- Verified headless Godot tests (including 10,000-tick solvability invariant) and `gdlint` cleanly.

### 2026-12-04 — Stage 4 / Phase 4.2 / Subphase 4.2.1 (Gameplay, Modes, Garage & Audit)
- Added 5 playable game modes (`endless`, `levels`, `missions` Boss Escape, `time_trial`, `daily` deterministic date seed) in `src/sim/modes.gd`.
- Implemented functional Vehicle Garage & upgrades (`src/sim/garage.gd`: 4 unlockable neon cars, 5 stat upgrades backed by `accel`/`handling`/`boost`/`shield`/`magnet` mechanics + roadside pickups & shield collision absorption).
- Added deterministic replay & Ghost Racer trace playback (`src/sim/replay.gd`), SHA-256 checksum-enveloped save persistence (`src/persistence/save_store.gd`), synthesized audio + haptic trigger bridge (`src/audio/sfx_engine.gd`), dynamic weather (`clear`, `neon_rain`, `cyber_fog`), graphics quality tiers, and colorblind/reduced-shake/reduced-flash settings (`src/render/renderer_bridge.gd`, `src/ui/hud_controller.gd`, `src/main.gd`).
- Added GUT suites (`test_modes_and_boss.gd`, `test_garage_and_pickups.gd`, `test_replay_and_save_store.gd`, and 60 FPS simulation frame budget check): 7/7 suites (`20/20` tests, `gdlint` clean).

### 2026-12-05 — Stage 11 / Phase 11.1 / Subphase 11.1.2
- Enabled `textures/vram_compression/import_etc2_astc=true` in `project.godot` for macOS/mobile exports; verified `20/20` GUT (`213` asserts), `gdlint` clean, and live green GitHub Actions matrix across `linux`, `windows`, `macos`, `android`, and `ios` (`551442b`).

### 2026-12-05 — Stage 11 / Phase 11.1 / Subphase 11.1.3
- Added self-contained standalone `.github/workflows/ci.yml` (`gdlint`, Godot `4.3.0` `--import` & headless GUT suite).

### 2026-12-05 — Stage 13 / Phase 13.1 / Subphase 13.1.1
- Built Godot 4 `Node3D` PBR wet-asphalt/bloom renderer (`src/render/renderer_bridge_3d.gd`, `src/render/shaders/wet_asphalt.gdshader`) behind `RRRendererBridge` (`src/render/renderer_bridge.gd`) while leaving `src/sim/` untouched.
- Added `WorldEnvironment` (ACES Filmic tonemapping, HDR Glow/Bloom, Exponential Fog, `ProceduralSkyMaterial`), speed-responsive `ChaseCamera3D`, procedural wet-asphalt puddle & glowing lane shader, raised concrete curbs, brushed metallic guardrails, glowing streetlamps with `OmniLight3D` fixtures, and horizon solar disc.
- Verified `8/8` GUT suites (`22/22` tests, `226` assertions including `test_renderer_3d.gd`), `gdlint` clean, and GTX 1650 Ti GPU captures (`OpenGL API 3.3.0`).

### 2026-12-05 — Stage 13 / Phase 13.1 / Subphase 13.1.2
- Built procedural multi-part 3D vehicle assemblies (`src/render/vehicle_factory_3d.gd`, `RRVehicleFactory3D`) for all 7 archetypes: aerodynamic `hero` supercar (front splitter, sloped hood, fastback dark glass cockpit, GT rear wing, neon underglow, `SpotLight3D` beam), `coupe`, `sedan`, `truck` (cab + articulated box trailer + exhaust stacks), `bus` (wrap windows + roof HVAC pods), `moto` (fairing + forks + inline wheels), and armored `boss` Juggernaut gunship with spinning VTOL rotors.
- Wired archetype-pooled 3D vehicles, wheel-spin rotation, additive headlight cones, dynamic brake-light glow, and quality toggles in `renderer_bridge_3d.gd`.
- Verified `gdlint` clean, `8/8` GUT suites (`23/23` tests, `246` assertions via `test_renderer_3d.gd`), and GTX 1650 Ti GPU vehicle lineup & Boss captures (`GPU_EXIT=0`).

### 2026-12-05 — Stage 13 / Phase 13.1 / Subphase 13.1.3 (Phase 13.1 Complete)
- Built dynamic biome & weather director (`src/render/environment_director_3d.gd`, `RREnvironmentDirector3D`) with 3 scrolling 3D roadside biomes: **Synthwave Canyon** (faceted glowing peaks, neon palms, highway portal arches), **Cyber Metropolis** (skyscrapers with cyan/magenta neon window strips & overhead hologram gantry bridges), and **Storm Overpass** (concrete viaduct piers, steel trusses, amber beacons & `reduced_flash`-gated lightning flashes).
- Added real `GPUParticles3D` slanting neon rain (`RainGPUParticles`) and speed-gated tire road spray (`TireSprayGPUParticles`), plus smooth sky/fog transitions wired into `renderer_bridge_3d.gd`.
- Verified `gdlint` clean, `8/8` GUT suites (`24/24` tests, `257` assertions via `test_renderer_3d.gd`), and GTX 1650 Ti GPU screenshots across all 3 biomes (`GPU_EXIT=0`).

### 2026-12-05 — Stage 13 / Phase 13.2 / Subphase 13.2.1
- Created `src/render/fx_director_3d.gd` (`RRFxDirector3D`) with `ImmediateMesh` curved 3D glowing neon tire/boost ribbons, peripheral speed lines (`>132 km/h`), directional near-miss gold spark bursts, shield hex-shatter bursts, crash debris bursts, pickup shimmer bursts, and safe OpenGL `_exit_tree()` cleanup.
- Added spring-damped hero body roll & pitch and subtle horizon camera tilt (`reduced_shake`-gated) in `renderer_bridge_3d.gd`, `trigger_event`/`reset_fx` in `renderer_bridge.gd`, and `0.35x` near-miss slow-motion punch (`main.gd`).
- Verified `gdlint` clean, `8/8` GUT suites (`25/25` tests, `266` assertions), and clean GTX 1650 Ti GPU capture (`GPU_EXIT=0`).

### 2026-12-05 — Stage 13 / Phase 13.2 / Subphase 13.2.2
- Expanded `src/sim/modes.gd` and `src/sim/simulation.gd` with a 5-sector `Levels` campaign (`LEVEL_SECTORS`), playable `Mission 1: Dual Control` (mirrored escort coupe connected via quantum tether collecting pickups symmetrically), `Neon Slalom` illuminated combo gates (`+250 * combo` score + combo increment), and interactive variant/sector selection + Onboarding Tutorial (`src/ui/hud_controller.gd`, `main.gd`).
- Rendered 3D Dual Control wingman & tether beam, Neon Slalom gates flipping cyan->emerald when cleared, and Boss Escape crimson laser lock-on reticle & plasma strike beams + HUD caution alert (`renderer_bridge_3d.gd`, `hud_controller.gd`).
- Verified `gdlint` clean, `8/8` GUT suites (`27/27` tests, `276` assertions), and GTX 1650 Ti GPU captures (`GPU_EXIT=0`).

### 2026-12-05 — Stage 13 / Phase 13.2 / Subphase 13.2.3 (Phase 13.2 & Stage 13 Complete)
- Styled custom obsidian/neon arcade HUD (`src/ui/hud_theme.gd`, `hud_controller.gd`) with glowing `StyleBoxFlat` borders, circular translucent steer pads, `MISSION`/`SECTOR` status pill, dynamic radial speedometer dial, magenta/cyan RAGE boost gauge, and floating animated combo popups (`+480 NEAR MISS!`).
- Built live **3D Rotating Turntable Garage** showroom (`renderer_bridge_3d.gd`, `main.gd`) previewing metallic liveries and underglow at an orbital 3/4 camera angle, plus continuous speed-linked dual-harmonic engine-RPM synthesizer (`src/audio/sfx_engine.gd`).
- Verified `gdlint` clean, `8/8` GUT suites (`28/28` tests, `283` assertions via `test_renderer_3d.gd`), and GTX 1650 Ti GPU captures across Title, 3D Garage Turntable, Gameplay, Boss, Biomes & Effects (`GPU_EXIT=0`).
