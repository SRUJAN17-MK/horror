#!/usr/bin/env bash
set -euo pipefail

# Usage: assemble_short.sh <short_dir> <output_mp4> <hook_text> [ambience_mp3]
SHORT_DIR="${1:?Missing short_dir}"
OUTPUT_MP4="${2:?Missing output_mp4}"
HOOK_TEXT="${3:-DON'T LOOK BEHIND YOU}"
AMBIENCE_MP3="${4:-}"

WORK_DIR="${SHORT_DIR}/work"
mkdir -p "${WORK_DIR}"

CONCAT_LIST="${WORK_DIR}/concat.txt"
: > "${CONCAT_LIST}"

for vid in "${SHORT_DIR}"/beats/beat_*.mp4; do
  [ -e "${vid}" ] || continue
  base=$(basename "${vid}" .mp4)
  aud="${SHORT_DIR}/audio/${base}.mp3"
  norm_clip="${WORK_DIR}/${base}_9x16.mp4"

  if [ -f "${aud}" ]; then
    ffmpeg -y -i "${vid}" -i "${aud}" \
      -vf "scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,fps=30,format=yuv420p" \
      -c:v libx264 -preset fast -crf 20 \
      -c:a aac -b:a 192k -ar 44100 -ac 2 \
      -map 0:v:0 -map 1:a:0 -shortest \
      "${norm_clip}"
  else
    ffmpeg -y -f lavfi -i anullsrc=channel_layout=stereo:sample_rate=44100 -i "${vid}" \
      -vf "scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,fps=30,format=yuv420p" \
      -c:v libx264 -preset fast -crf 20 \
      -c:a aac -b:a 192k -shortest \
      -map 1:v:0 -map 0:a:0 \
      "${norm_clip}"
  fi
  echo "file '${norm_clip}'" >> "${CONCAT_LIST}"
done

RAW_CONCAT="${WORK_DIR}/raw_short.mp4"
ffmpeg -y -f concat -safe 0 -i "${CONCAT_LIST}" -c copy "${RAW_CONCAT}"

# Escape single quotes for drawtext
SAFE_HOOK=$(printf '%s' "${HOOK_TEXT}" | sed "s/'/\\\\'/g")
VF_CHAIN="drawtext=text='${SAFE_HOOK}':fontcolor=white:fontsize=64:borderw=4:bordercolor=black:x=(w-text_w)/2:y=240:enable='between(t,0,3)'"

SRT_FILE="${SHORT_DIR}/subtitles.srt"
if [ -f "${SRT_FILE}" ]; then
  ESCAPED_SRT=$(echo "${SRT_FILE}" | sed 's/:/\\:/g')
  VF_CHAIN="${VF_CHAIN},subtitles='${ESCAPED_SRT}':force_style='FontName=Arial,FontSize=24,Bold=1,PrimaryColour=&H0000FFFF,OutlineColour=&H00000000,Outline=3,Alignment=2,MarginV=260'"
fi

if [ -n "${AMBIENCE_MP3}" ] && [ -f "${AMBIENCE_MP3}" ]; then
  ffmpeg -y -i "${RAW_CONCAT}" -stream_loop -1 -i "${AMBIENCE_MP3}" \
    -vf "${VF_CHAIN}" \
    -filter_complex "[1:a]volume=0.16[amb];[0:a][amb]amix=inputs=2:duration=first,loudnorm=I=-14:TP=-1.5:LRA=11[aout]" \
    -map 0:v:0 -map "[aout]" \
    -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p \
    -c:a aac -b:a 192k -t 58 -movflags +faststart \
    "${OUTPUT_MP4}"
else
  ffmpeg -y -i "${RAW_CONCAT}" \
    -vf "${VF_CHAIN}" \
    -af "loudnorm=I=-14:TP=-1.5:LRA=11" \
    -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p \
    -c:a aac -b:a 192k -t 58 -movflags +faststart \
    "${OUTPUT_MP4}"
fi

echo "Short assembled successfully: ${OUTPUT_MP4}"
