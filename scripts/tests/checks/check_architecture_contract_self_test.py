#!/usr/bin/env python3
"""Exercise dependency and design boundaries in isolated project snippets."""
from pathlib import Path
import tempfile
import unittest

if __package__:
    from . import check_architecture_contract as contract
else:
    import check_architecture_contract as contract


class ArchitectureContractTest(unittest.TestCase):
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)

    def write(self, path: str, source: str) -> None:
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(source, encoding="utf-8")

    def architecture(self) -> str:
        return "\n".join(contract.check_runtime_architecture(contract.ProjectScripts(self.root)))

    def design(self) -> str:
        return "\n".join(contract.check_design_paths(contract.ProjectScripts(self.root)))

    def test_chapter_identity_and_cosmetic_boundaries(self) -> None:
        self.write("scripts/content/chapters/example/stages.gd", 'const START = "S01"\n')
        self.write("scripts/battle/enemy.gd", 'var label = action.get("vfx", "") # B01\n')
        self.assertEqual(self.architecture(), "")
        self.write("scripts/campaign/progress.gd", 'var stage = "B01"\n')
        self.write("scripts/battle/enemy.gd", 'var live = action.has("vfx")\n')
        self.write("scripts/ui/pages/map.gd", 'const S = preload("res://scripts/content/chapters/example/stages.gd")\n')
        failures = self.architecture()
        self.assertIn("campaign-local ID", failures)
        self.assertIn("VFX availability", failures)
        self.assertIn("through a catalog", failures)

    def test_global_class_cycle(self) -> None:
        self.write("scripts/content/a.gd", "class_name Alpha\nvar other: Beta\n")
        self.write("scripts/content/b.gd", "class_name Beta\n")
        self.assertEqual(self.architecture(), "")  # Neither declaration creates a self-edge.
        self.write("scripts/content/b.gd", "class_name Beta\nvar other: Alpha\n")
        self.assertIn("runtime script file dependency cycle", self.architecture())

    def test_mixed_path_and_class_cycle(self) -> None:
        self.write("scripts/content/a.gd", 'class_name Alpha\nconst B := preload("b.gd")\n')
        self.write("scripts/content/b.gd", "var other: Alpha\n")
        self.assertIn("runtime script file dependency cycle", self.architecture())

    def test_full_pure_chain_and_implicit_base(self) -> None:
        self.write("scripts/campaign/a.gd", 'extends BASE\nconst BASE: String = "../battle/b.gd"\n')
        self.write("scripts/battle/b.gd", "extends ValueData\n")
        self.write("scripts/content/c.gd", "class_name ValueData\n")
        self.assertEqual(self.architecture(), "")
        self.write("scripts/content/c.gd", "class_name ValueData extends Resource\n")
        self.assertEqual(self.architecture(), "")
        self.write("scripts/content/c.gd", "class_name ValueData extends Node\n")
        failures = self.architecture()
        for path in ("scripts/campaign/a.gd", "scripts/battle/b.gd", "scripts/content/c.gd"):
            self.assertIn(f"{path}: expected a chain ending in RefCounted or Resource", failures)

    def test_inheritance_cycle(self) -> None:
        self.write("scripts/content/a.gd", "class_name Alpha extends Beta\n")
        self.write("scripts/content/b.gd", 'class_name Beta\nextends "a.gd"\n')
        failures = self.architecture()
        self.assertIn("runtime script file dependency cycle", failures)
        self.assertIn("scripts/content/a.gd: inheritance cycle", failures)

    def test_folded_and_project_wide_dependencies(self) -> None:
        self.write("scripts/tests/helpers/fixture.gd", "class_name TestHelper\n")
        self.write("scripts/tests/helpers/fixture.gd.uid", "uid://fixturehelper\n")
        self.write("scripts/tools/fixture.gd", "class_name ProjectTool\n")
        self.write("addons/sample/fixture.gd", "class_name AddonTool\n")
        self.write("assets/fixture.gd", "class_name AssetScript\n")
        self.write("effects/fixture.gd", "class_name EffectScript\n")
        self.write("effects/fixture.gd.uid", "uid://effectfixture\n")
        self.write("scripts/content/a.gd", '''
const TARGET: String = ("res://" + "scripts/tools/fixture.gd")
const FROM_TOOL := preload(TARGET)
const EFFECT := preload("uid://effectfixture")
var addon: AddonTool
var asset_script: AssetScript
func make():
	return load("uid://" + "fixturehelper")
''')
        self.write("scripts/ui/chronicle/a.gd", '''
const HELPER := preload("../../tests/helpers/fixture.gd")
var tool: ProjectTool
''')
        failures = self.architecture()
        for path in ("scripts/tests/helpers/fixture.gd", "scripts/tools/fixture.gd", "addons/sample/fixture.gd"):
            self.assertIn(f"forbidden dependency on non-exportable {path}", failures)
        self.assertIn("scripts/ui/chronicle/a.gd (ui/chronicle) has a forbidden dependency on non-exportable scripts/tests/helpers/fixture.gd", failures)
        for path in ("assets/fixture.gd", "effects/fixture.gd"):
            self.assertIn(f"forbidden dependency on {path}", failures)
        self.write("scripts/content/a.gd", "var helper: TestHelper\n")
        self.assertIn("scripts/content/a.gd (content) has a forbidden dependency on non-exportable scripts/tests/helpers/fixture.gd", self.architecture())

    def test_design_path_resolution(self) -> None:
        self.write("scripts/content/copy.gd", '''
const LABEL := "design"
const USER_FILE := "user://design/colors.json"
const ASSET_FILE := "res://assets/" + "design/colors.json"
# load("res://design/ignored.gd")
''')
        self.write("scripts/tests/helpers/unused.gd", 'const PATH := "res://design/unused.json"\n')
        self.write("scripts/tests/smoke/baimen_women_portraits_smoke.gd", 'const PATH := "res://design/approved.json"\n')
        self.assertEqual(self.design(), "")
        self.write("scripts/content/folded.gd", 'const TAIL := "ign/colors.json"\nconst PATH := "res://des" + TAIL\n')
        self.write("scripts/tests/smoke/entry_smoke.gd", 'extends "../helpers/middle.gd"\n')
        self.write("scripts/tests/helpers/middle.gd", 'const HELPER := preload("leaf.gd")\n')
        self.write("scripts/tests/helpers/leaf.gd", 'const PATH := "../../../design/helper.json"\n')
        for directory in ("assets", "scenes", "effects"):
            self.write(f"{directory}/probe.tscn", '[ext_resource type="Texture2D" path="res://design/scene.png" id="1"]\n')
        failures = self.design()
        self.assertIn("scripts/content/folded.gd:2: hardcoded design path: res://design/colors.json", failures)
        self.assertIn("scripts/tests/helpers/leaf.gd:1: hardcoded design path", failures)
        for directory in ("assets", "scenes", "effects"):
            self.assertIn(f"{directory}/probe.tscn:1: hardcoded design path", failures)

    def test_music_contract_requires_executable_tokens(self) -> None:
        cue = "MUSIC_CONTEXT.battle_cue( id, form_index )"
        signal = "view.music_context_changed.connect(_on_battle_music_context)"
        for source, valid in ((f"{cue}\n{signal}", True), (f"{cue}\n# {signal}", False),
                              (f'const LABEL = """{cue}"""\n{signal}', False)):
            tokens = [token[0] for token in contract.tokenize(source)]
            self.assertEqual(not contract.check_music_routing(tokens), valid)


if __name__ == "__main__":
    unittest.main()
