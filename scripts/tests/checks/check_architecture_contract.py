#!/usr/bin/env python3
"""Check the Chronicle contracts, runtime script dependencies and tracked paths."""
from __future__ import annotations

from ast import literal_eval
from collections import defaultdict
from collections.abc import Iterable, Iterator
from functools import cached_property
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
PURE_BASES = {"RefCounted", "Resource"}
RETIRED_ASSETS = ("effects", "assets/players/sword", "assets/players/gun", "assets/players/wizard",
                  "assets/enemies/skullmage", "assets/ui/legacy_facility")
NON_EXPORT_DIRS = ("addons", "artifacts", "builds", "design", "docs", "graphify-out", "tools",
                   "scripts/graphify-out", "scripts/tests", "scripts/tools")
GENERATED_DIRS = {".git", ".godot", ".venv", "__pycache__", "artifacts", "builds", "graphify-out"}
SMOKE_DIR = "scripts/tests/smoke/"
HELPER_DIR = "scripts/tests/helpers/"
PROVENANCE_SMOKES = {SMOKE_DIR + "baimen_women_portraits_smoke.gd"}

# Keep comments and strings separate from identifiers, including multiline strings.
TOKEN_RE = re.compile(
    r"(?P<ignored>#[^\n]*|\\\n|(?m:^[ \t]*;[^\n]*))"
    r"""|(?P<raw>r)?(?P<quote>"{3}|'{3}|["'])(?P<string>(?:\\[\s\S]|(?!(?P=quote))[^\\])*)(?P=quote)"""
    r"|(?P<name>[^\W\d]\w*)|(?P<symbol>:=|\S)"
)


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8-sig")


def tokenize(source: str) -> list[re.Match[str]]:
    return [token for token in TOKEN_RE.finditer(source) if token["ignored"] is None]


def string_value(token: re.Match[str]) -> str | None:
    value = token["string"]
    if value is None or token["raw"] or "\\" not in value:
        return value
    try:
        return literal_eval(token[0])
    except (SyntaxError, ValueError):
        return value


class ScriptSource:
    def __init__(self, text: str):
        self.text = text
        self.tokens = tokenize(text)

    def ends_statement(self, end: int) -> bool:
        return (end == len(self.tokens) or self.tokens[end]["symbol"] == ";" or
                "\n" in self.text[self.tokens[end - 1].end():self.tokens[end].start()].replace("\\\n", ""))

    def string_atom(self, start: int, constants: dict[str, str]) -> tuple[str | None, int]:
        if start >= len(self.tokens):
            return None, start
        token = self.tokens[start]
        if token["symbol"] == "(":
            value, end = self.string_expression(start + 1, constants)
            if value is not None and end < len(self.tokens) and self.tokens[end]["symbol"] == ")":
                return value, end + 1
            return None, start
        if token["name"] in constants:
            return constants[token["name"]], start + 1
        return string_value(token), start + 1

    def string_expression(self, start: int, constants: dict[str, str]) -> tuple[str | None, int]:
        value, end = self.string_atom(start, constants)
        while value is not None and end < len(self.tokens) and self.tokens[end]["symbol"] == "+":
            suffix, end = self.string_atom(end + 1, constants)
            if suffix is None:
                return None, end
            value += suffix
        return value, end

    @cached_property
    def constants(self) -> dict[str, str]:
        definitions = []
        for index, token in enumerate(self.tokens[:-3]):
            name = self.tokens[index + 1]["name"]
            if token["name"] != "const" or name is None:
                continue
            operator = index + 2
            if self.tokens[operator]["symbol"] == ":":
                operator += 2  # Optional type annotation, such as ": String".
            if operator + 1 < len(self.tokens) and self.tokens[operator]["symbol"] in {"=", ":="}:
                definitions.append((name, operator + 1))
        values: dict[str, str] = {}
        # Each pass resolves literals and any aliases of constants resolved so far.
        while definitions:
            unresolved = []
            for name, start in definitions:
                value, end = self.string_expression(start, values)
                if value is not None and self.ends_statement(end):
                    values[name] = value
                else:
                    unresolved.append((name, start))
            if len(unresolved) == len(definitions):
                break
            definitions = unresolved
        return values

    def strings(self) -> Iterator[tuple[re.Match[str], str]]:
        index = 0
        while index < len(self.tokens):
            value, end = self.string_expression(index, self.constants)
            if value is not None:
                yield self.tokens[index], value
                index = end
                continue
            # A literal prefix can still identify a directory in a dynamic path.
            value = string_value(self.tokens[index])
            if value is not None:
                yield self.tokens[index], value
            index += 1

    def base_index(self) -> int | None:
        for index, token in enumerate(self.tokens):
            if token["name"] != "extends":
                continue
            line_start = self.text.rfind("\n", 0, token.start()) + 1
            if token.start() == line_start or (index >= 2 and self.tokens[index - 2]["name"] == "class_name"):
                return index + 1
        return None


