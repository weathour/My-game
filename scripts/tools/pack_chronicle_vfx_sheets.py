#!/usr/bin/env python3
"""Pack named four-pose ImageGen RGBA sources into the Chronicle runtime atlas strips."""

import argparse
import hashlib
import json
import math
from dataclasses import dataclass
from pathlib import Path

from PIL import Image

OUTPUT = Path(__file__).resolve().parents[2] / "assets/vfx/chronicle"
FRAMES = 4
PADDING = 4
ALPHA_THRESHOLD = 156


@dataclass(frozen=True)
class Sheet:
    cell: tuple[int, int]
    anchor: tuple[float, float] = (0.5, 0.5)
    blend: str = "normal"
    contact: int = 1
    source_columns: int = FRAMES

    @property
    def pivot(self):
        # Keep the original VFX1 anchors byte-for-byte. Grid sources place their
        # anchor inside the usable area so a ground contact can sit low in a cell.
        inset = 0 if self.source_columns == FRAMES else PADDING + 1
        return tuple(inset + round((size - 2 * inset) * anchor) for size, anchor in zip(self.cell, self.anchor))


VFX1 = {
    "slash_warlord_arc": Sheet((104, 112)),
    "slash_iaijutsu_silver": Sheet((128, 72)),
    "thrust_spear_lance": Sheet((144, 64), (0.12, 0.5)),
    "smash_molten_forge": Sheet((144, 112), (0.5, 0.72)),
    "seal_bagua_vortex": Sheet((128, 96)),
    "ward_iron_bastion": Sheet((112, 112)),
    "lotus_jade_heal": Sheet((112, 112), (0.5, 0.83)),
    "burst_frost_shatter": Sheet((112, 112), (0.5, 0.60)),
    "burst_thunderbolt": Sheet((96, 144), (0.5, 0.89)),
    "burst_venom_miasma": Sheet((128, 80)),
    "projectile_arcane_comet": Sheet((96, 64), (0.68, 0.5), "add"),
    "impact_slash_burst": Sheet((88, 64), (0.36, 0.5)),
    "impact_poise_shatter": Sheet((104, 104)),
    "dodge_perfect_flash": Sheet((96, 96)),
    "explosion_oil_jar": Sheet((128, 128), (0.5, 0.82)),
}
VFX2 = {
    "boss_plague_lantern": Sheet((56, 88), (0.5, 0.96), source_columns=2),
    "boss_ghost_flame_pillar": Sheet((52, 96), source_columns=2),
    "boss_soul_wisp": Sheet((80, 44), (0.85, 0.5), source_columns=2),
    "boss_occult_shatter": Sheet((112, 104), (0.5, 0.58), source_columns=2),
    "boss_lubu_halberd_arc": Sheet((112, 128), source_columns=2),
    "boss_sky_halberd": Sheet((72, 152), (0.75, 0.98), source_columns=2),
    "boss_lava_fissure": Sheet((128, 32), source_columns=2),
    "boss_sky_detonation": Sheet((112, 152), (0.5, 0.975), source_columns=2),
    "boss_warlord_charge": Sheet((128, 64), (0.71, 0.5), source_columns=2),
    "enemy_hostile_orb": Sheet((56, 48), (0.70, 0.5), source_columns=2),
}
SHEETS = VFX1 | VFX2
WAVES = {"vfx1": VFX1, "vfx2": VFX2}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def gutter_cuts(projection, count, name):
    length = len(projection)
    cuts = [0]
    for boundary in range(1, count):
        target = length * boundary / count
        radius = length * 0.09
        gutter = []
        candidates = []
        for x in range(round(target - radius), round(target + radius)):
            if projection[x]:
                if len(gutter) >= 4:
                    candidates.append(gutter)
                gutter = []
            else:
                gutter.append(x)
        if len(gutter) >= 4:
            candidates.append(gutter)
        require(candidates, f"{name}: missing transparent gutter near pose {boundary}")
        best = max(candidates, key=lambda gap: (len(gap), -abs(gap[len(gap) // 2] - target)))
        cuts.append(best[len(best) // 2])
    cuts.append(length)
    return cuts


def frame_boxes(alpha, name, columns):
    x_projection, y_projection = alpha.getprojection()
    x_cuts = gutter_cuts(x_projection, columns, name)
    y_cuts = gutter_cuts(y_projection, FRAMES // columns, name)
    bounds = []
    for top, bottom in zip(y_cuts, y_cuts[1:]):
        for left, right in zip(x_cuts, x_cuts[1:]):
            box = alpha.crop((left, top, right, bottom)).getbbox()
            require(box is not None, f"{name}: empty pose {len(bounds)}")
            x0, y0, x1, y1 = box
            bounds.append((left + x0, top + y0, left + x1, top + y1))
    return bounds


def normalize(path, spec):
    with Image.open(path) as source:
        require(source.format == "PNG" and "A" in source.getbands(), f"{path.name}: expected transparent RGBA PNG")
        rgba = source.convert("RGBA")
    alpha = rgba.getchannel("A").point(lambda value: 255 if value >= ALPHA_THRESHOLD else 0)
    outer = alpha.getbbox()
    require(
        outer is not None and outer[0] > 0 and outer[1] > 0 and outer[2] < alpha.width and outer[3] < alpha.height,
        f"{path.name}: opaque source background or artwork touching canvas edge",
    )
    rgba.putalpha(alpha)
    poses = [rgba.crop(box) for box in frame_boxes(alpha, path.name, spec.source_columns)]
    # The same source scale is applied to every pose, so bursts can grow and dissipate.
    max_size = tuple(max(pose.size[axis] for pose in poses) for axis in range(2))
    if spec.source_columns == FRAMES:
        room = [
            min((pivot - PADDING - 1) / anchor, (size - pivot - PADDING - 1) / (1 - anchor))
            for size, pivot, anchor in zip(spec.cell, spec.pivot, spec.anchor)
        ]
    else:
        room = [size - 2 * (PADDING + 1) for size in spec.cell]
    scale = min(available / needed for available, needed in zip(room, max_size))
    sheet = Image.new("RGBA", (spec.cell[0] * FRAMES, spec.cell[1]))
    for frame, pose in enumerate(poses):
        dims = tuple(max(1, math.floor(size * scale)) for size in pose.size)
        resized = pose.resize(dims, Image.Resampling.NEAREST)
        x, y = (pivot - round(size * anchor) for pivot, size, anchor in zip(spec.pivot, dims, spec.anchor))
        sheet.paste(resized, (frame * spec.cell[0] + x, y), resized.getchannel("A"))
    return sheet


def metadata(name, spec):
    return {
        "file": name + ".png",
        "frame_count": FRAMES,
        "cell_size": list(spec.cell),
        "pivot": list(spec.pivot),
        "default_blend_mode": spec.blend,
        "contact_frame": spec.contact,
    }


def validate_image(path, spec):
    with Image.open(path) as image:
        w, h = spec.cell
        require(image.format == "PNG" and image.mode == "RGBA", f"{path.name}: expected an RGBA PNG")
        require(image.size == (w * FRAMES, h), f"{path.name}: inconsistent strip dimensions")
        alpha = image.getchannel("A")
        histogram = alpha.histogram()
        require(histogram[0] > 0 and histogram[255] > 0 and not any(histogram[1:255]), f"{path.name}: non-binary alpha")
        require(not any(any(pixel[:3]) for pixel in image.getdata() if not pixel[3]), f"{path.name}: hidden RGB halo")
        frames = set()
        for index in range(FRAMES):
            cell = image.crop((index * w, 0, (index + 1) * w, h))
            box = cell.getbbox()
            require(box is not None, f"{path.name}: empty pose {index}")
            x0, y0, x1, y1 = box
            require(min(x0, y0, w - x1, h - y1) >= PADDING, f"{path.name}: border halo on pose {index}")
            frames.add(cell.tobytes())
        require(len(frames) == FRAMES, f"{path.name}: repeated pose")


def pack(source_dir, selection):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    sources = {name: source_dir / (name + ".png") for name in selection}
    images = {name: normalize(sources[name], spec) for name, spec in selection.items()}
    manifest_path = OUTPUT / "manifest.json"
    entries = json.loads(manifest_path.read_text())["sheets"] if selection != SHEETS else {}
    for name, spec in selection.items():
        row = metadata(name, spec)
        path = OUTPUT / row["file"]
        images[name].save(path, optimize=True)
        entries[name] = {**row, "sha256": digest(path), "source_sha256": digest(sources[name])}
    manifest = {"version": 1, "transparent_padding": PADDING, "alpha": "binary", "sheets": entries}
    manifest_path.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")


def check(source_dir, selection):
    manifest = json.loads((OUTPUT / "manifest.json").read_text())
    require(manifest.get("version") == 1 and manifest.get("transparent_padding") == PADDING and manifest.get("alpha") == "binary",
            "unexpected manifest format")
    require(set(manifest["sheets"]) == set(SHEETS), "manifest sheet set does not match the packer")
    require({path.stem for path in OUTPUT.glob("*.png")} == set(SHEETS), "orphaned or missing runtime atlas")
    for name, spec in SHEETS.items():
        row = manifest["sheets"][name]
        expected = metadata(name, spec)
        require(all(row.get(key) == value for key, value in expected.items()), f"{name}: inconsistent manifest geometry")
        path = OUTPUT / expected["file"]
        validate_image(path, spec)
        require(path.stat().st_size <= 64 * 1024, f"{name}: packed texture exceeds 64 KiB")
        require(row.get("sha256") == digest(path), f"{name}: texture hash mismatch")
        require(len(bytes.fromhex(row.get("source_sha256", ""))) == 32, f"{name}: missing source digest")
        if source_dir is not None and name in selection:
            source = source_dir / expected["file"]
            require(row["source_sha256"] == digest(source), f"{name}: source hash mismatch")
            with Image.open(path) as image:
                require(image.tobytes() == normalize(source, spec).tobytes(), f"{name}: pack is not reproducible")
    print(f"CHRONICLE_VFX_SHEETS_OK sheets={len(SHEETS)} frames={len(SHEETS) * FRAMES}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, help="directory of original PNGs named by sheet ID")
    parser.add_argument("--wave", choices=WAVES, help="limit source packing and reproduction to one wave")
    parser.add_argument("--check", action="store_true", help="verify checked-in sheets and optionally reproduce from sources")
    args = parser.parse_args()
    if not args.check and args.source_dir is None:
        parser.error("--source-dir is required for packing")
    selection = WAVES.get(args.wave, SHEETS)
    try:
        if not args.check:
            pack(args.source_dir, selection)
        check(args.source_dir, selection)
    except (OSError, ValueError, KeyError) as error:
        parser.exit(1, f"CHRONICLE_VFX_SHEETS_FAILED: {error}\n")


if __name__ == "__main__":
    main()
