#!/usr/bin/env python3
"""Read-only comparison with the previous formally validated campaign PCK data."""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path

from PIL import Image

if __package__:
    from .check_support import require
else:
    from check_support import require

ROOT = Path(__file__).resolve().parents[3]
FIXTURES = ROOT / "scripts/tests/fixtures/jia_lord_epilogue"
BASE = FIXTURES / "baseline-data"
DATA = ROOT / "assets/data/chronicle"
ART_PROVENANCE = ROOT / "scripts/tests/fixtures/art_provenance/manifest.json"
BACKGROUNDS = {f"assets/story/chronicle/{name}.png" for name in ("lord-hall", "lord-chamber")}
TEXT_EDITS = {"s14_02", "s14_n02", "s14_n13"}
# After the epilogue, dialogue was edited throughout the chapter. Pin the
# reviewed event / ordered line ID / exact text tuples separately from staging.
DIALOGUE_SHA256 = {
    "story_events.json": "3c882352753d07284e692727a7a749c1fff6073e7669cf19587094ff3a197867",
    "character_events.json": "08230fca08e644c915be18e098e826e32d44bec180ac03150b99d5a951788c82",
    "story_reactions.json": "04baa45c53f8b23ae8306f4510b4b5882cacd15a9a9911791c4e421b486f2b90",
}
# The approved soundtrack migration e38bd22 renamed these cues after the frozen PCK.
CUE_RENAMES = {
    "midi_test_03": "gate_battle",
    "midi_test_05": "preparation",
    "midi_test_06": "haunted_skirmish",
    "midi_test_08": "aftermath",
    "midi_test_10": "haunted_market",
    "midi_test_11": "campaign_road",
}


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read(path: Path) -> object:
    return json.loads(path.read_text())


def expected_story(path: Path) -> dict:
    events = read(path)
    for event in events.values():
        for item in (event, *event["lines"]):
            if item.get("music") in CUE_RENAMES:
                item["music"] = CUE_RENAMES[item["music"]]
    return events