def project_path(reference: str) -> str | None:
    reference = reference.replace("\\", "/")
    if reference.startswith("res://"):
        return posixpath.normpath(reference.removeprefix("res://").lstrip("/"))
    if "://" not in reference and not posixpath.isabs(reference):
        return posixpath.normpath(reference)
    return None


def runtime_script(path: str) -> bool:
    return not path.startswith(".") and not any(path.startswith(directory + "/") for directory in NON_EXPORT_DIRS)


def module_of(path: str) -> str:
    parts = PurePosixPath(path).parts
    if len(parts) < 3 or parts[0] != "scripts":
        return parts[0] if len(parts) > 1 else "project root"
    if parts[1] == "ui" and len(parts) > 3:
        return "/".join(parts[1:3])
    return parts[1]


class ProjectScripts:
    def __init__(self, root: Path):
        self.root = root
        self.sources: dict[str, ScriptSource] = {}
        self.classes: dict[str, str] = {}
        self.uids: dict[str, str] = {}
        self._dependencies: dict[str, set[str]] = {}
        for directory, subdirs, names in os.walk(root):
            subdirs[:] = sorted(set(subdirs) - GENERATED_DIRS)
            for name in sorted(names):
                if not name.endswith(".gd"):
                    continue
                file = Path(directory, name)
                path = file.relative_to(root).as_posix()
                script = ScriptSource(file.read_text(encoding="utf-8-sig"))
                self.sources[path] = script
                for token, following in zip(script.tokens, script.tokens[1:]):
                    if token["name"] == "class_name" and following["name"]:
                        self.classes[following["name"]] = path
                uid = file.with_suffix(".gd.uid")
                if uid.is_file():
                    self.uids[uid.read_text(encoding="utf-8").strip()] = path

    def script_path(self, reference: str, source: str, relative: bool = False) -> str | None:
        if reference.startswith("uid://"):
            return self.uids.get(reference)
        target = project_path(reference)
        if target is None or not target.endswith(".gd"):
            return None
        if reference.startswith("res://"):
            return target
        if relative:
            local = posixpath.normpath(posixpath.join(posixpath.dirname(source), target))
            return local if local in self.sources or target not in self.sources else target
        return None

    def dependencies(self, path: str) -> set[str]:
        if path not in self._dependencies:
            self._dependencies[path] = self.file_dependencies(path)
        return self._dependencies[path]

    def reachable(self, starts: Iterable[str]) -> set[str]:
        pending = list(starts)
        visited = set()
        while pending:
            path = pending.pop()
            if path in self.sources and path not in visited:
                visited.add(path)
                pending.extend(self.dependencies(path) - visited)
        return visited

    def file_dependencies(self, path: str) -> set[str]:
        script = self.sources[path]
        tokens = script.tokens
        files = set()
        for index, token in enumerate(tokens):
            previous = tokens[index - 1] if index else None
            if token["name"] in self.classes and (previous is None or
                    (previous["name"] != "class_name" and previous["symbol"] != ".")):
                files.add(self.classes[token["name"]])
            kind = token["name"]
            if kind == "extends":
                start = index + 1
            elif kind in {"load", "preload"} and index + 1 < len(tokens) and tokens[index + 1]["symbol"] == "(":
                start = index + 2
            else:
                continue
            value, end = script.string_expression(start, script.constants)
            if value is None or (kind != "extends" and (end == len(tokens) or tokens[end]["symbol"] not in {",", ")"})):
                continue
            target = self.script_path(value, path, relative=True)
            # A runtime factory can load its own script. Self-preloads and self-inheritance are cycles.
            if target is not None and (target != path or kind != "load"):
                files.add(target)
        for _, value in script.strings():
            target = self.script_path(value, path)
            if target is not None and target != path:
                files.add(target)
        return files

    def base(self, path: str) -> tuple[str, str | None]:
        script = self.sources[path]
        index = script.base_index()
        if index is None:
            return "RefCounted", None
        value, end = script.string_expression(index, script.constants)
        if value is not None:
            base, parent = repr(value), self.script_path(value, path, relative=True)
        elif index < len(script.tokens) and script.tokens[index]["name"]:
            base = script.tokens[index]["name"]
            parent, end = self.classes.get(base), index + 1
        else:
            return "<unresolved extends>", None
        if not script.ends_statement(end):
            # A qualified base can select a nested class with different inheritance.
            return f"{base} (unsupported base expression)", None
        return base, parent


