# Chrono — UI/UX & Design System Specification

## 1. Curated Theme Catalog (`8` Themes — `CH-11`)
1. `Aurora` (Dark Slate `#0B1120` + Teal/Cyan `#2DD4BF`)
2. `Glass` (Translucent Frost `#0F172A` + Sky `#38BDF8`)
3. `Neon` (Obsidian `#090428` + Magenta/Cyan `#E11D8F`/`#22D3EE`)
4. `Minimal` (Crisp Light `#FAFAFA` + Ink `#0F172A`)
5. `Nature` (Warm Cream `#F6F7F2` + Sage Emerald `#15803D`)
6. `Pastel` (Soft Lavender `#F8F7FF` + Violet `#7C3AED`)
7. `Dark Pro` (Charcoal `#121212` + Cobalt `#3B82F6`)
8. `Classic` (Paper `#FFFFFF` + Crimson `#DC2626` + Navy `#1E3A8A`)

All foreground/background pairs enforce WCAG AA (`>= 4.5:1` text contrast) with monospace `tabular-nums` alignment across calendar grids, durations, and UTC offsets.

## 2. Responsive Breakpoints & Explicit States
- **Mobile (`< 640px`):** Bottom navigation + compact Day/Agenda/Calculator sheets.
- **Tablet (`640px–1024px`):** Collapsible navigation rail + split calendar & inspector.
- **Desktop / Web (`> 1024px`):** Full multi-pane workbench (Sidebar mini-month/calendars, Main 9-view canvas, Inspector/Intelligence drawer).
- Explicit **Loading**, **Empty**, **Offline-Ready**, **Error** (actionable validation message for invalid Feb 29/DST gap), and **Success** states on all views.
