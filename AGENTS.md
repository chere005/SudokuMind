<!-- AgentSuite:reference:begin -->
Read and follow the shared baseline at `~/GIT/AgentSuite/AGENTS.md` before working here.
If the checkout is elsewhere, locate `AgentSuite/AGENTS.md` beside this repository's main checkout.
The shared `dtp` and `tdtp` definitions, authorization, and installed result apply in every project and worktree; local lane details do not redefine them.
@~/GIT/AgentSuite/AGENTS.md
<!-- AgentSuite:reference:end -->

- Godot 4.6, GDScript only. README.md is the map; update it in the same commit as any change to files, controls or levels.
- Keep the layers: `core/` has no nodes and knows nothing of `ui/`; views emit signals and only `ui/main.gd` changes the `Game`.
- Keep it small: no addons, autoloads, theme resources or assets. `icon.svg` is the one mark; Godot makes every platform icon from it at export.
- Run Godot headless for checks, one process at a time: `-s tests/test.gd`. Tests set `Game.save_path = ""` and never touch `user://game.json`.
- Release with `tools/dtp.sh` from a clean `main`: bare `x.y.0` tags from `config/version` in `project.godot`. The web build is https://seancheren.com/sudoku/; the Mac app goes to `/Applications`.
- Export templates come from the archive in `~/ThirdParty/godot/<version>`; only the web, macOS and iOS ones are installed.
- Every shipped build carries the engine's licence notices (`tools/notices.gd` writes `COPYRIGHT.txt`).
