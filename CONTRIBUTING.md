# Contributing

Use Godot 4.6.2 and open `project.godot` at the repository root. The default scene is `scenes/chronicle/chronicle_shell.tscn`.

Read `docs/00_当前设计共识.md` for approved rules and `docs/08_当前实现状态与后续重点.md` for implemented scope. Preserve existing campaign saves and settings, and keep source and license records for runtime and production assets.

The complete check uses Python 3 and needs either a graphical display or `xvfb-run` for its rendering tests. Install its Python dependencies from the repository root. For example, on Linux use a virtual environment outside the repository:

```bash
python3 -m venv /tmp/my-game-checks-venv
. /tmp/my-game-checks-venv/bin/activate
python3 -m pip install -r scripts/requirements-checks.txt
```

After code changes, run the headless Godot startup, relevant focused checks and `./scripts/check_project.sh`. Set `GODOT_BIN` when necessary. For documentation changes, run `python3 scripts/tests/checks/check_docs_links.py` and `git diff --check`. Automated results do not substitute for playtesting or audio review.

Python checks are under `scripts/tests/checks/`. The runner executes source tests from `scripts/tests/smoke/` and runs `scripts/tests/pack/` against an exported PCK from an empty directory. Run `python3 scripts/tests/checks/check_project_reuse.py self-test` when changing smoke discovery or recovery. Keep frozen regression inputs and art digests in `scripts/tests/fixtures/`. Art checks use the locked digests on every run and also verify the original masters when `design/` is present.

Manual test tools are under `scripts/tests/tools/`. The roster art preview writes to `artifacts/test-captures/roster-art-preview/` by default. Pass `-- --out=/absolute/path` after the script path to override the destination.

Use reviewable changes and record meaningful checks and limitations. Do not create a Graphify index unless explicitly requested.

## Local archive

On 2026-11-25, 17 untracked and ignored items were moved to `~/.local/share/my-game/repository-archive/2026-11-25/`, preserving their repository-relative paths: five historical Linux test packages and their test data, eight historical `artifacts` directories, one old MIDI trials directory, and three `movie-frames` directories. The archive contains 5,575 files totaling 8,523,468,642 bytes; `manifest.json` records their original paths. It is local and is not included in Git. Existing player saves and settings remain protected.
