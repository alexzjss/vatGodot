#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
godot="${GODOT:-godot}"
if ! command -v "$godot" >/dev/null; then
	printf 'Erro: Godot não encontrado: %s\n' "$godot" >&2
	exit 1
fi

suites=(duel_flow audio_flow parity_matrix)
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
