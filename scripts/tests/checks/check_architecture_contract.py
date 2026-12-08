#!/usr/bin/env python3
"""Check the Chronicle contracts, runtime script dependencies and tracked paths."""
from __future__ import annotations

from collections import defaultdict
from graphlib import CycleError, TopologicalSorter
import os
from pathlib import Path, PurePosixPath
import posixpath
import re
import subprocess

ROOT = Path(__file__).resolve().parents[3]
ALLOWED_DEPENDENCIES = {
    "shared": set(),
    "ui/shared": {"shared"},
    "content": {"shared"},
    "audio": {"shared", "content"},
    "battle": {"shared", "content"},
    "campaign": {"shared", "content", "battle"},
}
PURE_MODULES = {"battle", "campaign", "content"}
RUNTIME_SCRIPT_DIRS = ("scripts", "assets", "scenes", "effects", "addons")
PROVENANCE_SMOKES = {"baimen_women_portraits_smoke.gd"}

# Keep comments and strings separate from identifiers, including multiline strings.
TOKEN_RE = re.compile(
    r"(?P<ignored>#[^\n]*|\\\n)"
    r"""|r?(?P<quote>"{3}|'{3}|["'])(?P<string>(?:\\[\s\S]|(?!(?P=quote))[^\\])*)(?P=quote)"""
    r"|(?P<name>[^\W\d]\w*)|(?P<symbol>\S)"
)
DESIGN_PATH_RE = re.compile(r"(?:^|[/\\])design(?:[/\\]|$)")


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8-sig")


def module_of(path: str) -> str:
    parts = PurePosixPath(path).parts
    if len(parts) < 3:
        return "scripts"
    if parts[1] == "ui" and len(parts) > 3:
        return "/".join(parts[1:3])
    return parts[1]


def script_path(reference: str, source: str, uids: dict[str, str], relative: bool = False) -> str | None:
    if reference.startswith("uid://"):
        return uids.get(reference)
    if reference.startswith("res://"):
        target = posixpath.normpath(reference.removeprefix("res://"))
    elif relative and reference.endswith(".gd") and "://" not in reference:
        target = posixpath.normpath(posixpath.join(posixpath.dirname(source), reference))
    else:
        return None
    return target if target.startswith("scripts/") else None


def file_dependencies(path: str, tokens: list[re.Match[str]], uids: dict[str, str]) -> set[str]:
    dependencies: set[str] = set()
    for index, token in enumerate(tokens):
        reference = token["string"]
        if reference is None:
            continue
        loader = None
        if index >= 2 and tokens[index - 1]["symbol"] == "(":
            loader = tokens[index - 2]["name"]
        is_base = index > 0 and tokens[index - 1]["name"] == "extends"
        target = script_path(reference, path, uids, relative=is_base or loader in {"load", "preload"})
        # A runtime factory can load its own script. Self-preloads and self-inheritance are cycles.
        if target is not None and (target != path or loader != "load"):
            dependencies.add(target)
    return dependencies


def script_base(source: str, tokens: list[re.Match[str]]) -> re.Match[str] | None:
    for index, token in enumerate(tokens[:-1]):
        if token["name"] != "extends":
            continue
        if index >= 2 and tokens[index - 2]["name"] == "class":
            continue
        line_start = source.rfind("\n", 0, token.start()) + 1
        if source[line_start:token.start()].isspace():
            continue
        # A qualified base can select a nested class with a different inheritance chain.
        if index + 2 < len(tokens) and tokens[index + 2]["symbol"] == ".":
            return None
        return tokens[index + 1]
    return None


def check_runtime_architecture() -> list[str]:
    scripts_dir = ROOT / "scripts"
    sources = {
        path.relative_to(ROOT).as_posix(): path.read_text(encoding="utf-8-sig")
        for path in sorted(scripts_dir.rglob("*.gd"))
        if path.relative_to(scripts_dir).parts[0] not in {"tests", "tools"}
    }
    classes: dict[str, str] = {}
    uids: dict[str, str] = {}
    tokens_by_path = {}
    for path, source in sources.items():
        tokens = [token for token in TOKEN_RE.finditer(source) if token["ignored"] is None]
        tokens_by_path[path] = tokens
        for token, next_token in zip(tokens, tokens[1:]):
            if token["name"] == "class_name" and next_token["name"]:
                classes[next_token["name"]] = path
        uid_file = ROOT / (path + ".uid")
        if uid_file.is_file():
            uids[uid_file.read_text(encoding="utf-8").strip()] = path

    failures: list[str] = []
    file_graph = {}
    for path, tokens in tokens_by_path.items():
        module = module_of(path)
        files = file_dependencies(path, tokens, uids)
        file_graph[path] = sorted(files & sources.keys())
        if module in ALLOWED_DEPENDENCIES:
            named = {
                classes[token["name"]]
                for index, token in enumerate(tokens)
                if token["name"] in classes and (index == 0 or tokens[index - 1]["symbol"] != ".")
            }
            for target in sorted(files | named):
                target_module = module_of(target)
                if target_module != module and target_module not in ALLOWED_DEPENDENCIES[module]:
                    failures.append(f"{path} ({module}) has a forbidden dependency on {target} ({target_module})")
        if module in PURE_MODULES:
            base = script_base(sources[path], tokens)
            if base is not None and base["name"] in {"RefCounted", "Resource"}:
                continue
            parent = None
            if base is not None:
                if base["string"] is not None:
                    parent = script_path(base["string"], path, uids, relative=True)
                else:
                    parent = classes.get(base["name"])
            if parent not in sources or module_of(parent) not in PURE_MODULES:
                failures.append(f"{path} must extend RefCounted, Resource or a battle/campaign/content script")

    try:
        TopologicalSorter(file_graph).prepare()
    except CycleError as error:
        # TopologicalSorter reports predecessor edges. Print them in dependency order.
        failures.append("runtime script file dependency cycle: " + " -> ".join(reversed(error.args[1])))
    return failures


