#!/usr/bin/env bash
set -euo pipefail

# Usage: assemble_movie.sh <project_dir> <output_mp4> [ambience_mp3]
PROJECT_DIR="${1:?Missing project_dir}"
OUTPUT_MP4="${2:?Missing output_mp4}"
AMBIENCE_MP3="${3:-}"

WORK_DIR="${PROJECT_DIR}/work_movie"
mkdir -p "${WORK_DIR}"

CONCAT_LIST="${WORK_DIR}/concat.txt"
: > "${CONCAT_LIST}"

# Normalize each scene: 1920x1080 24fps H.264 + merge scene audio
for vid in "${PROJECT_DIR}"/scenes/scene_*.mp4; do
  [ -e "${vid}" ] || continue
  base=$(basename "${vid}" .mp4)
  aud="${PROJECT_DIR}/audio/${base}.mp3"
  norm_clip="${WORK_DIR}/${base}_norm.mp4"

  if [ -f "${aud}" ]; then
    ffmpeg -y -i "${vid}" -i "${aud}" \
      -vf "scale=1920:1080:force_original_aspect_ratio=increase,crop=1920:1080,fps=24,format=yuv420p" \
      -c:v libx264 -preset medium -crf 20 \
      -c:a aac -b:a 192k -ar 44100 -ac 2 \
      -map 0:v:0 -map 1:a:0 -shortest \
      "${norm_clip}"
  else
    ffmpeg -y -f lavfi -i anullsrc=channel_layout=stereo:sample_rate=44100 -i "${vid}" \
      -vf "scale=1920:1080:force_original_aspect_ratio=increase,crop=1920:1080,fps=24,format=yuv420p" \
      -c:v libx264 -preset medium -crf 20 \
      -c:a aac -b:a 192k -shortest \
      -map 1:v:0 -map 0:a:0 \
      "${norm_clip}"
  fi

  echo "file '${norm_clip}'" >> "${CONCAT_LIST}"
done

RAW_CONCAT="${WORK_DIR}/raw_concat.mp4"
ffmpeg -y -f concat -safe 0 -i "${CONCAT_LIST}" -c copy "${RAW_CONCAT}"

SRT_FILE="${PROJECT_DIR}/subtitles.srt"
SUB_FILTER=""
if [ -f "${SRT_FILE}" ]; then
  # Burn subtle cinematic subtitles at bottom
  ESCAPED_SRT=$(echo "${SRT_FILE}" | sed 's/:/\\:/g')
  SUB_FILTER="-vf subtitles='${ESCAPED_SRT}':force_style='FontName=Arial,FontSize=20,PrimaryColour=&H00FFFFFF,OutlineColour=&H00000000,Outline=2,MarginV=35'"
fi

if [ -n "${AMBIENCE_MP3}" ] && [ -f "${AMBIENCE_MP3}" ]; then
  ffmpeg -y -i "${RAW_CONCAT}" -stream_loop -1 -i "${AMBIENCE_MP3}" \
    -filter_complex "[1:a]volume=0.14[amb];[0:a][amb]amix=inputs=2:duration=first:dropout_transition=3,loudnorm=I=-14:TP=-1.5:LRA=11[aout]" \
    ${SUB_FILTER} \
    -map 0:v:0 -map "[aout]" \
    -c:v libx264 -preset medium -crf 19 -pix_fmt yuv420p \
    -c:a aac -b:a 192k -movflags +faststart \
    "${OUTPUT_MP4}"
else
  ffmpeg -y -i "${RAW_CONCAT}" \
    ${SUB_FILTER} \
    -af "loudnorm=I=-14:TP=-1.5:LRA=11" \
    -c:v libx264 -preset medium -crf 19 -pix_fmt yuv420p \
    -c:a aac -b:a 192k -movflags +faststart \
    "${OUTPUT_MP4}"
fi

echo "Movie assembled successfully: ${OUTPUT_MP4}"
