#!/bin/bash
# Renders docs/showcase.mp4 and docs/showcase.gif. Needs ffmpeg.
set -euo pipefail
cd "$(dirname "$0")/.."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SOURCES=()
for file in Sources/NotchPeek/*.swift; do [[ "$file" == */main.swift ]] || SOURCES+=("$file"); done
swiftc -O -o "$WORK/showcase" scripts/showcase/*.swift "${SOURCES[@]}" \
    -F/System/Library/PrivateFrameworks -framework SkyLight

FRAMES=660 PARTS=4
SIZE=$((FRAMES / PARTS))
for ((i = 0; i < PARTS; i++)); do
    "$WORK/showcase" $((i * SIZE)) $SIZE | ffmpeg -v error -f rawvideo -pix_fmt rgba -s 1600x1000 -r 60 -i - \
        -c:v libx264 -qp 0 -preset ultrafast "$WORK/$i.mkv" &
    PIDS[i]=$!
done
for pid in "${PIDS[@]}"; do wait "$pid"; done
for ((i = 0; i < PARTS; i++)); do echo "file '$WORK/$i.mkv'"; done > "$WORK/list.txt"

mkdir -p docs
ffmpeg -v error -y -f concat -safe 0 -i "$WORK/list.txt" -c:v libx264 -crf 17 -preset slow -pix_fmt yuv420p \
    -movflags +faststart -map_metadata -1 docs/showcase.mp4 &
ffmpeg -v error -y -f concat -safe 0 -i "$WORK/list.txt" -map_metadata -1 -filter_complex \
    "fps=30,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
    docs/showcase.gif &
wait
ls -lh docs/showcase.*
