# Live Progress Tracker — Universal-Apps Games V4 Polish & Playability Overhaul

> **Scope:** `apps/circuit-breaker/`, `apps/orbital-foundry/`, `apps/aether-drift/` (Godot 4.3, GDScript)  
> **Legend:** `[ ]` Pending · `[~]` In Progress · `[x]` Verified

| Subphase ID | Stage / Game | Deliverable | Status | Budget (Tok) | Actual (Tok) | Est. Time | Verification Notes |
|---|---|---|---:|---:|---:|---:|---|
| `S1-P1.1-SP1` | S1 Workspace | Agent Pods, Rules & Status Ledger | `[x]` | `7,500` | `4,400` | `20m` | `test_safety_gate.py` `5/5`, `secret_scan`=0, `AGENTS.md`==`.cursorrules` (`3,872` chars), `roster.json` (`4` pods) |
| `S2-P2.1-SP1` | S2 Circuit Breaker | Fix HUD Blur, Reactor & Conduit Shader | `[x]` | `11,000` | `7,800` | `35m` | `gdlint` clean, GUT `4/4` (`7/7`, `536` asserts), `dof_layer.layer=0` / HUD `layer=10`, `secret_scan`=0 |
| `S2-P2.1-SP2` | S2 Circuit Breaker | Action Bar, Unit Selection & Win/Loss Loop | `[x]` | `15,000` | `10,400` | `50m` | `gdlint` clean, GUT `5/5` (`9/9`, `552` asserts), `secret_scan`=0 |
| `S2-P2.2-SP1` | S2 Circuit Breaker | Mech/Drone Meshes & Bezier Intent Arcs | `[x]` | `16,000` | `10,800` | `55m` | `gdlint` clean, GUT `6/6` (`10/10`, `558` asserts), `secret_scan`=0 |
| `S2-P2.2-SP2` | S2 Circuit Breaker | Tile Lift, Hit-Stop, Onboarding & SSIM | `[x]` | `13,000` | `9,400` | `45m` | `gdlint` clean, GUT `6/6` (`10/10`, `559` asserts), `p99 <= 16.67ms`, `SSIM` `0.9999`/`0.9998` (GTX 1650 Ti), `secret_scan`=0 |
| `S3-P3.1-SP1` | S3 Orbital Foundry | Clean HUD, Par Gauges & Part Dock | `[x]` | `12,000` | `8,600` | `40m` | `gdlint` clean, GUT `5/5` (`10/10`, `116` asserts), `layer=10`, `secret_scan`=0 |
| `S3-P3.1-SP2` | S3 Orbital Foundry | Draggable Gizmos & Color Trajectory Arc | `[x]` | `16,000` | `10,800` | `55m` | `gdlint` clean, GUT `6/6` (`12/12`, `130` asserts), ghost==live hash parity, `secret_scan`=0 |
| `S3-P3.2-SP1` | S3 Orbital Foundry | Molten Ore, Kiln Iris & 3-Star Victory | `[x]` | `15,000` | `10,100` | `50m` | `gdlint` clean, GUT `7/7` (`13/13`, `134` asserts), `secret_scan`=0 |
| `S3-P3.2-SP2` | S3 Orbital Foundry | `OF-01` Hint, 5 Sectors, SFX & SSIM | `[x]` | `13,000` | `9,200` | `45m` | `gdlint` clean, GUT `7/7` (`14/14`, `140` asserts, `OF-01..05` solved), `SSIM` `1.0`/`0.9994`, `secret_scan`=0 |
| `S4-P4.1-SP1` | S4 Aether Drift | Void Floor, Barriers, Phase-Dash & Retry | `[x]` | `15,000` | `10,600` | `50m` | `gdlint` clean, GUT `6/6` (`16/16`, `372` asserts), `overlay.layer=0` / `ui_layer.layer=10`, `secret_scan`=0 |
| `S4-P4.1-SP2` | S4 Aether Drift | BPM Beat-Ring, Grades & Anchor #1 Hint | `[x]` | `14,000` | `9,800` | `45m` | `gdlint` clean, GUT `7/7` (`19/19`, `397` asserts), `secret_scan`=0 |
| `S4-P4.2-SP1` | S4 Aether Drift | Cyber-Glider, Plucked Tether & Lit City | `[x]` | `16,000` | `10,900` | `55m` | `gdlint` clean, GUT `8/8` (`22/22`, `413` asserts), `secret_scan`=0 |
| `S4-P4.2-SP2` | S4 Aether Drift | Hit-Stop, Camera Lead, Synth SFX & SSIM | `[x]` | `13,000` | `10,400` | `45m` | `gdlint` clean, GUT `9/9` (`24/24`, `421` asserts), `p99 <= 16.67ms`, `SSIM` `1.0` on all 3 GPU captures, `secret_scan`=0 |
| `S5-P5.1-SP1` | S5 Release Gate | Cross-Game QA, 60 FPS, SSIM & CI Gate | `[x]` | `9,500` | `5,800` | `30m` | All 3 games: `gdlint` clean, GUT `22/22` (`48/48`, `1,120` asserts), CPU `p99 <= 0.489ms`, SSIM `>= 0.9994`, `pytest` `17/17`, `validator` `6` apps, `safety_gate` `5/5`, `secret_scan`=0, `0` isolation leaks (local V4 uncommitted) |
| **TOTAL** | **5 Stages / 8 Phases** | **14 Subphases** | **14/14** | **`186,000`** | **`129,000`** | **`10h 20m`** | **V4 Verified Locally** |