def pure_inheritance_failure(path: str, bases: dict[str, tuple[str, str | None]]) -> str | None:
    chain = []
    current = path
    while current in bases and current not in chain:
        chain.append(current)
        base, parent = bases[current]
        if parent is None and base in PURE_BASES:
            return None
        current = parent if parent is not None else base
    detail = "inheritance cycle" if current in chain else "expected a chain ending in RefCounted or Resource through pure modules"
    return f"{path}: {detail}: " + " -> ".join([*chain, current])


def check_runtime_architecture(project: ProjectScripts | None = None) -> list[str]:
    if project is None:
        project = ProjectScripts(ROOT)
    runtime = sorted(path for path in project.sources if runtime_script(path))
    runtime_paths = set(runtime)
    failures: list[str] = []
    file_graph = {}
    bases = {}
    for path in runtime:
        module = module_of(path)
        files = project.dependencies(path)
        file_graph[path] = sorted(files & runtime_paths)
        if module in {"battle", "campaign"}:
            tokens = project.sources[path].tokens
            for index, token in enumerate(tokens):
                literal = string_value(token)
                if literal and re.fullmatch(r"[BS]\d{2}", literal):
                    failures.append(f"{path}: campaign-local ID {literal} belongs in content")
                if (module == "battle" and literal == "vfx" and index >= 2
                        and tokens[index - 2]["name"] == "has" and tokens[index - 1]["symbol"] == "("):
                    failures.append(f"{path}: combat cannot branch on VFX availability")
        for target in sorted(files):
            target_module = module_of(target)
            if module != "content" and target.startswith("scripts/content/chapters/"):
                failures.append(f"{path}: access chapter definitions through a catalog, not {target}")
            if not runtime_script(target):
                failures.append(f"{path} ({module}) has a forbidden dependency on non-exportable {target}")
            elif module in ALLOWED_DEPENDENCIES and target_module != module and target_module not in ALLOWED_DEPENDENCIES[module]:
                failures.append(f"{path} ({module}) has a forbidden dependency on {target} ({target_module})")
        if module in PURE_MODULES:
            bases[path] = project.base(path)
    for path in bases:
        failure = pure_inheritance_failure(path, bases)
        if failure:
            failures.append(failure)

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


def design_target(path: str, reference: str, project: ProjectScripts) -> str | None:
    if reference.startswith("uid://"):
        target = project.uids.get(reference)
        candidates = [target] if target is not None else []
    else:
        reference = reference.replace("\\", "/")
        target = project_path(reference)
        if target is None or "/" not in reference:
            return None
        candidates = [target]
        if not reference.startswith("res://"):
            candidates.append(posixpath.normpath(posixpath.join(posixpath.dirname(path), target)))
    return next((target for target in candidates if target == "design" or target.startswith("design/")), None)


def check_design_paths(project: ProjectScripts | None = None) -> list[str]:
    if project is None:
        project = ProjectScripts(ROOT)
    smoke_scripts = {path for path in project.sources if path.startswith(SMOKE_DIR)} - PROVENANCE_SMOKES
    helpers = {path for path in project.reachable(smoke_scripts) if path.startswith(HELPER_DIR)}
    sources = {path: script for path, script in project.sources.items()
               if runtime_script(path) or path in smoke_scripts or path in helpers}
    for directory in ("assets", "scenes", "effects"):
        for path in (project.root / directory).rglob("*.tscn"):
            sources[path.relative_to(project.root).as_posix()] = ScriptSource(path.read_text(encoding="utf-8-sig"))

    failures = []
    for path, source in sorted(sources.items()):
        for token, reference in source.strings():
            target = design_target(path, reference, project)
            if target is not None:
                line = source.text.count("\n", 0, token.start()) + 1
                failures.append(f"{path}:{line}: hardcoded design path: {reference} (res://{target})")
    return failures


