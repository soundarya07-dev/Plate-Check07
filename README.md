# Plate Check

Snap a meal photo → calories, macros, vitamins & minerals, what's missing, what to add next meal, and activity suggestions.

## Setup
1. **Backend (Cloudflare Worker, free tier)**
   - Get an API key at console.anthropic.com.
   - `npm i -g wrangler && wrangler login`
   - `wrangler secret put ANTHROPIC_API_KEY` (paste key)
   - `wrangler deploy` → note the URL, e.g. `https://plate-check.<you>.workers.dev`
   - Optional: `wrangler secret put ALLOWED_ORIGIN` = your Pages URL, so only your site can use it.
2. **Frontend (GitHub Pages)**
   - In `app.html`, set `API_URL` (near the top of the script) to the Worker URL and commit.
   - Repo → Settings → Pages → Source: `main` branch, root → Save.

Estimates are typically ±20%. Not medical advice.
