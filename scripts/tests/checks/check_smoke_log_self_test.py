#!/usr/bin/env python3
if __package__:
    from .check_smoke_log import FAULTS, REQUIRED_SUCCESS, validate
    from .check_support import require
else:
    from check_smoke_log import FAULTS, REQUIRED_SUCCESS, validate
    from check_support import require


def expect(name: str, log: str, *, accepted: bool) -> None:
    errors = validate(name, log)
    require((not errors) == accepted, f"{name}: expected accepted={accepted}, got {errors} for {log!r}")


expect("legacy", "LEGACY_SMOKE_OK\n", accepted=True)
expect("legacy", "LEGACY_SMOKE: PASS\n", accepted=True)
expect("legacy", "enemy_glutton_occlusion_smoke: PASS\n", accepted=True)
expect("new", "NEW_SMOKE PASS checks=26 failures=0\n", accepted=True)
expect("new", "NEW_SMOKE PASS failures=0\n", accepted=True)
expect("new", "NEW_SMOKE PASS\n", accepted=True)
expect("new", "NEW_SMOKE PASS checks=672 failures=0 authored_moves=30 sessions=18 routes=2 portrait_capture=/tmp/boss.png\n", accepted=True)
expect("new", "NEW_SMOKE PASS checks=26 failures=1\n", accepted=False)
expect("new", "NEW_SMOKE PASS checks=26 failures=0 failures=1\n", accepted=False)
expect("new", "NEW_SMOKE PASS checks=26 failures=0 failures=0\n", accepted=False)
expect("new", "NEW_SMOKE PASS checks=26 failures=0 note=FAIL\n", accepted=False)
expect("new", "NEW_SMOKE PASS checks=26 failures=0 note=SCRIPT_ERROR\n", accepted=False)
expect("new", "NEW_SMOKE PASS checks=26 failures=0 unstructured note\n", accepted=False)
expect("new", "NEW_SMOKE PASS checks=not-a-count failures=0\n", accepted=False)
expect("new", "NEW_SMOKE PASS checks=26 failures=bogus\n", accepted=False)
expect("new", '{"outcome":"failed","failed_signals":0}\nNEW_SMOKE PASS checks=26 failures=0\n', accepted=True)
expect("new", "This is not a successful smoke result\n", accepted=False)
skill_notes = "MECHANIC_REAL_CAST_CONTRACT_OK: five skills\nACTIVE_SKILL_DISPATCH_CONTRACT_OK: 20 skills, four roles\n"
expect("skill_manual_mode_smoke", skill_notes + "SKILL_MANUAL_MODE_SMOKE_OK\n", accepted=True)
require(validate("skill_manual_mode_smoke", skill_notes) == ["missing successful smoke result"], "incomplete skill smoke diagnostic changed")
expect("new", "SCRIPT ERROR: unexpected\nNEW_SMOKE PASS\n", accepted=False)
expect("new", "NEW_SMOKE FAIL 1\nNEW_SMOKE PASS\n", accepted=False)
expect("new", "Godot Engine\n", accepted=False)
for name, marker in REQUIRED_SUCCESS.items():
    expect(name, marker + " checks=26 failures=0\n", accepted=True)
    expect(name, "UNRELATED_SMOKE_OK\n", accepted=False)
    expect(name, marker + " checks=26 failures=1\n", accepted=False)
    expect(name, marker + " checks=26 failures=0\nERROR: unexpected\n", accepted=False)
for name, faults in FAULTS.items():
    for marker, error in faults.items():
        expect(name, marker + "\n" + error + "\nSMOKE_OK\n", accepted=True)
        expect("another_test", marker + "\n" + error + "\nSMOKE_OK\n", accepted=False)
        expect(name, marker + "\nERROR: unrelated failure\nSMOKE_OK\n", accepted=False)
        expect(name, marker + "\nintervening output\n" + error + "\nSMOKE_OK\n", accepted=False)
        expect(name, marker + "\n" + error + "\n" + error + "\nSMOKE_OK\n", accepted=False)
        expect(name, error + "\nSMOKE_OK\n", accepted=False)
        expect(name, marker + "\n" + error + "\nSCRIPT ERROR: unexpected\nSMOKE_OK\n", accepted=False)
# A new campaign fault remains scoped to one exact marker/error pair.
campaign_name = "chronicle_character_campaign_smoke"
campaign_marker = "EXPECTED_FAULT_INJECTION: post-battle story save rejected"
campaign_error = "ERROR: Could not create directory: '/proc/character-campaign-story-write-rejected'."
expect(campaign_name, campaign_marker + "\n" + campaign_error + "\nCHRONICLE_CHARACTER_CAMPAIGN_SMOKE PASS checks=44 failures=0\n", accepted=True)
expect(campaign_name, campaign_marker + "\n" + campaign_error.replace("write-rejected", "write-rejected-other") + "\nSMOKE_OK\n", accepted=False)
expect(campaign_name, campaign_marker + " (unexpected)\n" + campaign_error + "\nSMOKE_OK\n", accepted=False)
expect(campaign_name, campaign_marker + "\n" + campaign_error + "\n", accepted=False)
print("SMOKE_LOG_SELF_TEST_OK")
