# Prism Chat

A real-time social messaging app built with React, TypeScript, Vite and Supabase.

## Run locally
1. Clone the repository and run `npm ci`.
2. Run `npm run dev`.
3. The app is already pointed at the dedicated Prism schema on the connected Supabase project. You can override the public browser configuration with `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` in `.env.local` if you want to use another Supabase project.

## Supabase setup
- Apply every SQL file in `supabase/migrations` in filename order to the target Supabase project before deploying. The latest social-layer migration creates the feed, follows, blocks, comments, saves, interests and persistent notification tables. Existing migrations are written to be rerunnable where practical; review your project's migration history before manually reapplying SQL.
- The app uses isolated `prism_*` tables; existing app tables are not reused. Profile/story/social media uses `prism-media` (50 MB maximum; common image, audio and video MIME types), while chat attachments use the private `prism-chat-media` bucket with membership-based Storage RLS and signed URLs.
- Email/password auth is implemented with Supabase Auth.
- To enable Google sign-in, configure Google as an Auth provider in Supabase Dashboard → Authentication → Sign In / Providers. Add your Google OAuth Client ID and Client Secret, then add the local and deployed app URLs to the Auth URL Configuration redirect allow-list.
- The browser uses a Supabase publishable key only. Never put a service-role or secret key in frontend code.

## Included
- Email/password sign-up and login, Google OAuth entry point, unique @username onboarding, profile photo and bio
- Search registered profiles by @username and open real one-to-one DMs
- Realtime message sync, typing broadcasts, delivery/read receipts, reply quotes, image uploads, recorded voice notes and reactions
- Stories with 24-hour expiry, views and story replies
- Social feed with posts, image/video uploads, follows, likes, comments, saves and topic-based feed ranking
- Persistent per-account message notifications, created server-side so offline recipients can see them after signing in
- Group creation, member management, Admin roles and admin-only posting toggle
- Online/last-seen updates, responsive mobile layout, animated dark liquid-glass interface and optional UI sounds

## Build
`npm run build` runs TypeScript validation and creates the Vite production bundle.


## Voice and video calling
- Calls use browser WebRTC for media and Supabase Realtime Broadcast for call signaling.
- The app includes Google STUN servers for direct peer-to-peer connections. For reliable calls across mobile carriers, restrictive Wi-Fi and symmetric NAT, configure a TURN relay as well.
- Set `VITE_TURN_URLS`, `VITE_TURN_USERNAME` and `VITE_TURN_CREDENTIAL` in Vercel → Project → Settings → Environment Variables (Production), then redeploy. `VITE_TURN_URLS` accepts a comma-separated list of TURN/TURNS URLs.
- A free Metered Open Relay account currently advertises 20 GB of TURN relay usage per month; create your own credentials and keep them out of source control. See [Metered Open Relay](https://www.metered.ca/tools/openrelay/).
- Calls require HTTPS, microphone/camera permission, an active internet connection, and both users online. A production call test must use two separate signed-in accounts on different devices or networks.

## WebRTC calls

Prism uses Supabase Realtime for call signaling and browser WebRTC for media. STUN servers are used as a connectivity fallback. For reliable connectivity across mobile networks and restrictive NATs, configure a TURN provider that supports the coturn REST API (time-limited HMAC-SHA1 credentials).

The authenticated `prism-turn-credentials` Supabase Edge Function issues per-user, short-lived credentials. Configure these **Supabase Edge Function secrets** in Project Settings → Edge Functions → Secrets (or with the Supabase CLI):

- `TURN_URLS`: comma-separated TURN/TURNS URLs (for example `turn:turn.example.com:3478?transport=udp,turns:turn.example.com:443?transport=tcp`).
- `TURN_SHARED_SECRET`: the TURN provider's shared secret used for REST API credential generation.
- `TURN_CREDENTIAL_TTL_SECONDS` (optional): lifetime from 60 to 1800 seconds; defaults to 600.

Never add the shared secret or static TURN credentials to `.env`, `VITE_*` variables, source control, or the browser bundle. The edge function requires a valid Supabase user JWT. Without provider secrets, calls fall back to STUN and may fail on networks that require TURN relay connectivity.

