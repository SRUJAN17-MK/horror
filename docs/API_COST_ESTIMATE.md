# Estimated API Costs Per Movie Production

The estimates below assume a standard **18-scene (~6–8 minute) Full Horror Movie**, plus **1 Horror Short (4 beats)** and **1 Instagram Promo Reel** derived from the movie.

| Service / Provider | Operation | Units per Production | Unit Rate (Approx.) | Estimated Cost (USD) |
| :--- | :--- | :--- | :--- | :--- |
| **OpenAI (`gpt-4o`)** | Story, Script, Short, Reel JSON | ~12,000 tokens total | \$2.50/1M in, \$10/1M out | **\$0.08** |
| **OpenAI (`gpt-image-1`)** | 18 movie scenes + 1 thumbnail + 4 short beats | 23 images (medium/high) | ~\$0.04 – \$0.08 / image | **\$1.15** |
| **Runway (`gen4_turbo`)** | 18 movie clips (10s) + 4 short clips (10s) | 220 seconds of video | \$0.05 / second (5 credits/s) | **\$11.00** |
| **ElevenLabs (`eleven_multilingual_v2`)** | Narration, dialogue, Short VO, Reel trailer VO | ~5,500 characters | ~\$0.24 / 1,000 chars | **\$1.32** |
| **FFmpeg / Postgres / n8n** | Self-hosted Docker stack | Local compute | \$0.00 | **\$0.00** |
| **YouTube / Meta / Drive APIs** | Publishing & Storage | Standard API quotas | \$0.00 | **\$0.00** |
| **TOTAL PER FULL PRODUCTION** | **1 Movie + 1 Short + 1 Reel** | — | — | **~\$13.55** |

### Cost Optimization Tips
- Use `duration: 5` on Runway for fast-paced montage scenes to cut video generation costs by **50%** (down to ~\$5.50/movie).
- Reuse generated movie scene clips in Workflow 3 (Shorts) instead of generating new 9:16 Runway clips to save an additional **\$2.00** per production.
- Monitor real-time spend per project via the `api_usage_logs` table and `v_dashboard_metrics` view.
