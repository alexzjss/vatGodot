#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 3 || ( $1 != sfx && $1 != bgm ) ]]; then
    printf 'Uso: %s sfx|bgm DIRETÓRIO_ENTRADA DIRETÓRIO_SAÍDA\n' "$0" >&2
    exit 2
fi

kind=$1
source_dir=$(realpath -e -- "$2")
if [[ ! -d $source_dir ]]; then
    printf 'Não é um diretório: %s\n' "$source_dir" >&2
    exit 2
fi
output_dir=$(realpath -m -- "$3")
if [[ $source_dir == "$output_dir" ]]; then
    printf 'Entrada e saída precisam ser diretórios diferentes.\n' >&2
    exit 2
fi
command -v ffmpeg >/dev/null

if [[ $kind == sfx ]]; then
    extension=wav
    encoder=(-ac 1 -c:a pcm_s16le)
else
    extension=ogg
    encoder=(-ac 2 -c:a libvorbis -q:a 5)
fi

count=0
failures=0
temporary=
trap 'if [[ -n $temporary ]]; then rm -f -- "$temporary"; fi' EXIT
declare -A seen=()

while IFS= read -r -d '' input; do
    relative=${input#"$source_dir"/}
    output="$output_dir/${relative%.*}.$extension"
    if [[ ${seen[$output]+used} ]]; then
        printf 'Colisão de nomes: %s e %s -> %s\n' "${seen[$output]}" "$input" "$output" >&2
        failures=$((failures + 1))
        continue
    fi
    seen["$output"]=$input
    mkdir -p -- "$(dirname -- "$output")"
    temporary=$(mktemp --suffix=".$extension" "$output.XXXXXX")
    if ffmpeg -nostdin -hide_banner -loglevel error -y -i "$input" \
        -map 0:a:0 -vn -ar 48000 "${encoder[@]}" "$temporary"; then
        mv -f -- "$temporary" "$output"
        printf '%s -> %s\n' "$relative" "$output"
        count=$((count + 1))
    else
        rm -f -- "$temporary"
        failures=$((failures + 1))
    fi
    temporary=
done < <(find "$source_dir" -type d -path "$output_dir" -prune -o -type f \
    \( -iname '*.wav' -o -iname '*.mp3' -o -iname '*.ogg' -o -iname '*.flac' \
       -o -iname '*.m4a' -o -iname '*.aac' -o -iname '*.aiff' -o -iname '*.opus' \) -print0 | sort -z)

printf '%s: %d convertidos, %d erros\n' "$kind" "$count" "$failures"
(( failures == 0 ))
