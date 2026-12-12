#!/usr/bin/env bash
# Each process gets a private, disposable campaign and settings tree.
set -euo pipefail

if [[ ! "${1:-}" =~ ^B(0[1-9]|1[0-8])$ ]] || (( $# > 2 )) || [[ $# == 2 && "$2" != --check ]]; then
  printf 'Usage: %s B01…B18 [--check]\n' "$0" >&2
  exit 2
fi
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
godot="${GODOT_BIN:-$HOME/.local/bin/godot}"
if [[ ! -x "$godot" ]]; then
  printf 'Godot executable unavailable: %s\n' "$godot" >&2
  exit 1
fi
umask 077
run_dir="$(mktemp -d "/tmp/white-gate-practice.$1.XXXXXXXX")"
trap 'rm -rf -- "$run_dir"' EXIT
export MY_GAME_CHAPTER_RUN="$run_dir"
export XDG_DATA_HOME="$run_dir/data" XDG_CONFIG_HOME="$run_dir/config"
export XDG_CACHE_HOME="$run_dir/cache" XDG_STATE_HOME="$run_dir/state"
mkdir "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_STATE_HOME"
printf '%s' "$1" >"$run_dir/seed.once"
args=()
if [[ "${2:-}" == --check ]]; then args+=(--headless); fi
"$godot" "${args[@]}" --path "$project_dir" --log-file "$run_dir/godot.log" \
  --script res://scripts/tools/seed_chapter_practice.gd -- "$@"
