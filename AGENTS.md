# Eldforge Workspace Rules (`AGENTS.md`)

Follow these rules for every code or feature change in this repository (`c:\Users\bevan\Documents\BeverlyHub\eldforge`):

1. **Always bump the version on every change**
   - Increment the minor version by `+0.1` on every change (for example: `2.1` -> `2.2` -> `2.3`).
   - Update both `Version` and `S.version` in `src/01_core_state.lua` so the in-game UI badge (`v2.x` / `v2.x Free`) reflects the new version immediately.

2. **Always rebuild before committing**
   - Run `powershell -ExecutionPolicy Bypass -File .\build.ps1` and confirm exit code `0` and `Block check: OK`.
   - Keep generated outputs (`main.lua`, `main_free.lua`) in sync with `src/`.

3. **Always commit and push to GitHub after every change**
   - Stage the modified `src/` files, rebuilt `main.lua` / `main_free.lua`, and any updated workspace files.
   - Commit with the new version noted in the commit message (e.g. `v2.2: ...`) and push to `origin main` so `loader.lua` and `Auto Re-Execute` (`queue_on_teleport`) always pull the latest build.
