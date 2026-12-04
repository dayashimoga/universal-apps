# Road Rush — UI/UX & Design System Specification

## 1. Visual Tokens (Neon 2.5D & Cyberpunk Highway)
- **Asphalt / Deep Canvas:** `#090428` (Midnight Indigo)
- **Shoulder Horizon / Neon Lane Glow:** `#E11D8F` (Electric Magenta)
- **Hero Vehicle Accent:** `#FF3B30` (Luminous Neon Crimson + white specular wireframe)
- **Traffic Silhouettes:** `#F8FAFC` (Ice Silver), `#FACC15` (Hazard Gold), `#10B981` (Emerald Racer), `#A855F7` (Juggernaut Violet)
- **Telemetry & Shields:** `#22D3EE` (Cyber Cyan), `#F59E0B` (Near-Miss Amber)
- **Typography Contrast:** High-contrast `#F8FAFC` on translucent `#0E092B` HUD panels (`> 10:1` WCAG AAA).

## 2. Screen Inventory (Foundation Phase 4.1)
1. **Start Overlay:** Mode summary, key/touch legend, Start CTA (`Enter` / `Space` / Tap).
2. **Active Play HUD:** Top-left Home/Pause icon button, top-center distance & score/combo pill, top-right Speed (`KM/H`) + Boost meter, bottom-left/right subtle semi-transparent touch steering zones (auto-active on touch/click or dual-control mode).
3. **Pause / Crash Overlay:** Run distance, peak speed, near-misses, high score (`user://`), Instant Retry (`R` / `Enter` / Button) and Main Overlay return.

## 3. Accessibility & 60 FPS Discipline
- Zero blocking allocations inside `_draw()`; fixed `60 Hz` accumulator tick decoupled from render frame rate.
- `reduced_shake` option disables camera impact trauma; directional warning arrows + lane highlights provide color-independent visual cues.
