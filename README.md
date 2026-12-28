# AI Horror Entertainment Studio (n8n Automation System)

A production-ready, modular AI Horror Movie, YouTube Shorts, and Instagram Reels production and distribution studio powered by **n8n**, **PostgreSQL**, **FFmpeg**, **OpenAI**, **Runway**, **ElevenLabs**, **Google Drive**, **YouTube**, **Facebook**, and **Instagram**.

---

## 1. System Architecture

```mermaid
flowchart LR
    WF1[01 Horror Story Generator] -->|script_approved| DB[(PostgreSQL)]
    DB --> WF2[02 AI Movie Production]
    WF2 -->|gpt-image-1 + Runway + ElevenLabs + FFmpeg| DRV[(Google Drive)]
    WF2 -->|movie_ready| WF3[03 Horror Shorts Generator]
    WF3 -->|shorts_ready| WF4[04 Instagram Reels Generator]
    WF4 -->|awaiting_approval| DASH[Approval Dashboard]
    DASH -->|POST /approve| WF5[05 Social Media Publishing]
    WF5 --> YT[YouTube Full + Shorts]
    WF5 --> FB[Facebook Full + Reels]
    WF5 --> IG[Instagram Reels]
    ERR[00 Error Monitor] -.->|Error Trigger| DB
```

---

## 2. Google Drive Folder Structure

Create a root folder named `AI Horror Studio` in Google Drive with these 11 subfolders, and copy each subfolder's ID into `.env`:
- `Stories/` (`GDRIVE_STORIES_FOLDER_ID`)
- `Scripts/` (`GDRIVE_SCRIPTS_FOLDER_ID`)
- `Characters/` (`GDRIVE_CHARACTERS_FOLDER_ID`)
- `Scene Images/` (`GDRIVE_SCENE_IMAGES_FOLDER_ID`)
- `Generated Video Scenes/` (`GDRIVE_VIDEO_SCENES_FOLDER_ID`)
- `Final Movies/` (`GDRIVE_FINAL_MOVIES_FOLDER_ID`)
- `YouTube Shorts/` (`GDRIVE_YOUTUBE_SHORTS_FOLDER_ID`)
- `Instagram Reels/` (`GDRIVE_INSTAGRAM_REELS_FOLDER_ID`)
- `Facebook Videos/` (`GDRIVE_FACEBOOK_VIDEOS_FOLDER_ID`)
- `Thumbnails/` (`GDRIVE_THUMBNAILS_FOLDER_ID`)
- `Captions and Metadata/` (`GDRIVE_METADATA_FOLDER_ID`)

---

## 3. Step-by-Step Deployment Guide

### Step 1: Configure Environment
```bash
cp .env.example .env
# Edit .env with your OpenAI, Runway, ElevenLabs, Meta, YouTube, and Google Drive IDs
```

### Step 2: Launch the Stack (n8n + Postgres + FFmpeg + Media Server)
```bash
docker compose up -d --build
```
- **n8n Editor**: `http://localhost:5678`
- **Production Dashboard**: `http://localhost:8080/dashboard/`

*(Note: For Instagram Graph API publishing, expose port `8080` over HTTPS using Cloudflare Tunnel or Nginx/Caddy and set `PUBLIC_MEDIA_BASE_URL` in `.env`.)*

### Step 3: Create n8n Credentials
In n8n (`Settings -> Credentials`):
1. Create **Postgres** credential named `Horror Studio Postgres` pointing to host `postgres`, db `horror_studio`.
2. Create **Google Drive OAuth2** credential named `Google Drive Horror Studio`.
3. Create **YouTube OAuth2** credential named `YouTube Horror Channel`.

### Step 4: Import & Activate Workflows
Import the JSON files from `workflows/` in order:
1. `00_error_monitor_subworkflow.json` (Activate first)
2. `01_horror_story_generator.json`
3. `02_ai_movie_production.json`
4. `03_horror_shorts_generator.json`
5. `04_instagram_reels_generator.json`
6. `05_social_media_publishing.json` (Activate so Dashboard & Approval webhooks are live)

### Step 5: Run Your First Production
1. Open **01 - Horror Story Generator** and click **Execute Workflow** (or wait for the 2-day schedule).
2. Workflows 02, 03, and 04 will automatically pick up the project through `script_approved -> movie_ready -> shorts_ready -> awaiting_approval`.
3. Open `http://localhost:8080/dashboard/` to review the generated movie, Short, and Reel, then click **Approve & Publish** (or **Reject** with notes).

---

## 4. Key Files
- [docker-compose.yml](file:///c:/Users/Srujan/Desktop/Horror/docker-compose.yml) & [Dockerfile.n8n](file:///c:/Users/Srujan/Desktop/Horror/Dockerfile.n8n)
- [database/schema.sql](file:///c:/Users/Srujan/Desktop/Horror/database/schema.sql)
- [prompts/system_prompts.md](file:///c:/Users/Srujan/Desktop/Horror/prompts/system_prompts.md)
- [scripts/ffmpeg/assemble_movie.sh](file:///c:/Users/Srujan/Desktop/Horror/scripts/ffmpeg/assemble_movie.sh), [assemble_short.sh](file:///c:/Users/Srujan/Desktop/Horror/scripts/ffmpeg/assemble_short.sh), [assemble_reel.sh](file:///c:/Users/Srujan/Desktop/Horror/scripts/ffmpeg/assemble_reel.sh)
- [docs/NODE_BY_NODE_GUIDE.md](file:///c:/Users/Srujan/Desktop/Horror/docs/NODE_BY_NODE_GUIDE.md)
- [docs/API_COST_ESTIMATE.md](file:///c:/Users/Srujan/Desktop/Horror/docs/API_COST_ESTIMATE.md)
