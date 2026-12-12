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
# Final authored catalogs are pinned as a whole. The original independent
# PCK still guards every checkpoint, trigger, speaker, costume and anchor.
CONTENT_SHA256 = {
    "story_events.json": "026578c3729f9473b508a9fb3cdf3207a779fb4f3eca0622831e9ea3a01670c7",
    "character_events.json": "b1682a883cb702a538ecf346d44fb2d88c44b389307fc05071c713b17c48349c",
    "story_reactions.json": "5487eea0a7090c08cb904433834afe433bb183abbdc3da945e4f7ccf658788eb",
    "story_lore.json": "36ad58c94fc83b185b980116c9c3f2ab2877c22aa68e1986b7bacf17def28cbc",
    "character_profiles.json": "cfd219b2f16ccf72042201e25d8857ba1c32d1751ced611d2f50a9bac947bb60",
    "route.json": "c6025f87be63b40385dc0d34eacd587a630f4e9f98e03a23ea99df0b77e44586",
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


def legacy_view(name: str, baseline: dict, current: dict) -> dict:
    """Project the six-act catalog back onto the historical scene structure."""
    prior = {}
    for key, event in baseline.items():
        updated = copy.deepcopy(current[key])
        expected_ids = [line["id"] for line in event["lines"]]
        saved = set(expected_ids)
        retained = [line for line in updated["lines"] if line["id"] in saved]
        require([line["id"] for line in retained] == expected_ids, (name, key, "checkpoint loss or reordering"))
        if key != "S14":
            updated["lines"] = retained
        for before, after in zip(event["lines"], retained):
            # Spoken copy, stage direction and visual cutaways are versioned
            # above. Do not normalize IDs, cast, costumes or audio cues.
            after["text"] = before["text"]
            for field in ("illustration", "close_up", "reaction"):
                after.pop(field, None)
            for actor in after.get("actors", []):
                actor.pop("gesture", None)
        for field in ("title", "background"):
            if field in event:
                updated[field] = event[field]
        prior[key] = updated
    return prior


def inspect() -> dict:
    provenance = read(BASE / "provenance.json")
    for name, digest in provenance["files_match_prior_frozen_source_sha256"].items():
        require(sha(BASE / name) == digest, (name, "independent baseline changed"))
    old = expected_story(BASE / "story_events.json")
    for filename, expected in CONTENT_SHA256.items():
        require(sha(DATA / filename) == expected, (filename, "reviewed content changed"))
    story = read(DATA / "story_events.json")
    require(set(story) == set(old), "campaign scenes changed")
    current = legacy_view("story_events.json", old, story)
    require(set(old) == set(current) and len(current) == 22, "expected the same 22 main-story events")
    require(all(old[key] == current[key] for key in old if key != "S14"), "unrelated main story changed")
    prefix, lines = old["S14"]["lines"], current["S14"]["lines"]
    require(len(prefix) == 20 and len(lines) == 58, "S14 must retain 20 old lines and have 58 total lines")
    require([line["id"] for line in lines[:20]] == [line["id"] for line in prefix], "S14 old line IDs or order changed")
    require([line["id"] for line in lines[20:]] == [f"s14_lord_{index:02}" for index in range(1, 39)], "S14 appended line IDs or order changed")
    for before, after in zip(prefix, lines):
        normalized = copy.deepcopy(after)
        for actor in normalized.get("actors", []):
            if actor["id"] == "JIA":
                require(actor.pop("appearance", None) == "campaign", after["id"])
        require(before == normalized, (before["id"], "old-line fields changed outside approval"))
    old_fields = {key: value for key, value in old["S14"].items() if key != "lines"}
    current_fields = {key: value for key, value in current["S14"].items() if key != "lines"}
    require(old_fields == current_fields, "S14 event fields changed outside the lines")
    route, route_new = read(BASE / "route.json"), read(DATA / "route.json")
    require(len(route_new) == 36 and sum(node["kind"] in ("battle", "elite", "boss") for node in route_new) == 18, "expected 36 route nodes and 18 battles")
    normalized = copy.deepcopy(route_new)
    for before, after in zip(route, normalized):
        for key in ("name", "summary", "map_summary"):
            require(isinstance(after[key], str) and after[key].strip(), (after["id"], key, "empty route copy"))
            after[key] = before[key]
    require(normalized == route, "route topology or unrelated route data changed")
    optional = expected_story(BASE / "character_events.json")
    new_events = read(DATA / "character_events.json")
    optional_new = legacy_view("character_events.json", optional, new_events)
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
    new_reactions = read(DATA / "story_reactions.json")
    reactions_new = legacy_view("story_reactions.json", reactions, new_reactions)
    reactions_new["RX_S14_LORD_01"] = new_reactions["RX_S14_LORD_01"]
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
    return {"status": "passed", "baseline_pack_sha256": provenance["pack_sha256"], "old_s14_ids": [line["id"] for line in prefix], "content_sha256": CONTENT_SHA256, "appended_lines": 38, "route_nodes": 36, "battle_nodes": 18, "optional_events": len(new_events), "prior_reactions_preserved_except_text": 48, "reactions": len(new_reactions), "runtime_images": textures}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    result = inspect()
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(result, indent=2) + "\n")
    print("JIA_LORD_EPILOGUE_SCOPE_OK old_lines=20 new_lines=38",
          f"optional={result['optional_events']} reactions={result['reactions']} images=6")


if __name__ == "__main__":
    main()
