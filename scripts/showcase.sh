#!/bin/bash
# Renders the films for the README into docs/. Needs ffmpeg.
#   scripts/showcase.sh            all of them
#   scripts/showcase.sh install    only the named ones; .ru is the Russian version
set -euo pipefail
cd "$(dirname "$0")/.."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SOURCES=()
for file in Sources/NotchPeek/*.swift; do [[ "$file" == */main.swift ]] || SOURCES+=("$file"); done
swiftc -O -o "$WORK/showcase" scripts/showcase/*.swift "${SOURCES[@]}" \
    -F/System/Library/PrivateFrameworks -framework SkyLight

mkdir -p docs
PARTS=4
[[ $# -gt 0 ]] || set -- showcase swipe hover hover.ru install install.ru blocked blocked.ru
for film in "$@"; do
    FRAMES="$("$WORK/showcase" "$film" length)"
    SIZE=$(((FRAMES + PARTS - 1) / PARTS))
    PIDS=()
    : > "$WORK/list.txt"
    for ((i = 0; i < PARTS; i++)); do
        "$WORK/showcase" "$film" $((i * SIZE)) $SIZE | ffmpeg -v error -y -f rawvideo -pix_fmt rgba -s 1600x1000 -r 60 -i - \
            -c:v libx264 -qp 0 -preset ultrafast "$WORK/$i.mkv" &
        PIDS+=($!)
        echo "file '$WORK/$i.mkv'" >> "$WORK/list.txt"
    done
    for pid in "${PIDS[@]}"; do wait "$pid"; done

    ffmpeg -v error -y -f concat -safe 0 -i "$WORK/list.txt" -map_metadata -1 -filter_complex \
        "fps=30,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
        "docs/$film.gif"
    if [[ "$film" == showcase ]]; then
        ffmpeg -v error -y -f concat -safe 0 -i "$WORK/list.txt" -c:v libx264 -crf 17 -preset slow -pix_fmt yuv420p \
            -movflags +faststart -map_metadata -1 docs/showcase.mp4
    fi
    ls -lh "docs/$film.gif"
done
