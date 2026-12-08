#!/usr/bin/env python3
"""Read-only cross-roster audit of new ImageGen/Aseprite combat art deliveries."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image

if __package__:
    from .check_support import require
else:
    from check_support import require

ROOT = Path(__file__).resolve().parents[3]
FIXTURES = ROOT / "scripts/tests/fixtures"
PROVENANCE = FIXTURES / "art_provenance/manifest.json"
CAST = ROOT / "assets/players/chronicle-cast"
NAMED_IDS = ("M07", "M08", "F01", "F11")
IDS = (*NAMED_IDS, *(f"N{i:02d}" for i in range(1, 19)))
CLIPS = {"idle": 4, "move": 4, "attack": 4, "special": 4, "hit": 2}
EXPORT_FILES = {"actor.aseprite", "manifest.json"} | {
    f"{name}.{suffix}" for name in (*CLIPS, "head") for suffix in ("png", "aseprite")
}
OUTPUT_SUFFIXES = {".png", ".aseprite", ".json", ".tscn"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_masters(folder: Path, source_folder: Path, locked: dict) -> dict:
    measurements = source_folder / "measurements.json"
    export_record = source_folder / "export-manifest.json"
    measured_bytes = measurements.read_bytes()
    export_bytes = export_record.read_bytes()
    production_hashes = {}
    for output in json.loads(export_bytes)["outputs"]:
        path = ROOT / output["path"]
        require(path not in production_hashes, f"duplicate production output path: {path}")
        production_hashes[path] = output["sha256"]
    for path, content in ((measurements, measured_bytes), (export_record, export_bytes)):
        require(hashlib.sha256(content).hexdigest() == locked["design_records"][path.name],
                f"production record differs from locked fixture: {path}")
    # The production records for N characters cover the Aseprite exports.
    # Their runtime manifests are committed and pinned separately from those records.
    expected = {folder / name: sha for name, sha in locked["exports"].items()
                if name != "manifest.json" or folder.name in NAMED_IDS}
    require(production_hashes == expected, "production export hashes differ from locked fixture")

    measured = json.loads(measured_bytes)
    require(measured["canvas"]["body_height_px"] == 80, f"{source_folder}: unexpected measured body height")
    require(len(measured["poses"]) == 16, f"{source_folder}: expected 16 measured poses")
    require(len({pose["id"] for pose in measured["poses"]}) == 16, f"{source_folder}: duplicate measured pose IDs")
    require({source["path"] for source in measured["sources"].values()} == locked["masters"].keys(), "production source inventory changed")
    alpha_by_source = {}
    for source in measured["sources"].values():
        path = source_folder / source["path"]
        master = locked["masters"][source["path"]]
        require(digest(path) == source["sha256"] == master["sha256"], f"source hash: {path}")
        with Image.open(path) as picture:
            require(picture.mode == "RGBA" == master["mode"] and list(picture.size) == source["size"] == master["size"], f"source format: {picture.mode} {picture.size}")
            alpha_extrema = picture.getchannel("A").getextrema()
            # ImageGen raw edges/background may contain near-zero alpha.
            # The Aseprite binary export is audited below.
            require(alpha_extrema[0] < 128 <= alpha_extrema[1], f"source transparency: {alpha_extrema}")
            alpha_by_source[source["path"]] = list(alpha_extrema)
        require(source["standing_body_height"] == master["standing_body_height"] > 0, f"{path}: standing body height differs from approved measurements")
    return alpha_by_source


def audit() -> dict:
    provenance = json.loads(PROVENANCE.read_text())
    require(provenance["schema"] == 1, "unsupported art provenance schema")
    locked_cast = provenance["chronicle_cast"]
    require(set(locked_cast["characters"]) == set(IDS), "locked cast character inventory differs from the approved roster")
    expected = {Path(identity, name) for identity in IDS
                for name in EXPORT_FILES | {f"{identity}.tscn", f"{identity}-head.tscn"}}
    actual = {path.relative_to(CAST) for path in CAST.rglob("*")
              if path.is_file() and path.suffix.lower() in OUTPUT_SUFFIXES}
    require(actual == expected, ("cast runtime inventory changed", "missing", sorted(map(str, expected - actual)),
                                 "unexpected", sorted(map(str, actual - expected))))
    verify_masters = (ROOT / "design").exists()
    result = {"characters": [], "failures": [], "counts": {
        "new_models": 22, "independent_body_drawings": 352,
        "exported_body_frames_including_reuse": 396, "independent_portraits": 22,
    }, "production_sources_checked": verify_masters}
    for identity in IDS:
        folder = CAST / identity
        source_folder = ROOT / locked_cast["master_root"] / identity
        locked = locked_cast["characters"][identity]
        evidence = source_folder if verify_masters else PROVENANCE
        row = {"id": identity, "clips": {}, "outputs": [], "evidence": str(evidence.relative_to(ROOT))}
        try:
            require(locked["exports"].keys() == EXPORT_FILES, f"{identity}: incomplete export hash inventory")
            for name, expected_sha in locked["exports"].items():
                path = folder / name
                require(digest(path) == expected_sha, f"export hash differs from locked fixture: {path}")
            manifest = json.loads((folder / "manifest.json").read_text())
            require(manifest["character_id"] == identity, f"{folder}: manifest character ID differs from the roster")
            require(manifest["anchor_px"] == [96, 176], f"{folder}: manifest anchor differs from the approved anchor")
            require(manifest["body_height_px"] == 80, f"{folder}: manifest body height differs from the approved measurement")
            if verify_masters:
                row["source_alpha_extrema"] = check_masters(folder, source_folder, locked)
            colors = set()
            for name, count in CLIPS.items():
                clip = manifest["clips"][name]
                require(clip["frame_size"] == [192, 192] and clip["frames"] == count, f"{identity}/{name}: unexpected frame size or count")
                path = folder / clip["file"]
                with Image.open(path) as picture:
                    require(picture.mode == "RGBA" and picture.size == (192 * count, 192), f"clip format: {identity}/{name}")
                    require(set(picture.getchannel("A").getdata()) == {0, 255}, f"nonbinary alpha: {identity}/{name}")
                    colors.update(pixel[:3] for pixel in picture.getdata() if pixel[3])
                    bounds, frame_hashes = [], []
                    for index in range(count):
                        frame = picture.crop((index * 192, 0, (index + 1) * 192, 192))
                        box = frame.getbbox()
                        require(box and 0 < box[0] < box[2] < 192 and 0 < box[1] < box[3] < 192, f"canvas boundary: {identity}/{name}/{index}: {box}")
                        allowance = 3 if identity == "F11" and name in ["special", "hit"] else 0
                        require(abs(box[3] - 176) <= allowance, f"ground silhouette: {identity}/{name}/{index}: {box}")
                        bounds.append(list(box))
                        frame_hashes.append(hashlib.sha256(frame.tobytes()).hexdigest())
                    require(len(set(frame_hashes)) == count, f"duplicate frame: {identity}/{name}")
                    row["clips"][name] = {"frames": count, "distinct_frames": len(set(frame_hashes)), "bounds": bounds}
            require(0 < len(colors) <= 64, f"palette: {identity}: {len(colors)}")
            row["shared_actor_colors"] = len(colors)
            with Image.open(folder / "head.png") as head:
                require(head.mode == "RGBA" and head.size == (128, 128), f"head format: {identity}: {head.mode} {head.size}")
                require(set(head.getchannel("A").getdata()) == {0, 255}, f"head alpha: {identity}")
            for path in sorted(folder.iterdir()):
                if path.suffix in OUTPUT_SUFFIXES:
                    row["outputs"].append({"path": str(path.relative_to(ROOT)), "sha256": digest(path), "bytes": path.stat().st_size})
            row["status"] = "passed"
        except (RuntimeError, KeyError, OSError, ValueError) as error:
            row["status"] = "failed"
            result["failures"].append(f"{identity}: {error} (audit line {error.__traceback__.tb_lineno})")
        result["characters"].append(row)
    baseline = FIXTURES / "skill_presentation/implementation-baseline.json"
    original = json.loads(baseline.read_text())["source_sha256"]
    # Art provenance keeps its original baseline. The authorized 2026-11-17
    # balance pass owns subsequent numeric definitions; ability structure remains
    # frozen to the original art delivery. Do not weaken source/asset hash checks.
    expected = dict(original)
    balance = json.loads((FIXTURES / "balance/numeric-baseline.json").read_text())
    expected.update(balance["source_sha256"])
    result["frozen_definition_hashes"] = {}
    ability_path = "scripts/content/ability_definition.gd"
    baseline_ability_path = "scripts/battle/ability_definition.gd"
    unfrozen_reference = f'"res://{ability_path}"'.encode()
    frozen_reference = f'"res://{baseline_ability_path}"'.encode()
    combat_path = "scripts/content/combat_catalog.gd"
    for name in ["scripts/content/roster_kit_data.gd", combat_path, ability_path]:
        source = (ROOT / name).read_bytes()
        result["frozen_definition_hashes"][name] = hashlib.sha256(source).hexdigest()
        # Compare against the original hashes after undoing the one relocated script reference.
        if name in {combat_path, ability_path}:
            if source.count(unfrozen_reference) != 1 or frozen_reference in source:
                result["failures"].append("expected exactly one relocated ability definition reference: " + name)
                continue
            source = source.replace(unfrozen_reference, frozen_reference, 1)
        baseline_name = baseline_ability_path if name == ability_path else name
        if hashlib.sha256(source).hexdigest() != expected[baseline_name]:
            result["failures"].append("numerical definition changed: " + name)
    result["status"] = "passed" if not result["failures"] else "failed"
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    report = audit()
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    for error in report["failures"]: print(error)
    print("CHRONICLE_CAST_ART_AUDIT " + ("PASS" if report["status"] == "passed" else "FAIL") +
          f" characters={len(report['characters'])} failures={len(report['failures'])}"
          f" production_sources_checked={report['production_sources_checked']}")
    return int(bool(report["failures"]))


if __name__ == "__main__":
    raise SystemExit(main())
