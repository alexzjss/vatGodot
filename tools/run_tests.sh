#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
godot="${GODOT:-godot}"
if ! command -v "$godot" >/dev/null; then
	printf 'Erro: Godot não encontrado: %s\n' "$godot" >&2
	exit 1
fi

suites=(duel_flow duel_trio_flow combat_roster combat_simulation combat_anim_rig
	boss_flow tasks_framework_flow campaign_tasks_flow hunts_coliseum_wild_flow
	art_runtime story_flow ui_progress_saves world_flow world_terrain
	world_places world_gameplay world_input world_tacmap audio_flow parity_matrix)
passed=0
failed=()
for suite in "${suites[@]}"; do
	printf '\n=== %s ===\n' "$suite"
	if "$godot" --headless --path . --fixed-fps 120 --script "tests/$suite.gd"; then
		passed=$((passed + 1))
	else
		failed+=("$suite")
	fi
done

printf '\nSuítes: %d/%d aprovadas.\n' "$passed" "${#suites[@]}"
if (( ${#failed[@]} )); then
	printf 'Falharam: %s\n' "${failed[*]}" >&2
	exit 1
fi
