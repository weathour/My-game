#!/usr/bin/env bash
# Linux development launcher for the White Gate encounter checkpoints.
set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"

install_desktop_entry() {
  local stage="$1"
  local title="$2"
  local file="$HOME/.local/share/applications/baimen-slice-${stage,,}.desktop"
  mkdir -p "$(dirname "$file")"
  cat >"$file" <<ENTRY
[Desktop Entry]
Type=Application
Name=$title
Comment=以独立存档和六名核心人物试玩白门楼
Exec=env "XDG_STATE_HOME=$HOME/.local/state" "$project_dir/scripts/tools/launch_vertical_slice.sh" $stage
Path=$project_dir
Icon=$project_dir/icon.svg
Terminal=false
Categories=Game;
StartupNotify=true
ENTRY
  chmod 755 "$file"
  printf '%s\n' "$file"
}

stage="${1:-}"
case "$stage" in
  --install)
    install_desktop_entry B12 '白门楼样板试玩 · 瘟灯鬼巷'
    install_desktop_entry B18 '白门楼样板试玩 · 独战吕布'
    exit 0
    ;;
  B12|B18) shift ;;
  *) printf 'Usage: %s B12|B18|--install\n' "$0" >&2; exit 2 ;;
esac

godot="${GODOT_BIN:-$HOME/.local/bin/godot}"
if [[ ! -x "$godot" ]]; then
  printf 'Godot executable unavailable: %s\n' "$godot" >&2
  exit 1
fi

umask 077
state_root="${XDG_STATE_HOME:-$HOME/.local/state}/my-game/playtest-vertical-slice"
mkdir -p "$state_root/$stage"
run_dir="$(mktemp -d "$state_root/$stage/run.XXXXXXXX")"
export MY_GAME_SLICE_RUN="$run_dir"
export XDG_DATA_HOME="$run_dir/data"
export XDG_CONFIG_HOME="$run_dir/config"
export XDG_CACHE_HOME="$run_dir/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"

"$godot" --headless --path "$project_dir" --log-file "$run_dir/bootstrap.log" \
  --script res://scripts/tools/seed_vertical_slice.gd -- "$stage"
exec "$godot" --path "$project_dir" --log-file "$run_dir/godot.log" "$@"
