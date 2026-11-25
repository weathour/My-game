#!/usr/bin/env python3
"""Prepare the local Touhou soundtrack from the library's pinned recordings."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "assets/data/audio/music_catalog.json"
OUTPUT = ROOT / "assets/music/touhou"
DEFAULT_LIBRARY = Path.home() / "音乐/Touhou-Project-音乐库"


def sha256(path):
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def ffmpeg(*arguments):
    completed = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostdin", *map(str, arguments)],
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    return completed.stderr


def duration(path):
    value = subprocess.check_output(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "default=noprint_wrappers=1:nokey=1", str(path)],
        text=True,
    )
    return float(value.strip())


def measure(path):
    log = ffmpeg("-xerror", "-i", path, "-map", "0:a:0",
                 "-af", "ebur128=peak=true", "-f", "null", "-")
    integrated = float(re.findall(r"^\s*I:\s*(-?[\d.]+) LUFS", log, re.M)[-1])
    true_peak = float(re.findall(r"^\s*Peak:\s*(-?[\d.]+) dBFS", log, re.M)[-1])
    windows = [
        (float(loudness), float(end))
        for end, loudness in re.findall(r"t:\s*([\d.]+).*?S:\s*(-?[\d.]+)", log)
        if float(end) >= 3.0
    ]
    dense_start = round(max(windows)[1] - 1.5, 3)
    return integrated, true_peak, dense_start


def prepare(cue, source, temporary_dir):
    output = temporary_dir / Path(cue["path"]).name
    seconds = duration(source)
    loudness, peak, _ = measure(source)
    gain = min(cue["target_lufs"] - loudness, -4.5 - peak)
    filters = (
        f"volume={gain:.3f}dB,afade=t=in:d=0.012,"
        f"afade=t=out:st={seconds - 0.05:.6f}:d=0.05"
    )
    ffmpeg(
        "-loglevel", "error", "-xerror", "-fflags", "+bitexact", "-i", source,
        "-map", "0:a:0", "-map_metadata", "-1", "-af", filters,
        "-ar", 44100, "-ac", 2, "-c:a", "libvorbis", "-q:a", 5,
        "-fflags", "+bitexact", "-flags:a", "+bitexact", output,
    )
    render_seconds = duration(output)
    integrated, true_peak, dense_start = measure(output)
    if not math.isclose(render_seconds, seconds, abs_tol=0.1) or true_peak > -3.9:
        raise ValueError(f"{cue['id']}: invalid output duration or true peak")
    cue.update(
        duration_seconds=render_seconds,
        render_sha256=sha256(output),
        integrated_lufs=integrated,
        true_peak_dbtp=true_peak,
        dense_mix_start_seconds=dense_start,
    )
    print(f"{cue['id']}: {render_seconds:.3f}s, {integrated:.1f} LUFS, {true_peak:.1f} dBTP")
    return output


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--library", type=Path, default=DEFAULT_LIBRARY)
    parser.add_argument("--jobs", type=int, default=4)
    args = parser.parse_args()
    if args.jobs < 1:
        parser.error("--jobs must be positive")
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    cues = catalog["cues"]
    sources = []
    for cue in cues:
        source = args.library / cue["source"]["file"]
        if sha256(source) != cue["source"]["sha256"]:
            raise ValueError(f"{cue['id']}: source hash mismatch: {source}")
        sources.append(source)

    with tempfile.TemporaryDirectory(dir=OUTPUT.parent) as temporary:
        work = Path(temporary)
        with ThreadPoolExecutor(max_workers=args.jobs) as executor:
            outputs = list(executor.map(lambda item: prepare(*item, work), zip(cues, sources)))
        OUTPUT.mkdir(exist_ok=True)
        for output in outputs:
            output.replace(OUTPUT / output.name)
        updated_catalog = work / CATALOG.name
        updated_catalog.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        updated_catalog.replace(CATALOG)


if __name__ == "__main__":
    main()
