#!/usr/bin/env python3
"""Optional, hash-guarded recovery of strictly validated source smoke results.

This never caches import/startup/Python/export/PCK checks. A historical stdout
must show that the shell advanced past an exact log body: a PASS line alone
cannot establish a successful process exit. The owner must freeze inputs before
building a cache and establish that they are the inputs of that historical run.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

if __package__:
    from .check_architecture_contract import ProjectScripts
    from .check_smoke_log import validate
    from .check_support import require
else:
    from check_architecture_contract import ProjectScripts
    from check_smoke_log import validate
    from check_support import require

ROOT = Path(__file__).resolve().parents[3]
SCHEMA = 2
SNAPSHOT_KEYS = ("inputs", "smoke_entries", "entry_sha256", "entry_dependencies")
TOOLS = ("scripts/check_project.sh", "scripts/tests/checks/check_project_reuse.py")
SOURCE_SMOKES = Path("scripts/tests/smoke")
PACK_SMOKES = Path("scripts/tests/pack")
# This smoke also audits production inputs outside the recovery snapshot.
PORTRAIT_PROVENANCE_SMOKE = SOURCE_SMOKES / "baimen_women_portraits_smoke.gd"


def sha(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def object_sha(value: object) -> str:
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def inputs(root: Path) -> dict:
    entries = sorted(
        path.relative_to(root).as_posix()
        for directory in (SOURCE_SMOKES, PACK_SMOKES)
        for path in (root / directory).glob("*_smoke.gd")
    )
    files = set()
    metadata = set()
    for base in ("assets", "scenes", "effects", "scripts", "addons"):
        for path in (root / base).rglob("*"):
            if not path.is_file() or any(part in {".godot", "__pycache__"} for part in path.parts):
                continue
            if path.suffix == ".import" or path.name.endswith(".gd.uid"):
                metadata.add(path)
                continue
            if path.suffix in {".uid", ".pyc"}:
                continue
            relative = path.relative_to(root).as_posix()
            # Test entry content is guarded separately. Common test helpers,
            # validator, runtime scripts and resource bytes are global inputs.
            if relative not in TOOLS and relative not in entries:
                files.add(path)
    for path in root.iterdir():
        if not path.is_file():
            continue
        if path.suffix == ".import" or path.name.endswith(".gd.uid"):
            metadata.add(path)
        elif path.suffix in {".godot", ".cfg", ".svg", ".gd", ".tscn", ".tres", ".json", ".png", ".wav", ".ogg"}:
            files.add(path)
    # A Git checkout excludes generated, untracked sidecars. A source snapshot
    # without an index hashes the sidecars present with its runtime inputs.
    if (root / ".git").exists():
        tracked = subprocess.check_output(["git", "ls-files", "-z", "--", "*.gd.uid", "*.import"], cwd=root)
        metadata = {root / os.fsdecode(name) for name in tracked.split(b"\0") if name}
    return {"inputs": {p.relative_to(root).as_posix(): sha(p) for p in sorted(files | metadata)}, "smoke_entries": entries}


def freeze(root: Path, godot: Path) -> dict:
    snapshot = inputs(root)
    scripts = ProjectScripts(root)
    entries = set(snapshot["smoke_entries"])
    snapshot["entry_sha256"] = {entry: sha(root / entry) for entry in sorted(entries)}
    # Helpers and production scripts are already frozen globally. Preserve the
    # reachable smoke entries separately so a changed base reruns its dependents.
    snapshot["entry_dependencies"] = {
        entry: sorted((scripts.reachable([entry]) & entries) - {entry}) for entry in sorted(entries)
    }
    return {"schema": SCHEMA, "root": str(root), "captured_at": time.time(), **snapshot,
            "input_sha256": object_sha(snapshot),
            "godot": {"path": str(godot.resolve()), "sha256": sha(godot)}}


def guard(root: Path, baseline: dict, godot: Path) -> None:
    if baseline["schema"] != SCHEMA or baseline["root"] != str(root):
        raise ValueError("schema/root mismatch")
    if object_sha({key: baseline[key] for key in SNAPSHOT_KEYS}) != baseline["input_sha256"]:
        raise ValueError("manifest input digest is inconsistent")
    recorded = {key: baseline[key] for key in ("inputs", "smoke_entries")}
    current = inputs(root)
    if current != recorded:
        changed = sorted(set(recorded["inputs"]) ^ set(current["inputs"]) | {
            name for name in recorded["inputs"].keys() & current["inputs"].keys()
            if recorded["inputs"][name] != current["inputs"][name]})
        raise ValueError("frozen inputs changed: " + ", ".join(changed[:12]) +
                         ("; smoke entry inventory changed" if current["smoke_entries"] != recorded["smoke_entries"] else ""))
    if {"path": str(godot.resolve()), "sha256": sha(godot)} != baseline["godot"]:
        raise ValueError("Godot binary changed")


def completed_in_stdout(name: str, body: str, stdout: str) -> bool:
    heading = "== Godot " + name.replace("_", " ") + " ==\n"
    # check_project.sh uses set -e/pipefail, validates each completed command,
    # then emits the next heading. Exact body matching ties the exit evidence
    # to this log, rather than another run's same-named test.
    token = heading + body
    if not token.endswith("\n"):
        token += "\n"
    start = stdout.find(token)
    if start < 0 or stdout.find(token, start + 1) >= 0:
        return False
    remainder = stdout[start + len(token):]
    return remainder.startswith("== Godot ") or remainder.startswith("== graphify ")


def reusable_source(baseline: dict, script: str) -> bool:
    dependencies = baseline["entry_dependencies"]
    provenance = PORTRAIT_PROVENANCE_SMOKE.as_posix()
    return (Path(script).parent == SOURCE_SMOKES and script != provenance and script in dependencies
            and provenance not in dependencies[script])


def changed_smoke_input(root: Path, baseline: dict, script: str) -> str | None:
    hashes = baseline["entry_sha256"]
    if sha(root / script) != hashes[script]:
        return "test entry changed"
    for dependency in baseline["entry_dependencies"][script]:
        if sha(root / dependency) != hashes[dependency]:
            return f"smoke dependency changed: {dependency}"
    return None


def build(root: Path, baseline: dict, godot: Path, log_dir: Path, stdout_path: Path) -> dict:
    guard(root, baseline, godot)
    stdout = stdout_path.read_text(errors="replace")
    entries, excluded = {}, {}
    for script in baseline["smoke_entries"]:
        if not reusable_source(baseline, script):
            continue
        name = Path(script).stem
        log = (log_dir / (name + ".log")).resolve()
        changed = changed_smoke_input(root, baseline, script)
        if changed:
            excluded[script] = changed
        elif not log.is_file():
            excluded[script] = "missing log"
        else:
            body = log.read_text(errors="replace")
            errors = validate(name, body)
            if errors:
                excluded[script] = "strict validator: " + "; ".join(errors)
            elif not completed_in_stdout(name, body, stdout):
                excluded[script] = "no exact successful command/validator completion evidence in stdout"
            else:
                entries[script] = {"script_sha256": baseline["entry_sha256"][script], "log": str(log), "log_sha256": sha(log)}
    return {"schema": SCHEMA, "created_at": time.time(), "baseline": baseline,
            "recovery_tools": {tool: sha(root / tool) for tool in TOOLS},
            "stdout": {"path": str(stdout_path.resolve()), "sha256": sha(stdout_path)},
            "entries": entries, "excluded": excluded}


def check_manifest(root: Path, manifest: dict, godot: Path) -> None:
    if manifest["schema"] != SCHEMA:
        raise ValueError("unsupported manifest schema")
    guard(root, manifest["baseline"], godot)
    if manifest["recovery_tools"] != {tool: sha(root / tool) for tool in TOOLS}:
        raise ValueError("recovery harness changed; rebuild manifest after review")
    source = manifest["stdout"]
    if sha(Path(source["path"])) != source["sha256"]:
        raise ValueError("historical stdout changed; preserve original evidence")


def reusable(root: Path, manifest: dict, script: str) -> tuple[bool, str]:
    entry = manifest["entries"].get(script)
    if entry is None:
        return False, "no validated cache entry"
    if not reusable_source(manifest["baseline"], script):
        return False, "not an eligible source smoke"
    if entry["script_sha256"] != manifest["baseline"]["entry_sha256"][script]:
        return False, "entry digest disagrees with frozen baseline"
    changed = changed_smoke_input(root, manifest["baseline"], script)
    if changed:
        return False, changed
    log = Path(entry["log"])
    if not log.is_file() or sha(log) != entry["log_sha256"]:
        return False, "original log missing/changed"
    body = log.read_text(errors="replace")
    if validate(Path(script).stem, body):
        return False, "strict validator rejected log"
    stdout = Path(manifest["stdout"]["path"]).read_text(errors="replace")
    if not completed_in_stdout(Path(script).stem, body, stdout):
        return False, "successful command completion evidence missing"
    return True, str(log)


def write_json(path: Path, value: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n")


def self_test() -> None:
    # Fixtures never touch real runtime inputs or historical logs.
    checks = []
    with tempfile.TemporaryDirectory(prefix="project-check-reuse-test-") as temporary:
        root = Path(temporary)
        for name in (SOURCE_SMOKES, PACK_SMOKES, "scripts/tests/checks", "scripts/tests/helpers",
                     "scripts/tests/fixtures", "assets", "scenes", "effects", "addons", "logs"):
            (root / name).mkdir(parents=True)
        for tool in TOOLS:
            (root / tool).write_text("harness\n")
        script = (SOURCE_SMOKES / "fixture_smoke.gd").as_posix()
        middle_script = (SOURCE_SMOKES / "middle_smoke.gd").as_posix()
        base_script = (SOURCE_SMOKES / "base_smoke.gd").as_posix()
        bad_script = (SOURCE_SMOKES / "failed_smoke.gd").as_posix()
        pack_script = (PACK_SMOKES / "isolated_smoke.gd").as_posix()
        script_source = f'extends "res://{middle_script}"\n'
        (root / script).write_text(script_source)
        (root / middle_script).write_text('extends "base_smoke.gd"\n')
        (root / base_script).write_text("extends SceneTree\n")
        (root / bad_script).write_text("fixture failed\n")
        (root / pack_script).write_text("isolated\n")
        (root / PORTRAIT_PROVENANCE_SMOKE).write_text("provenance\n")
        helper = root / "scripts/tests/helpers/common.gd"
        helper.write_text("helper\n")
        uid = helper.with_suffix(".gd.uid")
        uid.write_text("uid://fixturehelper\n")
        import_file = root / "assets/example.png.import"
        import_file.write_text("[remap]\n")
        subprocess.run(["git", "init", "--quiet"], cwd=root, check=True)
        subprocess.run(["git", "add", "--", uid.relative_to(root), import_file.relative_to(root)], cwd=root, check=True)
        fixture = root / "scripts/tests/fixtures/sample.json"
        fixture.write_text("{}\n")
        (root / "project.godot").write_text("config_version=5\n")
        godot = root / "fake-engine"
        godot.write_text("engine fixture\n")
        body = "FIXTURE_SMOKE PASS checks=2 failures=0\n"
        log = root / "logs/fixture_smoke.log"
        log.write_text(body)
        middle_body = "MIDDLE_SMOKE PASS checks=1 failures=0\n"
        (root / "logs/middle_smoke.log").write_text(middle_body)
        (root / "logs/failed_smoke.log").write_text("FAILED_SMOKE PASS\nERROR: leaked resource\n")
        stdout = root / "stdout.log"
        stdout.write_text("== Godot fixture smoke ==\n" + body +
                          "== Godot middle smoke ==\n" + middle_body +
                          "== Godot failed smoke ==\nFAILED_SMOKE PASS\nERROR: leaked resource\n")
        baseline = freeze(root, godot)
        manifest = build(root, baseline, godot, root / "logs", stdout)
        check_manifest(root, manifest, godot)
        require(set(baseline["smoke_entries"]) == {script, middle_script, base_script, bad_script, pack_script,
                                                   PORTRAIT_PROVENANCE_SMOKE.as_posix()}, "wrong smoke inventory")
        for ineligible in (pack_script, PORTRAIT_PROVENANCE_SMOKE.as_posix()):
            require(ineligible not in manifest["entries"] and ineligible not in manifest["excluded"],
                    f"build considered ineligible smoke {ineligible}")
            forged_manifest = copy.deepcopy(manifest)
            forged_manifest["entries"][ineligible] = manifest["entries"][script]
            require(not reusable(root, forged_manifest, ineligible)[0], f"reused ineligible smoke {ineligible}")
        checks.append("inventory_and_source_only_reuse")
        require(reusable(root, manifest, script)[0] and reusable(root, manifest, middle_script)[0],
                "matching dependent caches were rejected")
        checks.append("matching_cache_accepted")
        require(bad_script not in manifest["entries"], "failed log was cached")
        checks.append("failed_log_excluded")
        forged_entry = copy.deepcopy(manifest)
        forged_entry["entries"][script]["script_sha256"] = "0" * 64
        require(not reusable(root, forged_entry, script)[0], "tampered entry digest was accepted")
        checks.append("tampered_entry_digest_reruns")
        altered = copy.deepcopy(manifest)
        altered["baseline"]["inputs"]["project.godot"] = "0" * 64
        try:
            check_manifest(root, altered, godot)
        except ValueError:
            checks.append("tampered_manifest_digest_rejected")
        else:
            raise RuntimeError("tampered manifest accepted")
        (root / script).write_text("changed entry\n")
        check_manifest(root, manifest, godot)
        require(not reusable(root, manifest, script)[0], "changed entry was reused")
        (root / script).write_text(script_source)
        checks.append("changed_entry_reruns")
        require(baseline["entry_dependencies"][script] == sorted([base_script, middle_script]),
                "frozen entry is missing a transitive script dependency")
        (root / base_script).write_text("extends SceneTree\n# changed base\n")
        check_manifest(root, manifest, godot)
        rebuilt = build(root, baseline, godot, root / "logs", stdout)
        for dependent in (middle_script, script):
            reason = f"smoke dependency changed: {base_script}"
            require(reusable(root, manifest, dependent) == (False, reason), f"reused stale dependent {dependent}")
            require(rebuilt["excluded"].get(dependent) == reason, f"cached stale dependent {dependent} during build")
        (root / base_script).write_text("extends SceneTree\n")
        checks.append("changed_base_reruns_direct_and_transitive_dependents")
        log.write_text(body + "changed\n")
        require(not reusable(root, manifest, script)[0], "changed log was reused")
        log.write_text(body)
        checks.append("changed_log_reruns")
        (root / "assets/generated.png.import").write_text("[remap]\n")
        check_manifest(root, manifest, godot)
        checks.append("untracked_import_does_not_invalidate_recovery")
        for path, check_name in ((helper, "helper"), (fixture, "fixture"), (uid, "uid"), (import_file, "import")):
            original = path.read_text()
            path.write_text("changed\n")
            try:
                check_manifest(root, manifest, godot)
            except ValueError as error:
                require(path.relative_to(root).as_posix() in str(error), f"unexpected guard failure: {error}")
                checks.append(f"changed_global_{check_name}_rejected")
            else:
                raise RuntimeError(f"changed global {check_name} accepted")
            path.write_text(original)
        heading = "== Godot fixture smoke ==\n"
        require(not completed_in_stdout("fixture_smoke", body, heading + body + "FIXTURE_SMOKE_FAILED\n"),
                "accepted a PASS line before command failure")
        checks.append("nonzero_exit_pass_not_accepted")
        require(not completed_in_stdout("fixture_smoke", body, heading + body), "accepted unproven command completion")
        checks.append("unproven_exit_not_accepted")
    print(json.dumps({"status": "PASS", "checks": checks}, indent=2))
    print("PROJECT_CHECK_REUSE_SELF_TEST_OK")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("freeze", "build", "check", "reuse", "self-test"))
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--godot", type=Path, default=Path(os.environ.get("GODOT_BIN", shutil.which("godot") or "/home/weathour/.local/bin/godot-4.6.2")))
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--manifest", type=Path)
    parser.add_argument("--log-dir", type=Path)
    parser.add_argument("--stdout", type=Path)
    parser.add_argument("--script")
    parser.add_argument("--output-log", type=Path)
    args = parser.parse_args()
    root = args.root.resolve()
    try:
        if args.command == "self-test":
            self_test()
        elif args.command == "freeze":
            write_json(args.baseline, freeze(root, args.godot))
        elif args.command == "build":
            baseline = json.loads(args.baseline.read_text())
            manifest = build(root, baseline, args.godot, args.log_dir, args.stdout)
            write_json(args.manifest, manifest)
            print(f"PROJECT_CHECK_REUSE_CACHE_BUILT entries={len(manifest['entries'])} excluded={len(manifest['excluded'])}")
        else:
            manifest = json.loads(args.manifest.read_text())
            check_manifest(root, manifest, args.godot)
            if args.command == "check":
                print(f"PROJECT_CHECK_REUSE_GUARD_OK entries={len(manifest['entries'])}")
            else:
                accepted, detail = reusable(root, manifest, args.script)
                if not accepted:
                    print(f"PROJECT_CHECK_REUSE_MISS script={args.script} reason={detail}")
                    return 3
                source = Path(detail)
                if args.output_log.resolve() != source.resolve():
                    shutil.copyfile(source, args.output_log)
                print(f"REUSED_VALIDATED_SMOKE script={args.script} original_log={source} sha256={sha(source)}")
                print(source.read_text(errors="replace"), end="")
    except (OSError, ValueError, KeyError, TypeError, RuntimeError, subprocess.CalledProcessError) as error:
        print(f"PROJECT_CHECK_REUSE_GUARD_FAILED: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
