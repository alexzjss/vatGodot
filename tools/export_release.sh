#!/usr/bin/env bash
set -euo pipefail

usage() {
	printf 'Uso: %s [linux|windows|all] [--skip-convert] [--vatbattles-dir CAMINHO] [--install-templates]\n' "${0##*/}"
}

fail() {
	printf 'Erro: %s\n' "$*" >&2
	exit 1
}

need() {
	command -v "$1" >/dev/null || fail "comando necessário não encontrado: $1"
}

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
target=""
source_dir="$root/../vatBattles"
skip_convert=false
install_templates=false
while (( $# )); do
	case "$1" in
		linux|windows|all)
			[[ -z "$target" ]] || fail "informe apenas um alvo"
			target="$1"
			;;
		--skip-convert) skip_convert=true ;;
		--install-templates) install_templates=true ;;
		--vatbattles-dir)
			[[ $# -gt 1 && -n "$2" && "$2" != -* ]] || fail "--vatbattles-dir exige um caminho"
			source_dir="$2"
			shift
			;;
		-h|--help) usage; exit 0 ;;
		*) usage >&2; fail "argumento desconhecido: $1" ;;
	esac
	shift
done
target="${target:-all}"

godot="${GODOT:-godot}"
need "$godot"
need python3
version="$("$godot" --version)"
[[ "$version" == 4.8.stable.* ]] || fail "use Godot 4.8 estável; encontrado: $version"
printf 'Godot: %s\n' "$version"

case "$(uname -s)" in
	Darwin) data_dir="$HOME/Library/Application Support/Godot" ;;
	MINGW*|MSYS*|CYGWIN*) data_dir="${APPDATA:-$HOME/AppData/Roaming}/Godot" ;;
	*) data_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot" ;;
esac
templates="$data_dir/export_templates/4.8.stable"
required=()
[[ "$target" == windows ]] || required+=(linux_release.x86_64)
[[ "$target" == linux ]] || required+=(windows_release_x86_64.exe)
missing=()
for name in "${required[@]}"; do
	[[ -s "$templates/$name" ]] || missing+=("$name")
done
if (( ${#missing[@]} )); then
	$install_templates || fail "templates ausentes em $templates: ${missing[*]}. Use --install-templates."
	need curl
	need unzip
	mkdir -p -- "$templates"
	download="$(mktemp -d "$templates/.download.XXXXXXXX")"
	trap 'rm -rf -- "$download"' EXIT
	printf 'Baixando os templates oficiais do Godot 4.8 (arquivo de 1,35 GB)…\n'
	curl --fail --location --retry 2 --connect-timeout 15 \
		--output "$download/templates.tpz" \
		https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz
	for name in "${missing[@]}"; do
		unzip -q "$download/templates.tpz" "templates/$name" -d "$download"
		install -m 755 "$download/templates/$name" "$templates/$name"
	done
	rm -rf -- "$download"
	trap - EXIT
fi
printf 'Templates disponíveis: %s\n' "${required[*]}"

if ! $skip_convert; then
	need git
	need node
	need npm
	[[ -f "$source_dir/package-lock.json" ]] || fail "checkout de vatBattles inválido: $source_dir"
	[[ -z "$(git -C "$source_dir" status --porcelain --untracked-files=no)" ]] || fail "vatBattles tem alterações versionadas; use um checkout limpo"
	npm --prefix "$source_dir" ci
	node "$root/tools/convert_assets.mjs" "$source_dir"
fi

python3 - "$root/assets/generated" <<'PY'
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
try:
    manifest = json.loads((root / "data/source.json").read_text(encoding="utf-8"))
    assert manifest["schema"] == 1 and manifest["commit"] and manifest["assets"]
    paths = [*manifest["assets"], "data/tuning.json", "data/chapters.json", "data/arenas.json",
             "data/scenes.json", "data/cronos.json", "data/duel.json",
             "duel/courtyard.glb", "duel/shinkai.glb", "duel/cronos.glb"]
    missing = [path for path in paths if not (root / path).is_file()]
    if missing:
        raise ValueError(f"{len(missing)} arquivo(s) ausente(s), primeiro: {missing[0]}")
    fonts = sum(1 for _ in (root / "fonts").rglob("*.woff2"))
    if fonts != manifest["counts"]["fonts"]:
        raise ValueError("quantidade de fontes não corresponde ao manifesto")
except (OSError, KeyError, TypeError, ValueError, AssertionError) as exc:
    sys.exit(f"Assets gerados inválidos: {exc}. Execute sem --skip-convert para reconverter.")
print(f"Assets conferidos: vatBattles {manifest['commit']}.", flush=True)
PY

cd -- "$root"
"$godot" --headless --path . --import

mkdir -p -- "$root/build"
stage="$(mktemp -d "$root/build/.release.XXXXXXXX")"
trap 'rm -rf -- "$stage"' EXIT

export_target() {
	local preset="$1" folder="$2" filename="$3" binary
	mkdir -p -- "$stage/$folder" "$root/build/$folder"
	binary="$stage/$folder/$filename"
	printf 'Exportando %s…\n' "$preset"
	"$godot" --headless --path . --export-release "$preset" "$binary"
	python3 - "$binary" "$preset" <<'PY'
import os
import struct
import sys

path, platform = sys.argv[1:]
try:
    with open(path, "rb") as binary:
        expected = b"\x7fELF" if platform == "Linux" else b"MZ"
        if binary.read(len(expected)) != expected:
            raise ValueError("formato de executável inesperado")
        size = binary.seek(0, os.SEEK_END)
        binary.seek(-12, os.SEEK_END)
        pack_size, magic = struct.unpack("<Q4s", binary.read(12))
        if magic != b"GDPC" or not 4 <= pack_size < size - 12:
            raise ValueError("rodapé do PCK embutido ausente ou inválido")
        binary.seek(size - 12 - pack_size)
        if binary.read(4) != b"GDPC":
            raise ValueError("cabeçalho do PCK embutido ausente")
    if platform == "Linux" and not os.access(path, os.X_OK):
        raise ValueError("binário Linux sem permissão de execução")
except (OSError, ValueError, struct.error) as exc:
    sys.exit(f"{platform}: exportação inválida: {exc}")
print(f"{platform}: executável com PCK embutido validado ({size} bytes).", flush=True)
PY
	if [[ "$preset" == Linux ]]; then
		if [[ "$(uname -sm)" == "Linux x86_64" ]]; then
			(cd -- "$stage/$folder" && PATH=/nonexistent "./$filename" --headless --quit-after 10)
			printf 'Linux: executável iniciou sem Node no PATH e sem arquivos do projeto ao lado.\n'
		fi
	fi
	mv -f -- "$binary" "$root/build/$folder/$filename"
	printf 'Pronto: build/%s/%s\n' "$folder" "$filename"
}

if [[ "$target" != windows ]]; then
	export_target Linux linux VinculosAlemDoTempo.x86_64
fi
if [[ "$target" != linux ]]; then
	export_target Windows windows VinculosAlemDoTempo.exe
fi