def check_tracked_path_case() -> list[str]:
    try:
        tracked_paths = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT)
    except (OSError, subprocess.CalledProcessError) as error:
        return [f"could not list Git-tracked paths: {error}"]

    case_groups: dict[str, set[str]] = defaultdict(set)
    for tracked_path in tracked_paths.split(b"\0"):
        if not tracked_path:
            continue
        path = PurePosixPath(os.fsdecode(tracked_path))
        for entry in (path, *path.parents):
            spelling = entry.as_posix()
            case_groups[spelling.casefold()].add(spelling)
    return [
        "case-insensitive tracked path collision: " + ", ".join(sorted(spellings))
        for _, spellings in sorted(case_groups.items())
        if len(spellings) > 1
    ]


def check_design_paths() -> list[str]:
    paths = list(ROOT.glob("*.gd"))
    for directory in RUNTIME_SCRIPT_DIRS:
        paths.extend(
            path for path in (ROOT / directory).rglob("*.gd")
            if directory != "scripts" or path.relative_to(ROOT / "scripts").parts[0] not in {"tests", "tools"}
        )
    paths.extend(
        path for path in (ROOT / "scripts/tests/smoke").rglob("*.gd")
        if path.relative_to(ROOT / "scripts/tests/smoke").as_posix() not in PROVENANCE_SMOKES
    )
    failures = []
    for path in sorted(paths):
        source = path.read_text(encoding="utf-8-sig")
        for token in TOKEN_RE.finditer(source):
            if token["string"] is not None and DESIGN_PATH_RE.search(token["string"]):
                line = source.count("\n", 0, token.start()) + 1
                failures.append(f"{path.relative_to(ROOT)}:{line}: hardcoded design path: {token['string']}")
    return failures


def main() -> int:
    failures: list[str] = []
    shell = read("scripts/ui/chronicle/chronicle_shell.gd")
    battle_view = read("scripts/ui/chronicle/battle/battle_view.gd")
    music_player = read("scripts/audio/music_player.gd")
    catalog = read("scripts/audio/music_catalog.gd")
    campaign = read("scripts/campaign/campaign_service.gd")
    store = read("scripts/campaign/campaign_store.gd")
    settings = read("scripts/shared/settings.gd")
    enemy_art = read("scripts/ui/chronicle/presentation/battle_art.gd")
    enemy_placeholder = read("scripts/ui/chronicle/presentation/enemy_placeholder.gd")

    required = {
        "chronicle_shell.gd": (shell, ("SESSION := preload(\"res://scripts/campaign/campaign_service.gd\")", "MUSIC_CONTEXT", "_on_battle_music_context", "_sync_page_music")),
        "battle_view.gd": (battle_view, ("signal music_context_changed", "music_context_changed.emit", "battle_session.gd", "battle_canvas.gd")),
        "music_player.gd": (music_player, ("same_phase_family", "play_stinger", "capture_snapshot", "restore_snapshot")),
        "music_catalog.gd": (catalog, ("chapter_cues", "is_one_shot", "same_phase_family", "static func path(")),
        "chronicle_music.gd": (read("scripts/audio/chronicle_music.gd"), ("static func battle_cue", "static func page_cue", "static func story_cue")),
        "campaign_service.gd": (campaign, ("user://chronicle_campaign_v1", "SCHEMA := 1", "const STORE", "complete_battle", "save_story_checkpoint")),
        "campaign_store.gd": (store, ("static func write", "static func read", "path + \".bak\"", "validator.call")),
        "settings.gd": (settings, ("COMFORT_DEFAULTS", "audio", "hud_layout", "load_keycode", "ACTION_INTERACT")),
        "battle_art.gd": (enemy_art, ("ENEMY_PLACEHOLDER", "create_enemy", "fit_enemy_instance", "battle_environments.json", "missing_enemy_art")),
        "enemy_placeholder.gd": (enemy_placeholder, ("func body_profile", "Vector2(64, 0)", "extends Node2D")),
    }
    for label, (source, tokens) in required.items():
        for token in tokens:
            if token not in source:
                failures.append(f"{label} missing Chronicle contract token: {token}")

    if "MUSIC_CONTEXT.battle_cue(id, form_index)" not in shell or "music_context_changed.connect(_on_battle_music_context)" not in shell:
        failures.append("Chronicle battle music must route the production battle signal through ChronicleMusic")
    if "chronicle_session.gd" in shell or "chronicle_battle.gd" in shell:
        failures.append("chronicle_shell.gd must use the production campaign/battle modules")
    for retired in ("scenes/main_menu.tscn", "scenes/endless_save_select.tscn", "scripts/achievements/achievement_service.gd"):
        if (ROOT / retired).exists():
            failures.append(f"retired legacy entry still exists in active tree: {retired}")
    for path in ROOT.joinpath("scripts").rglob("*.gd"):
        text = path.read_text(encoding="utf-8-sig")
        if "res://scripts/game/" in text or "res://scripts/player.gd" in text:
            failures.append(f"active script keeps a retired legacy gameplay reference: {path.relative_to(ROOT)}")

    failures.extend(check_runtime_architecture())
    failures.extend(check_tracked_path_case())
    failures.extend(check_design_paths())

    if failures:
        print("ARCHITECTURE_CONTRACT_CHECK_FAILED")
        print("\n".join(failures))
        return 1
    print("ARCHITECTURE_CONTRACT_CHECK_OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
