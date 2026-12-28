-- =============================================================================
-- AI Horror Entertainment Studio - PostgreSQL Schema
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. Projects (One per Horror Movie production)
CREATE TABLE IF NOT EXISTS projects (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    project_code VARCHAR(32) UNIQUE NOT NULL, -- e.g. HOR-20261228-A1B2
    title VARCHAR(255) NOT NULL,
    genre VARCHAR(100) NOT NULL,
    logline TEXT NOT NULL,
    target_duration_minutes INT DEFAULT 8,
    status VARCHAR(50) NOT NULL DEFAULT 'story_generated',
    -- Status lifecycle:
    -- story_generated -> script_approved -> producing_assets -> assembling_movie
    -- -> movie_ready -> shorts_ready -> reels_ready -> awaiting_approval
    -- -> approved -> published | rejected | failed
    rejection_notes TEXT,
    gdrive_folder_id VARCHAR(128),
    final_movie_path TEXT,
    final_movie_gdrive_id VARCHAR(128),
    thumbnail_path TEXT,
    thumbnail_gdrive_id VARCHAR(128),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Stories & Full Scripts
CREATE TABLE IF NOT EXISTS stories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    synopsis TEXT NOT NULL,
    twist_summary TEXT NOT NULL,
    ending_summary TEXT NOT NULL,
    full_script_json JSONB NOT NULL,
    youtube_metadata JSONB, -- title, description, tags, hashtags
    gdrive_story_file_id VARCHAR(128),
    gdrive_script_file_id VARCHAR(128),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Characters (Visual consistency bible)
CREATE TABLE IF NOT EXISTS characters (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name VARCHAR(120) NOT NULL,
    role VARCHAR(60) NOT NULL, -- protagonist, antagonist, victim, entity, narrator
    voice_gender VARCHAR(20) DEFAULT 'neutral',
    elevenlabs_voice_id VARCHAR(64),
    appearance_prompt TEXT NOT NULL,
    wardrobe_details TEXT,
    reference_image_path TEXT,
    reference_image_gdrive_id VARCHAR(128),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. Scenes (Broken down for image + video + audio generation)
CREATE TABLE IF NOT EXISTS scenes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    scene_number INT NOT NULL,
    act_number INT NOT NULL DEFAULT 1,
    location VARCHAR(255) NOT NULL,
    mood VARCHAR(100) NOT NULL,
    duration_seconds INT NOT NULL DEFAULT 10,
    is_highlight_for_short BOOLEAN DEFAULT FALSE,
    is_highlight_for_reel BOOLEAN DEFAULT FALSE,
    suspense_score INT DEFAULT 5,
    image_prompt TEXT NOT NULL,
    video_motion_prompt TEXT NOT NULL,
    narration_text TEXT,
    dialogue_json JSONB DEFAULT '[]'::jsonb, -- [{speaker, line, emotion}]
    sfx_prompt TEXT,
    ambience_mood VARCHAR(100),
    -- Asset paths & async tracking
    image_path TEXT,
    image_gdrive_id VARCHAR(128),
    runway_task_id VARCHAR(128),
    video_status VARCHAR(40) DEFAULT 'pending', -- pending | submitted | succeeded | failed
    video_path TEXT,
    video_gdrive_id VARCHAR(128),
    audio_path TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (project_id, scene_number)
);

-- 5. Derived Short-Form Deliverables (Shorts & Instagram Reels)
CREATE TABLE IF NOT EXISTS short_videos (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    format_type VARCHAR(30) NOT NULL, -- 'youtube_short' | 'instagram_reel'
    title VARCHAR(255) NOT NULL,
    hook_text TEXT NOT NULL,
    caption TEXT NOT NULL,
    hashtags TEXT[] DEFAULT '{}',
    cta_text TEXT,
    script_json JSONB,
    duration_seconds INT,
    video_path TEXT,
    public_video_url TEXT, -- Public HTTPS URL required by Instagram Graph API
    gdrive_file_id VARCHAR(128),
    status VARCHAR(40) NOT NULL DEFAULT 'pending', -- pending | generating | ready | approved | rejected | published | failed
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 6. Human Approval Queue
CREATE TABLE IF NOT EXISTS approvals (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    asset_type VARCHAR(30) NOT NULL, -- 'full_movie' | 'youtube_short' | 'instagram_reel'
    asset_ref_id UUID, -- NULL for full_movie, or short_videos.id
    preview_url TEXT,
    metadata_snapshot JSONB NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'pending', -- pending | approved | rejected
    reviewer_notes TEXT,
    approval_token VARCHAR(64) UNIQUE NOT NULL,
    decided_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 7. Social Media Publishing Log (Duplicate Prevention via UNIQUE constraint)
CREATE TABLE IF NOT EXISTS publish_jobs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    content_type VARCHAR(30) NOT NULL, -- 'full_movie' | 'youtube_short' | 'instagram_reel'
    platform VARCHAR(30) NOT NULL, -- 'youtube' | 'facebook' | 'instagram'
    platform_post_id VARCHAR(128),
    platform_url TEXT,
    status VARCHAR(30) NOT NULL DEFAULT 'pending', -- pending | uploading | published | failed | skipped
    error_message TEXT,
    published_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (project_id, content_type, platform)
);

-- 8. API Usage & Cost Monitoring
CREATE TABLE IF NOT EXISTS api_usage_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    project_id UUID REFERENCES projects(id) ON DELETE SET NULL,
    workflow_name VARCHAR(120) NOT NULL,
    provider VARCHAR(50) NOT NULL, -- 'openai' | 'runway' | 'elevenlabs'
    operation VARCHAR(80) NOT NULL, -- 'gpt-4o' | 'gpt-image-1' | 'gen4_turbo' | 'tts'
    units_consumed NUMERIC(12, 4) NOT NULL DEFAULT 0, -- tokens, images, seconds, characters
    estimated_cost_usd NUMERIC(10, 4) NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 9. Workflow Error Logs
CREATE TABLE IF NOT EXISTS execution_errors (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    workflow_id VARCHAR(64),
    workflow_name VARCHAR(120),
    execution_id VARCHAR(64),
    failed_node VARCHAR(120),
    error_message TEXT NOT NULL,
    stack_trace TEXT,
    resolved BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 10. Dashboard Summary View
CREATE OR REPLACE VIEW v_dashboard_metrics AS
SELECT
    (SELECT COUNT(*) FROM stories) AS total_stories_generated,
    (SELECT COUNT(*) FROM projects WHERE status IN ('producing_assets', 'assembling_movie')) AS movies_in_production,
    (SELECT COUNT(*) FROM projects WHERE status IN ('movie_ready', 'shorts_ready', 'reels_ready', 'awaiting_approval', 'approved', 'published')) AS completed_movies,
    (SELECT COUNT(*) FROM short_videos WHERE format_type = 'youtube_short') AS shorts_generated,
    (SELECT COUNT(*) FROM short_videos WHERE format_type = 'instagram_reel') AS reels_generated,
    (SELECT COUNT(*) FROM approvals WHERE status = 'pending') AS videos_awaiting_approval,
    (SELECT COUNT(*) FROM publish_jobs WHERE status = 'published') AS published_videos,
    (SELECT COUNT(*) FROM execution_errors WHERE resolved = FALSE) AS failed_workflow_executions,
    (SELECT COALESCE(SUM(estimated_cost_usd), 0) FROM api_usage_logs) AS total_api_cost_usd;
