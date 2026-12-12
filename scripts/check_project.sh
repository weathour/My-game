#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

GODOT_BIN="${GODOT_BIN:-}"
if [[ -z "$GODOT_BIN" ]]; then
  if command -v godot >/dev/null 2>&1; then
    GODOT_BIN="$(command -v godot)"
  elif [[ -x "/home/weathour/.local/bin/godot-4.6.2" ]]; then
    GODOT_BIN="/home/weathour/.local/bin/godot-4.6.2"
  else
    GODOT_BIN=""
  fi
fi

if [[ -z "$GODOT_BIN" || ! -x "$GODOT_BIN" ]]; then
  echo "PROJECT_CHECK_FAILED: set GODOT_BIN to an executable Godot 4.6.2 binary"
  exit 1
fi

CHECK_DATA_DIR="$(mktemp -d /tmp/my-game-check.XXXXXX)"
export XDG_DATA_HOME="$CHECK_DATA_DIR/data"
export XDG_CONFIG_HOME="$CHECK_DATA_DIR/config"
export PYTHONDONTWRITEBYTECODE=1
CHECK_LOG_DIR="${PROJECT_CHECK_LOG_DIR:-$CHECK_DATA_DIR/logs}"
mkdir -p "$CHECK_LOG_DIR"
echo "Check logs: $CHECK_LOG_DIR"

GODOT_ERROR_PATTERN="SCRIPT ERROR|Parser Error|Parse Error|Invalid call|Failed to load script|Failed to instantiate|Compilation failed|^ERROR:"

# Keep crash diagnostics visible even when pipefail stops a preflight command.
run_godot_preflight() {
  local failure_marker="$1"
  local log="$2"
  local code=0
  shift 2
  "$@" 2>&1 | tee "$log" >/dev/null || code=$?
  if [[ "$code" != 0 ]]; then
    echo "$failure_marker exit=$code log=$log"
    tail -n 120 "$log"
    return "$code"
  fi
  if grep -E "$GODOT_ERROR_PATTERN" "$log"; then
    echo "$failure_marker"
    return 1
  fi
}

# Recovery is explicit and fails closed if any shared source/resource or the
# original evidence changed. The default full check path remains unchanged.
if [[ -n "${PROJECT_CHECK_REUSE_MANIFEST:-}" ]]; then
  python3 scripts/tests/checks/check_project_reuse.py check --manifest "$PROJECT_CHECK_REUSE_MANIFEST" --godot "$GODOT_BIN"
  python3 scripts/tests/checks/check_project_reuse.py self-test
fi

echo "== Python project checks =="
python3 scripts/tests/checks/check_docs_links.py
python3 scripts/tests/checks/check_project_config.py
python3 scripts/tests/checks/check_graph_update_self_test.py
python3 scripts/tests/checks/check_smoke_log_self_test.py
python3 scripts/tests/checks/check_architecture_contract.py
python3 scripts/tests/checks/check_architecture_contract_self_test.py
python3 scripts/tests/checks/check_story_content.py
python3 scripts/tests/checks/check_chronicle_cast_art.py
python3 scripts/tests/checks/check_jia_campaign_art.py
python3 scripts/tests/checks/check_jia_lord_epilogue_scope.py
python3 scripts/tests/checks/check_zhang_liao_summon_art.py
python3 scripts/tools/build_battle_sprite_bounds.py --check
python3 scripts/tools/pack_chronicle_vfx_sheets.py --check

