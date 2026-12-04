# Road Rush — Security & Privacy Policy

1. **100% Offline Play:** Core gameplay, physics, procedural traffic generation, HUD, and local high-score persistence operate strictly offline with zero network calls or paid external services.
2. **Zero Embedded Secrets:** No API keys, tokens, or signing passwords are stored in `project.godot`, `export_presets.cfg`, or GDScript sources (`tooling/secret_scan.py` enforced in CI).
3. **Local Persistence Scope:** Save files use scoped `user://` paths only (high score & user preferences) without traversing arbitrary host filesystem locations.
