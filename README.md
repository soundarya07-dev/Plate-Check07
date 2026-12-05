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

## Coaches and online accounts (Supabase)

Plate Check can store accounts and data online so clients and coaches can log in from any device.
Until this is set up, the app keeps working with accounts saved on each device only.

1. Create a free project at https://supabase.com.
2. In the project: **SQL Editor → New query**, paste everything from `supabase/schema.sql`, click **Run**.
3. **Project Settings → API**: copy the **Project URL** and the **anon public** key.
4. In `app.html`, near the top of the script, fill in:
   ```js
   const SB_URL='https://YOUR-PROJECT.supabase.co';
   const SB_KEY='YOUR-ANON-PUBLIC-KEY';
   ```
   (The anon key is meant to be public; the database rules in `schema.sql` protect the data.)
5. Optional for testing: **Authentication → Providers → Email** → turn off **Confirm email**, so new sign-ups can log in straight away.
6. **Authentication → URL Configuration** → set **Site URL** to `https://soundarya07-dev.github.io/Plate-Check07/app.html`.

### How it works
- On **Sign up**, people choose **Client** or **Coach**.
- Each coach gets a code (e.g. `COACH-4F2A9`) shown on their dashboard.
- A client enters that code in the **Coach** tab to join.
- The coach sees each client's calories, macros, meals with photos, steps, water, sleep, workout, mood, last 7 days and weight, and can send notes that appear in the client's Coach tab.
- Coaches cannot see a client's AI chat or cycle tracking.