def reviewed_story(name: str, baseline: dict) -> dict:
    current = read(DATA / name)
    script = {
        key: [[line["id"], line["text"]] for line in event["lines"]]
        for key, event in current.items()
    }
    payload = json.dumps(script, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode()
    require(hashlib.sha256(payload).hexdigest() == DIALOGUE_SHA256[name], (name, "dialogue or line order changed"))
    # Compare every other field to the independent PCK below. Keep the three
    # original epilogue overrides visible to the dedicated S14 checks.
    for key, event in baseline.items():
        for before, after in zip(event["lines"], current[key]["lines"]):
            if before["id"] not in TEXT_EDITS:
                after["text"] = before["text"]
    return current


def inspect() -> dict:
    provenance = read(BASE / "provenance.json")
    for name, digest in provenance["files_match_prior_frozen_source_sha256"].items():
        require(sha(BASE / name) == digest, (name, "independent baseline changed"))
    old = expected_story(BASE / "story_events.json")
    current = reviewed_story("story_events.json", old)
    require(set(old) == set(current) and len(current) == 22, "expected the same 22 main-story events")
    require(all(old[key] == current[key] for key in old if key != "S14"), "unrelated main story changed")
    prefix, lines = old["S14"]["lines"], current["S14"]["lines"]
    require(len(prefix) == 20 and len(lines) == 58, "S14 must retain 20 old lines and have 58 total lines")
    require([line["id"] for line in lines[:20]] == [line["id"] for line in prefix], "S14 old line IDs or order changed")
    require([line["id"] for line in lines[20:]] == [f"s14_lord_{index:02}" for index in range(1, 39)], "S14 appended line IDs or order changed")
    actual_text_edits = set()
    for before, after in zip(prefix, lines):
        normalized = copy.deepcopy(after)
        for actor in normalized.get("actors", []):
            if actor["id"] == "JIA":
                require(actor.pop("appearance", None) == "campaign", after["id"])
        if before["text"] != normalized["text"]:
            require(before["id"] in TEXT_EDITS, (before["id"], "unapproved old-line text edit"))
            actual_text_edits.add(before["id"])
            normalized["text"] = before["text"]
        require(before == normalized, (before["id"], "old-line fields changed outside approval"))
    require(actual_text_edits == TEXT_EDITS, "S14 text edits differ from the approval")
    old_fields = {key: value for key, value in old["S14"].items() if key != "lines"}
    current_fields = {key: value for key, value in current["S14"].items() if key != "lines"}
    require(old_fields == current_fields, "S14 event fields changed outside the lines")
    route, route_new = read(BASE / "route.json"), read(DATA / "route.json")
    require(len(route_new) == 36 and sum(node["kind"] in ("battle", "elite", "boss") for node in route_new) == 18, "expected 36 route nodes and 18 battles")
    normalized = copy.deepcopy(route_new)
    for before, after in zip(route, normalized):
        if before["id"] == "S14":
            for key in ("summary", "map_summary"):
                require(isinstance(after[key], str) and after[key].strip(), (after["id"], key, "route music field is empty or invalid"))
                after[key] = before[key]
    require(normalized == route, "route topology or unrelated route data changed")
    optional = expected_story(BASE / "character_events.json")
    optional_new = reviewed_story("character_events.json", optional)
    require(len(optional_new) == 32 and set(optional_new) == set(optional), "optional-story event IDs changed")
    normalized = copy.deepcopy(optional_new)
    require(normalized["CE22"].pop("jia_appearance") == "lord_formal", "CE22 must use the formal lord appearance")
    require(normalized["CE23"].pop("jia_appearance") == "lord_casual", "CE23 must use the casual lord appearance")
    changes = 0
    for before, after in zip(optional["CE23"]["lines"], normalized["CE23"]["lines"]):
        for actor_before, actor_after in zip(before.get("actors", []), after.get("actors", [])):
            if actor_after["id"] == "JIA":
                require(actor_after["expression"] == "laugh", (key, "unexpected change to an optional-story expression"))
                actor_after["expression"] = actor_before["expression"]
                changes += 1
    require(changes == 5 and normalized == optional, "optional-story speech or unrelated fields changed")
    require(all(actor["id"] != "JIA" for key in ("CE21", "CE24") for line in optional_new[key]["lines"] for actor in line.get("actors", [])), "Jia appeared in CE21 or CE24")
    reactions = read(BASE / "story_reactions.json")
    reactions_new = reviewed_story("story_reactions.json", reactions)
    require(len(reactions) == 48 and len(reactions_new) == 49, "expected 48 prior reactions and 49 total reactions")
    require(set(reactions_new) - set(reactions) == {"RX_S14_LORD_01"}, "unexpected new story reaction IDs")
    require(all(reactions[key] == reactions_new[key] for key in reactions), "a prior story reaction changed")
    reaction = reactions_new["RX_S14_LORD_01"]
    require(reaction["event_id"] == "S14" and reaction["after_line"] == "s14_lord_33", "the lord reaction must follow S14 line 33")
    require(reaction["conditions"] == {"owned_all": ["F11"], "alive_all": ["F11"]}, "the lord reaction must require living and owned F11")
    copies = read(FIXTURES / "source-copies.json")
    require(len(copies) == 4, "expected four locked lord portrait copies")
    verify_masters = (ROOT / "design").exists()
    textures = []
    for item in copies:
        source, runtime = ROOT / item["source"], ROOT / item["runtime"]
        require(sha(runtime) == item["sha256"], (runtime, "runtime differs from the locked source digest"))
        if verify_masters:
            require(sha(source) == item["sha256"], (source, "production source differs from the locked digest"))
        with Image.open(runtime) as image:
            require(image.mode == "RGBA" and image.size == (1024, 1536), (runtime, "unexpected lord portrait format"))
        textures.append({"path": item["runtime"], "sha256": item["sha256"]})
    locked_art = read(ART_PROVENANCE)
    require(locked_art["schema"] == 1, "unsupported art provenance schema")
    backgrounds = locked_art["jia_lord_epilogue"]["backgrounds"]
    require(backgrounds.keys() == BACKGROUNDS, "expected both approved lord backgrounds in the art fixture")
    for name, expected_sha in backgrounds.items():
        path = ROOT / name
        actual_sha = sha(path)
        require(actual_sha == expected_sha, (path, "background hash differs from locked fixture"))
        with Image.open(path) as image:
            require(image.size == (1536, 864) and image.mode in ("RGB", "RGBA"), (path, "unexpected lord background format"))
            if image.mode == "RGBA":
                require(image.getchannel("A").getextrema() == (255, 255), (path, "lord background must be opaque"))
        textures.append({"path": name, "sha256": actual_sha})
    return {"status": "passed", "baseline_pack_sha256": provenance["pack_sha256"], "old_s14_ids": [line["id"] for line in prefix], "epilogue_text_edits": sorted(actual_text_edits), "dialogue_sha256": DIALOGUE_SHA256, "appended_lines": 38, "route_nodes": 36, "battle_nodes": 18, "optional_events": 32, "prior_reactions_preserved_except_text": 48, "reactions": 49, "runtime_images": textures}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    result = inspect()
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(result, indent=2) + "\n")
    print("JIA_LORD_EPILOGUE_SCOPE_OK old_lines=20 new_lines=38 optional=32 reactions=49 images=6")


if __name__ == "__main__":
    main()
