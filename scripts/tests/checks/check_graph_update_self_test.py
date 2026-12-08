#!/usr/bin/env python3
import json
import sys
import tempfile
from pathlib import Path
from unittest.mock import patch

if __package__:
    from .check_support import require
else:
    from check_support import require

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts/tools"))
from update_existing_graph import update

with tempfile.TemporaryDirectory() as temp:
    root = Path(temp)
    (root / "scripts").mkdir()
    (root / "scripts/new.gd").write_text("extends Node\n")
    graph = root / "graphify-out"
    graph.mkdir()
    original = b'{"nodes": [{"source_file": "scripts/old.gd"}]}'
    (graph / "graph.json").write_bytes(original)
    (graph / "GRAPH_REPORT.md").write_text("# Prior graph\n")
    (graph / "manifest.json").write_text("prior manifest")

    def partial_update(*args, **kwargs):
        (graph / "graph.json").write_text('{"nodes": []}')
        (graph / "manifest.json").write_text("partial manifest")
        return type("Result", (), {"returncode": 0})()

    with patch("update_existing_graph.subprocess.run", side_effect=partial_update), patch("update_existing_graph.supports_godot", return_value=True):
        require(not update(root), "accepted a partial graph")
    require((graph / "graph.json").read_bytes() == original, "partial update replaced the prior graph")
    require((graph / "manifest.json").read_text() == "prior manifest", "partial update replaced the prior manifest")
    require("STALE" in (graph / "GRAPH_REPORT.md").read_text(), "partial update did not report a stale graph")
    require((graph / ".needs_update").exists(), "partial update cleared the stale marker")

    def covered_update(*args, **kwargs):
        (graph / "graph.json").write_text(json.dumps({"nodes": [{"source_file": "scripts/new.gd"}]}))
        return type("Result", (), {"returncode": 0})()

    # Retained old nodes alone must not count as current Godot extraction.
    with patch("update_existing_graph.subprocess.run", side_effect=covered_update), patch("update_existing_graph.supports_godot", return_value=False):
        require(not update(root), "accepted an update without Godot support")
    require((graph / "graph.json").read_bytes() == original, "unsupported update replaced the prior graph")
    with patch("update_existing_graph.subprocess.run", side_effect=covered_update), patch("update_existing_graph.supports_godot", return_value=True):
        require(update(root), "rejected the complete update")
    require("scripts/new.gd" in (graph / "graph.json").read_text(), "complete update omitted the current script")
    require(not (graph / ".needs_update").exists(), "complete update left the stale marker")

print("GRAPH_UPDATE_SELF_TEST_OK")
