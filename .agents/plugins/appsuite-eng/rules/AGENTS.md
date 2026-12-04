# Universal Apps Engineering Plugin Rules

- Never run destructive git resets/force-pushes or global `pip install` inside `universal-apps`; use `uv run`.
- Never commit secrets, keystores, `.env` files, or `.mobileprovision` credentials.
- Validate affected app tests before reporting any subphase complete.
