#!/usr/bin/env bash
set -euo pipefail

# Usage: assemble_reel.sh <reel_dir> <output_mp4> <hook_text> <cta_text> <teaser_vo_mp3> [logo_png] [clip1.mp4 clip2.mp4 ...]
REEL_DIR="${1:?Missing reel_dir}"
OUTPUT_MP4="${2:?Missing output_mp4}"
HOOK_TEXT="${3:-WATCH THIS ALONE AT 3AM}"
CTA_TEXT="${4:-WATCH FULL MOVIE ON YOUTUBE}"
TEASER_VO="${5:-}"
LOGO_PNG="${6:-}"
shift 6 || true

WORK_DIR="${REEL_DIR}/work"
mkdir -p "${WORK_DIR}"

CONCAT_LIST="${WORK_DIR}/concat.txt"
: > "${CONCAT_LIST}"

idx=1
for clip in "$@"; do
  [ -e "${clip}" ] || continue
  out_clip="${WORK_DIR}/reel_seg_${idx}.mp4"
  # Center-crop 16:9 movie scene to 9:16 (1080x1920), trim to 8s max per teaser cut
  ffmpeg -y -i "${clip}" -t 8 \
    -vf "scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,fps=30,format=yuv420p" \
    -an -c:v libx264 -preset fast -crf 20 \
    "${out_clip}"
  echo "file '${out_clip}'" >> "${CONCAT_LIST}"
  idx=$((idx + 1))
done

RAW_VIDEO="${WORK_DIR}/raw_reel.mp4"
ffmpeg -y -f concat -safe 0 -i "${CONCAT_LIST}" -c copy "${RAW_VIDEO}"

SAFE_HOOK=$(printf '%s' "${HOOK_TEXT}" | sed "s/'/\\\\'/g")
SAFE_CTA=$(printf '%s' "${CTA_TEXT}" | sed "s/'/\\\\'/g")

TEXT_FILTERS="drawtext=text='${SAFE_HOOK}':fontcolor=white:fontsize=58:borderw=4:bordercolor=red:x=(w-text_w)/2:y=240:enable='between(t,0,3.5)',drawtext=text='${SAFE_CTA}':fontcolor=yellow:fontsize=46:borderw=4:bordercolor=black:x=(w-text_w)/2:y=1580:enable='gte(t,10)'"

if [ -n "${LOGO_PNG}" ] && [ -f "${LOGO_PNG}" ]; then
  if [ -n "${TEASER_VO}" ] && [ -f "${TEASER_VO}" ]; then
    ffmpeg -y -i "${RAW_VIDEO}" -i "${LOGO_PNG}" -i "${TEASER_VO}" \
      -filter_complex "[1:v]scale=180:-1[logo];[0:v][logo]overlay=W-w-40:60,${TEXT_FILTERS}[vout];[2:a]loudnorm=I=-14:TP=-1.5:LRA=11[aout]" \
      -map "[vout]" -map "[aout]" -shortest -t 42 \
      -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart \
      "${OUTPUT_MP4}"
  else
    ffmpeg -y -i "${RAW_VIDEO}" -i "${LOGO_PNG}" -f lavfi -i anullsrc=channel_layout=stereo:sample_rate=44100 \
      -filter_complex "[1:v]scale=180:-1[logo];[0:v][logo]overlay=W-w-40:60,${TEXT_FILTERS}[vout]" \
      -map "[vout]" -map 2:a:0 -shortest -t 42 \
      -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart \
      "${OUTPUT_MP4}"
  fi
else
  if [ -n "${TEASER_VO}" ] && [ -f "${TEASER_VO}" ]; then
    ffmpeg -y -i "${RAW_VIDEO}" -i "${TEASER_VO}" \
      -vf "${TEXT_FILTERS}" -af "loudnorm=I=-14:TP=-1.5:LRA=11" \
      -map 0:v:0 -map 1:a:0 -shortest -t 42 \
      -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart \
      "${OUTPUT_MP4}"
  else
    ffmpeg -y -i "${RAW_VIDEO}" -f lavfi -i anullsrc=channel_layout=stereo:sample_rate=44100 \
      -vf "${TEXT_FILTERS}" \
      -map 0:v:0 -map 1:a:0 -shortest -t 42 \
      -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart \
      "${OUTPUT_MP4}"
  fi
fi

echo "Instagram Reel assembled successfully: ${OUTPUT_MP4}"