def contains_tokens(source: list[str], snippet: str) -> bool:
    expected = [token[0] for token in tokenize(snippet)]
    return any(source[index:index + len(expected)] == expected for index in range(len(source)))


def check_music_routing(shell_tokens: list[str]) -> list[str]:
    expected = ("MUSIC_CONTEXT.battle_cue(id, form_index)", "music_context_changed.connect(_on_battle_music_context)")
    if not all(contains_tokens(shell_tokens, fragment) for fragment in expected):
        return ["Chronicle battle music must route the production battle signal through ChronicleMusic"]
    return []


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
        "chronicle_shell.gd": (shell, ('SESSION := preload("res://scripts/campaign/campaign_service.gd")',
                                       'MUSIC_CONTEXT := preload("res://scripts/audio/chronicle_music.gd")',
                                       "func _on_battle_music_context", "func _sync_page_music")),
        "battle_view.gd": (battle_view, ("signal music_context_changed", "music_context_changed.emit(",
                                        '"res://scripts/battle/battle_session.gd"',
                                        '"res://scripts/ui/chronicle/battle/battle_canvas.gd"')),
        "music_player.gd": (music_player, ("same_phase_family", "play_stinger", "capture_snapshot", "restore_snapshot")),
        "music_catalog.gd": (catalog, ("chapter_cues", "is_one_shot", "same_phase_family", "static func path(")),
        "chronicle_music.gd": (read("scripts/audio/chronicle_music.gd"), ("static func battle_cue", "static func page_cue", "static func story_cue")),
        "campaign_service.gd": (campaign, ('"user://chronicle_campaign_v1"', "SCHEMA := 1", "const STORE", "complete_battle", "save_story_checkpoint")),
        "campaign_store.gd": (store, ("static func write", "static func read", "path + \".bak\"", "validator.call")),
        "settings.gd": (settings, ("COMFORT_DEFAULTS", '"audio"', '"hud_layout"', "load_keycode", "ACTION_INTERACT")),
        "battle_art.gd": (enemy_art, ("ENEMY_PLACEHOLDER", "create_enemy", "fit_enemy_instance",
                                     '"res://assets/data/chronicle/battle_environments.json"', '"missing_enemy_art"')),
        "enemy_placeholder.gd": (enemy_placeholder, ("func body_profile", "Vector2(64, 0)", "extends Node2D")),
    }
    for label, (source, fragments) in required.items():
        tokens = [token[0] for token in tokenize(source)]
        for fragment in fragments:
            if not contains_tokens(tokens, fragment):
                failures.append(f"{label} missing Chronicle contract token: {fragment}")

    failures.extend(check_music_routing([token[0] for token in tokenize(shell)]))
    if "chronicle_session.gd" in shell or "chronicle_battle.gd" in shell:
        failures.append("chronicle_shell.gd must use the production campaign/battle modules")
    for retired in ("scenes/main_menu.tscn", "scenes/endless_save_select.tscn",
                    "scripts/achievements/achievement_service.gd", *RETIRED_ASSETS):
        if (ROOT / retired).exists():
            failures.append(f"retired legacy entry still exists in active tree: {retired}")
    for path in ROOT.joinpath("scripts").rglob("*.gd"):
        text = path.read_text(encoding="utf-8-sig")
        if ("res://scripts/game/" in text or "res://scripts/player.gd" in text
                or (runtime_script(path.relative_to(ROOT).as_posix()) and
                    any(f"res://{retired}/" in text for retired in RETIRED_ASSETS))):
            failures.append(f"active script keeps a retired legacy gameplay reference: {path.relative_to(ROOT)}")

    project = ProjectScripts(ROOT)
    failures.extend(check_runtime_architecture(project))
    failures.extend(check_tracked_path_case())
    failures.extend(check_design_paths(project))

    if failures:
        print("ARCHITECTURE_CONTRACT_CHECK_FAILED")
        print("\n".join(failures))
        return 1
    print("ARCHITECTURE_CONTRACT_CHECK_OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