if [[ -n "$GODOT_BIN" ]]; then
  echo "== Godot asset import =="
  run_godot_preflight GODOT_ASSET_IMPORT_FAILED "$CHECK_LOG_DIR/godot-import.log" \
    "$GODOT_BIN" --headless --path . --import
  echo "GODOT_ASSET_IMPORT_OK"

  echo "== Godot headless parse =="
  run_godot_preflight GODOT_PARSE_CHECK_FAILED "$CHECK_LOG_DIR/godot-check.log" \
    "$GODOT_BIN" --headless --path . --quit --verbose
  echo "GODOT_PARSE_CHECK_OK"

  echo "== Godot Chronicle entry scene smoke =="
  run_godot_preflight CHRONICLE_ENTRY_SCENE_SMOKE_FAILED "$CHECK_LOG_DIR/chronicle-entry-scene-smoke.log" \
    "$GODOT_BIN" --headless --path . res://scenes/chronicle/chronicle_shell.tscn --quit --verbose
  echo "CHRONICLE_ENTRY_SCENE_SMOKE_OK"

  needs_display() {
    case "$1" in
      *_render_smoke|chronicle_vs3_*|chronicle_vfx_art_smoke|chronicle_music_smoke|chronicle_music_playback_smoke|\
      chronicle_skill_audio_smoke|chronicle_combat_feedback_smoke|chronicle_party_drag_smoke) return 0 ;;
      *) return 1 ;;
    esac
  }

  run_smoke() {
    local script="$1"
    local name
    local log
    local display_args=(--headless)
    local runner=()
    local limit=90
    # Dense encounters and two continuous, resource-carrying routes exercise many
    # more production ticks than short UI fixtures. Keep their wall budget bounded.
    if [[ "$script" == *chronicle_enemy_campaign_smoke.gd ]]; then limit=480; fi
    if [[ "$script" == *chronicle_enemy_sessions_smoke.gd ]]; then limit=300; fi
    name="$(basename "${script%.gd}")"
    # This finite 17-case/3230-frame GL check exceeds 90s on two-CPU llvmpipe.
    if [[ "$name" == "zhang_liao_summon_render_smoke" && "${LIBGL_ALWAYS_SOFTWARE:-}" == "1" ]]; then limit=300; fi
    log="$CHECK_LOG_DIR/${name}.log"
    if [[ -n "${PROJECT_CHECK_REUSE_MANIFEST:-}" ]]; then
      local reuse_status=0
      python3 scripts/tests/checks/check_project_reuse.py reuse --manifest "$PROJECT_CHECK_REUSE_MANIFEST" \
        --godot "$GODOT_BIN" --script "$script" --output-log "$log" || reuse_status=$?
      if [[ "$reuse_status" == 0 ]]; then return; fi
      if [[ "$reuse_status" != 3 ]]; then exit "$reuse_status"; fi
    fi
    # Pixel assertions and actual music playback need a real display; CI
    # supplies Xvfb. Dummy still decodes/mixes audio without a hardware device.
    if needs_display "$name"; then
      display_args=(--rendering-method gl_compatibility --audio-driver Dummy)
      if command -v xvfb-run >/dev/null 2>&1; then
        runner=(xvfb-run --auto-servernum)
      elif [[ -z "${DISPLAY:-}" ]]; then
        echo "${name^^}_NEEDS_XVFB_OR_DISPLAY"
        exit 1
      fi
    fi
    echo "== Godot ${name//_/ } =="
    if ! XDG_DATA_HOME="$CHECK_DATA_DIR/$name/data" XDG_CONFIG_HOME="$CHECK_DATA_DIR/$name/config" \
        timeout "${limit}s" "${runner[@]}" "$GODOT_BIN" "${display_args[@]}" --path . --script "$script" 2>&1 | tee "$log"; then
      echo "${name^^}_FAILED"
      exit 1
    fi
    if ! python3 scripts/tests/checks/check_smoke_log.py "$script" "$log"; then
      exit 1
    fi
  }

  run_pack_smokes() {
    local pack_dir="$CHECK_DATA_DIR/pack-smokes"
    local empty_dir="$pack_dir/empty-cwd"
    local pack="$pack_dir/game.pck"
    local export_log="$CHECK_LOG_DIR/chronicle-pack-export.log"
    local script name external_script log
    local -a pack_smokes
    mapfile -d '' -t pack_smokes < <(find scripts/tests/pack -maxdepth 1 -type f -name '*_pack_smoke.gd' -print0 | LC_ALL=C sort -z)
    if [[ "${#pack_smokes[@]}" == 0 ]]; then
      echo "PROJECT_CHECK_FAILED: no pack smoke scripts found"
      exit 1
    fi
    mkdir -p "$empty_dir"

    echo "== Godot Linux development pack export for isolated pack smokes =="
    if ! XDG_DATA_HOME="$pack_dir/export-data" XDG_CONFIG_HOME="$pack_dir/export-config" \
        timeout 300s "$GODOT_BIN" --headless --path "$ROOT" --export-pack "Linux development" "$pack" \
        >"$export_log" 2>&1; then
      tail -n 80 "$export_log"
      echo "CHRONICLE_PACK_EXPORT_FAILED"
      exit 1
    fi
    if grep -E "$GODOT_ERROR_PATTERN" "$export_log"; then
      echo "CHRONICLE_PACK_EXPORT_DIAGNOSTIC_FAILED"
      exit 1
    fi
    if [[ ! -s "$pack" ]]; then
      echo "CHRONICLE_PACK_MISSING"
      exit 1
    fi
    local pack_bytes
    pack_bytes="$(stat -c '%s' "$pack")"
    echo "CHRONICLE_PACK path=$pack bytes=$pack_bytes"
    if [[ -e "$empty_dir/project.godot" || -d "$empty_dir/scripts" || -d "$empty_dir/assets" ]]; then
      echo "CHRONICLE_PACK_EMPTY_CWD_CONTAMINATED"
      exit 1
    fi

    for script in "${pack_smokes[@]}"; do
      name="$(basename "${script%.gd}")"
      external_script="$pack_dir/$name.gd"
      log="$CHECK_LOG_DIR/$name.log"
      cp "$script" "$external_script"
      echo "== Godot $name against isolated main pack from empty cwd =="
      if ! (
        cd "$empty_dir"
        XDG_DATA_HOME="$pack_dir/$name/data" XDG_CONFIG_HOME="$pack_dir/$name/config" \
          timeout 120s "$GODOT_BIN" --headless --path "$empty_dir" --main-pack "$pack" --script "$external_script"
      ) 2>&1 | tee "$log"; then
        echo "${name^^}_FAILED"
        exit 1
      fi
      if ! python3 scripts/tests/checks/check_smoke_log.py "$external_script" "$log"; then
        exit 1
      fi
    done
  }

  # These tests are excluded from the PCK and must run externally against one
  # shared export, with no source project available to satisfy res:// loads.
  run_pack_smokes

  # One display at a time. Opt-in workers use the same per-case XDG roots,
  # timeouts, exit checks and strict log validator as sequential runs.
  run_lane() {
    local script name
    for script in "$@"; do
      name="$(basename "${script%.gd}")"
      (run_smoke "$script") >"$CHECK_DATA_DIR/$name.stdout" 2>&1 || return 1
      touch "$CHECK_DATA_DIR/$name.passed" || return 1
    done
  }

  run_parallel_smokes() {
    local workers="$1" script name index lane pid failed=0
    local -a heavy=() headless=() display=() work=() batch=() pids=()
    shift
    for script in "$@"; do
      name="$(basename "${script%.gd}")"
      if needs_display "$name"; then
        display+=("$script")
      elif [[ "$name" == chronicle_enemy_campaign_smoke || "$name" == chronicle_enemy_sessions_smoke ]]; then
        heavy+=("$script")
      else
        headless+=("$script")
      fi
    done

    # Long simulations begin in separate lanes. The last lane owns GL and audio.
    work=("${heavy[@]}" "${headless[@]}")
    for ((lane=0; lane<workers-1; lane++)); do
      batch=()
      for ((index=lane; index<${#work[@]}; index+=workers-1)); do batch+=("${work[index]}"); done
      run_lane "${batch[@]}" &
      pids+=("$!")
    done
    run_lane "${display[@]}" || failed=1
    for pid in "${pids[@]}"; do wait "$pid" || failed=1; done

    # Replay complete stdout blocks in discovery order, independent of scheduling.
    # Never print a new Godot heading after an unvalidated process.
    for script in "$@"; do
      name="$(basename "${script%.gd}")"
      if [[ -f "$CHECK_DATA_DIR/$name.passed" ]]; then
        cat "$CHECK_DATA_DIR/$name.stdout"
      else
        failed=1
        echo "PROJECT_CHECK_FAILED: $name did not complete" >&2
        if [[ -f "$CHECK_DATA_DIR/$name.stdout" ]]; then tail -n 30 "$CHECK_DATA_DIR/$name.stdout" >&2; fi
        return 1
      fi
    done
    return "$failed"
  }

  jobs="${PROJECT_CHECK_JOBS:-1}"
  if [[ ! "$jobs" =~ ^[1-8]$ ]]; then
    echo "PROJECT_CHECK_FAILED: PROJECT_CHECK_JOBS must be between 1 and 8" >&2
    exit 1
  elif [[ "$jobs" == 1 ]]; then
    for smoke in scripts/tests/smoke/*_smoke.gd; do run_smoke "$smoke"; done
  else
    run_parallel_smokes "$jobs" scripts/tests/smoke/*_smoke.gd
  fi

fi

if [[ -n "${PROJECT_CHECK_REUSE_MANIFEST:-}" ]]; then
  python3 scripts/tests/checks/check_project_reuse.py check --manifest "$PROJECT_CHECK_REUSE_MANIFEST" --godot "$GODOT_BIN"
fi

if [[ -f graphify-out/graph.json ]] && command -v graphify >/dev/null 2>&1; then
  echo "== graphify update =="
  python3 scripts/tools/update_existing_graph.py
else
  echo "== graphify skipped: no existing index or command not found =="
fi

echo "PROJECT_CHECK_OK"
