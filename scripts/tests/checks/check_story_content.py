#!/usr/bin/env python3
"""Fast structural guard for the shipped Chronicle campaign story data."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
DATA = ROOT / "assets/data/chronicle"

def read(name: str):
    return json.loads((DATA / name).read_text(encoding="utf-8"))


def check_art(events: dict, failures: list[str]) -> None:
    folder = ROOT / "assets/story/chronicle/white-gate"
    paths = {path.stem: path for path in folder.glob("*.png")}
    seen, poses = set(), set()
    for event in events.values():
        for part in (event, *event["lines"]):
            for key in ("background", "illustration"):
                path = part.get(key, "")
                if "/white-gate/" in path:
                    seen.add(Path(path).stem)
            for actor in part.get("actors", []):
                if "gesture" in actor:
                    poses.add((actor["id"], actor["gesture"]))
    characters = {key for key, _ in poses}
    if len(seen) != 12 or len(poses) != 6 or len(characters) != 3 or seen | characters != paths.keys():
        failures.append("expected 12 scenes and six gestures on three strips, all used by the reader")
    sources = ROOT / "design/story-20261212"
    if not (ROOT / "design").is_dir():
        return
    manifest = json.loads((sources / "manifest.json").read_text())
    prompts = sources / "prompts.json"
    if manifest["prompts_sha256"] != hashlib.sha256(prompts.read_bytes()).hexdigest():
        failures.append("story prompt record changed")
    references = json.loads(prompts.read_text())["references"]
    if manifest["images"].keys() != paths.keys():
        failures.append("story manifest and runtime images differ")
        return
    for key, path in paths.items():
        entry = manifest["images"][key]
        if path != ROOT / entry["path"] or hashlib.sha256(path.read_bytes()).hexdigest() != entry["sha256"]:
            failures.append(f"image changed: {key}")
        with Image.open(path) as image:
            if image.mode != entry["mode"] or list(image.size) != entry["size"]:
                failures.append(f"image format changed: {key}")
            if key in characters:
                if image.mode != "RGBA" or image.width != 2 * image.height:
                    failures.append(f"invalid portrait pair: {key}")
                if hashlib.sha256((ROOT / references[key]).read_bytes()).hexdigest() != entry["reference_sha256"]:
                    failures.append(f"portrait identity reference changed: {key}")


def main() -> int:
    route = read("route.json")
    events = read("story_events.json")
    optional = read("character_events.json")
    reactions = read("story_reactions.json")
    lore = read("story_lore.json")
    characters = read("characters.json")
    ids = {str(node["id"]) for node in route}
    failures = []
    check_art(events | optional, failures)
    if len(route) != 36 or len(ids) != 36: failures.append("route must contain 36 unique Chronicle nodes")
    if len(events) != 22: failures.append("main story catalog must cover the 22 authored story nodes")
    if len(optional) != 52: failures.append("character-story catalog must contain 52 authored events")
    if len(reactions) != 138: failures.append("conditional reaction catalog must contain 138 entries")
    if len(lore) != 42: failures.append("expected 42 local accounts")
    chapters = {node["id"] for node in route if node["kind"] in {"event", "spring"}}
    if chapters | {"B06", "B15", "B16", "B17"} != events.keys():
        failures.append("a story is missing its route trigger")
    if sum(len(line["text"]) for e in events.values() for line in e["lines"]) < 16000:
        failures.append("the six acts are incomplete")
    for branch, scene in (("B04", "S04"), ("B05", "S04"), ("B08", "S06"), ("B09", "S06"),
                          ("B13", "S12"), ("B14", "S12"), ("B10", "S06"), ("B12", "S10")):
        if not any(item["event_id"] == scene and branch in item["conditions"].get("completed_all", [])
                   for item in reactions.values()):
            failures.append(f"missing route payoff: {branch} -> {scene}")
    for item in reactions.values():
        conditions = item["conditions"]
        members = set(conditions.get("battle_members_all", []))
        if members and (not members <= set(conditions.get("alive_all", [])) or not item.get("battle_id")):
            failures.append(f"battle reaction missing participation or survival gate: {item['id']}")
    if sum(bool(i["conditions"].get("battle_members_all")) for i in reactions.values()) < 50:
        failures.append("missing party-specific reactions")
    known = {str(person["id"]) for person in characters}
    for group_name, group in (("main", events), ("optional", optional)):
        for key, event in group.items():
            if event.get("id") != key or not event.get("lines"):
                failures.append(f"{group_name} story identity/lines invalid: {key}")
            for line in event.get("lines", []):
                speaker = line.get("speaker", "")
                if speaker and speaker not in known:
                    failures.append(f"unknown speaker {speaker} in {key}/{line.get('id', '')}")
    if failures:
        print("CHRONICLE_STORY_CONTENT_CHECK_FAILED")
        print("\n".join(failures))
        return 1
    print("CHRONICLE_STORY_CONTENT_CHECK_OK")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
