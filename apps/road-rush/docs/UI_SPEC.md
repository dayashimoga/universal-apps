# Road Rush — UI/UX & Design System Specification

## 1. Visual Tokens (Neon 2.5D & Cyberpunk Highway)
- **Asphalt / Deep Canvas:** `#090428` (Midnight Indigo)
- **Shoulder Horizon / Neon Lane Glow:** `#E11D8F` (Electric Magenta)
- **Hero Vehicle Accent:** `#FF3B30` (Luminous Neon Crimson + white specular wireframe)
- **Traffic Silhouettes:** `#F8FAFC` (Ice Silver), `#FACC15` (Hazard Gold), `#10B981` (Emerald Racer), `#A855F7` (Juggernaut Violet)
- **Telemetry & Shields:** `#22D3EE` (Cyber Cyan), `#F59E0B` (Near-Miss Amber)
- **Typography Contrast:** High-contrast `#F8FAFC` on translucent `#0E092B` HUD panels (`> 10:1` WCAG AAA).

## 2. Screen Inventory (Complete Phase 4.2)
1. **Start / Mode Overlay:** Mode switcher (`Endless`, `Sector 1`, `Mission: Boss Escape`, `45s Overdrive Sprint`, `Daily Curated Seed`), Ghost Racer toggle, navigation to Garage & Settings, Start CTA.
2. **Active Play HUD:** Top-left Home/Pause icon button, distance/goal/timer readout, score/combo/best readout, Shields & Credits counters, Speed (`KM/H`) & Boost meter, bottom left/right semi-transparent touch steering buttons.
3. **Vehicle Garage & Upgrades Panel:** Live credit balance, 4 unlockable/equippable vehicles (`Crimson Viper`, `Cyan Phantom`, `Emerald Apex`, `Gold Valkyrie`), and 5 real functional upgrades (`Accel`, `Handling`, `Boost`, `Shield`, `Magnet`).
4. **Settings & Accessibility Panel:** `Graphics Quality` (`high`/`medium`/`low`), `Colorblind Palette` (`default`/`deuteranopia`/`high_contrast`), `Reduced Camera Shake`, `Reduced Hazard Flash`, `Mute Synthesized Audio`, `Enable Haptics`.
5. **Pause / Wipeout / Sector Cleared Overlay:** Final stats, earned credits, Instant Retry (`R` / Button) and Replay Ghost option.

## 3. Accessibility & 60 FPS Discipline
- Zero blocking allocations inside `_draw()`; fixed `60 Hz` accumulator tick decoupled from render frame rate.
- `reduced_shake` option disables camera impact trauma; directional warning arrows + lane highlights provide color-independent visual cues.
