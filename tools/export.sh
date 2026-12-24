#!/usr/bin/env bash
# Gera o executável do jogo em build/.
# Uso: GODOT=/caminho/godot tools/export.sh [windows|linux|todos]
# Precisa dos modelos de exportação (export templates) da mesma versão da Godot.
set -euo pipefail
cd "$(dirname "$0")/.."

GODOT="${GODOT:-godot}"
alvo="${1:-todos}"
case "$alvo" in
  windows) presets=(Windows) ;;
  linux) presets=(Linux) ;;
  todos) presets=(Windows Linux) ;;
  *) echo "Uso: $0 [windows|linux|todos]" >&2; exit 2 ;;
esac
command -v "$GODOT" >/dev/null || { echo "Godot não encontrada. Defina GODOT=/caminho/godot" >&2; exit 1; }

# a Godot não deve importar o que ela mesma gerou nem as capturas de tela
mkdir -p build && touch build/.gdignore

timeout 1800 "$GODOT" --headless --path . --import

for preset in "${presets[@]}"; do
  case "$preset" in
    Windows) saida=build/windows/VinculosAlemDoTempo.exe ;;
    Linux) saida=build/linux/VinculosAlemDoTempo.x86_64 ;;
  esac
  mkdir -p "$(dirname "$saida")"
  rm -f "$saida"
  timeout 1800 "$GODOT" --headless --path . --export-release "$preset" "$saida"
  [ -s "$saida" ] || { echo "Falhou: $saida não foi gerado (faltam os export templates?)" >&2; exit 1; }
  echo "Pronto: $saida"
done
