# Node-by-Node Implementation & API Connection Guide

This document details every node, credential, and API endpoint across all workflows in `workflows/`.

---

## Credentials to Configure in n8n UI
1. **Horror Studio Postgres** (`postgres`):
   - Host: `postgres`, Port: `5432`, Database: `horror_studio`, User/Password from `.env`.
2. **Google Drive Horror Studio** (`googleDriveOAuth2Api`):
   - Google Cloud Console -> Enable **Google Drive API** -> Create OAuth2 Web Client -> Add n8n callback URL (`http://localhost:5678/rest/oauth2-credential/callback`).
3. **YouTube Horror Channel** (`youTubeOAuth2Api`):
   - Google Cloud Console -> Enable **YouTube Data API v3** -> Connect OAuth2 in n8n.

*(All other APIs—OpenAI, Runway, ElevenLabs, Facebook Graph, Instagram Graph—use `$env.*` environment variables inside HTTP Request nodes so no keys are ever hardcoded in workflow JSONs.)*

---

## Workflow 00: Error Monitor & Alerting (`00_error_monitor_subworkflow.json`)
- **Error Trigger**: Captures any unhandled failure from Workflows 01–05.
- **Log Error to Postgres**: Inserts `workflow_id`, `workflow_name`, `execution_id`, `failed_node`, `error_message`, `stack_trace` into `execution_errors`.
- **Has Slack Webhook? / Notify Slack**: Sends immediate alert if `SLACK_WEBHOOK_URL` is set.

## Workflow 01: Horror Story Generator (`01_horror_story_generator.json`)
1. **Manual Trigger / Schedule Every 2 Days**: Triggers new story generation.
2. **Select Genre & Project ID** (`Code`): Picks from the 8 horror sub-genres and generates a unique `HOR-YYYYMMDD-XXXX` project code.
3. **OpenAI Generate Horror Script** (`HTTP Request` -> `POST https://api.openai.com/v1/chat/completions`): Uses `gpt-4o` with `response_format: { type: "json_object" }`, 3x retry.
4. **Parse & Validate Script JSON** (`Code`): Parses script JSON and computes token cost.
5. **Insert Project / Insert Story / Log OpenAI Cost** (`Postgres`): Persists project, story, and cost.
6. **Prepare Character Rows -> Insert Characters** (`Postgres`): Maps gender/role to ElevenLabs voice IDs.
7. **Prepare Scene Rows -> Insert Scenes** (`Postgres`): Saves scene-by-scene image prompts, motion prompts, narration, and suspense scores.
8. **Save Script to Google Drive** (`Google Drive`): Uploads `{project_code}_script.json` to `Scripts/`.

## Workflow 02: AI Movie Production (`02_ai_movie_production.json`)
1. **Claim Approved Project** (`Postgres`): Uses `FOR UPDATE SKIP LOCKED` to atomically claim one `script_approved` project.
2. **Create Project Directories** (`Execute Command`): Creates `/data/media/projects/{project_code}/{characters,images,scenes,audio,final}`.
3. **Generate YouTube Thumbnail** (`HTTP Request` -> `POST https://api.openai.com/v1/images/generations`, `gpt-image-1`, `1536x1024`) -> saves to disk & uploads to Drive `Thumbnails/`.
4. **Loop Over Scenes** (`SplitInBatches`, batchSize=1):
   - **Generate Scene Image**: `gpt-image-1` (`1536x1024`).
   - **Runway Start Image-to-Video**: `POST https://api.dev.runwayml.com/v1/image_to_video` (`X-Runway-Version: 2024-11-06`, `model: gen4_turbo`, `ratio: 1280:768`, `duration: 10`).
   - **Wait 15s -> Poll Runway Task Status**: `GET https://api.dev.runwayml.com/v1/tasks/{id}` until `status === 'SUCCEEDED'`.
   - **Download Scene Video**: Downloads MP4 to `scenes/scene_XXX.mp4`.
   - **Generate Scene Voiceover**: `POST https://api.elevenlabs.io/v1/text-to-speech/{voice_id}?output_format=mp3_44100_128`.
   - **Update Scene & Log Costs**: Updates `scenes` and logs OpenAI + Runway + ElevenLabs costs.
5. **Build Subtitles SRT -> FFmpeg Assemble 16:9 Movie**: Runs `scripts/ffmpeg/assemble_movie.sh`.
6. **Upload Final Movie to Drive -> Mark Movie Ready & Queue Approval**: Uploads to `Final Movies/` and inserts a pending row in `approvals`.

## Workflow 03: Horror Shorts Generator (`03_horror_shorts_generator.json`)
1. **Fetch Movie-Ready Project** (`Postgres`): Selects top highlight scenes.
2. **Generate Short Script** (`OpenAI gpt-4o`): Adapts into 4 vertical 9:16 beats (~40s).
3. **Loop Short Beats**: Generates `1024x1536` vertical images (`gpt-image-1`), animates via Runway `768:1280`, generates ElevenLabs voiceovers.
4. **Write Short Subtitles -> FFmpeg Assemble 9:16 Short**: Runs `scripts/ffmpeg/assemble_short.sh` (burns hook text + captions).
5. **Upload Short to Drive -> Save Short & Update Status**: Uploads to `YouTube Shorts/`, queues approval, sets `shorts_ready`.

## Workflow 04: Instagram Reels Marketing Generator (`04_instagram_reels_generator.json`)
1. **Fetch Shorts-Ready Project** (`Postgres`): Grabs top 4 scenes by `suspense_score`.
2. **Generate Reel Promo Plan** (`OpenAI gpt-4o`): Creates hook overlay, CTA, trailer VO, caption, and hashtags.
3. **Generate Trailer Voiceover** (`ElevenLabs`): Creates dramatic teaser narration.
4. **FFmpeg Assemble 9:16 Promo Reel**: Runs `scripts/ffmpeg/assemble_reel.sh` (crops 16:9 scenes to 9:16, overlays logo + hook + CTA, writes to `/data/media/public/reels/`).
5. **Upload Reel to Drive -> Save Reel & Mark Awaiting Approval**: Queues approval with `public_video_url` for Instagram Graph API.

## Workflow 05: Social Media Publishing & Approval (`05_social_media_publishing.json`)
1. **Dashboard Metrics Webhook** (`GET /webhook/horror-studio/dashboard`): Powers `dashboard/index.html`.
2. **Human Approval Webhook** (`POST /webhook/horror-studio/approve`):
   - If `decision === 'reject'`: Marks approval & project `rejected` with notes.
   - If `decision === 'approve'`: Routes by `asset_type` (`full_movie`, `youtube_short`, `instagram_reel`).
3. **Duplicate Guard**: `INSERT INTO publish_jobs ... ON CONFLICT (project_id, content_type, platform) DO NOTHING`.
4. **YouTube**: `n8n-nodes-base.youTube` (`video:upload`).
5. **Facebook Page**: `POST https://graph-video.facebook.com/{version}/{page_id}/videos` (`multipart/form-data`).
6. **Instagram Reels**: 3-step async Graph API (`POST /{ig_user_id}/media` with `media_type=REELS` -> `Wait` + `GET /{creation_id}?fields=status_code` -> `POST /{ig_user_id}/media_publish`).
