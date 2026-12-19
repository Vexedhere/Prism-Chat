# Prism Chat

Prism Chat is a real-time messaging and social app built with React 19, TypeScript, Vite and Supabase.

## Project layout

```text
.
├── .github/workflows/ci.yml
├── docs/
│   └── REVIEW_NOTES.md
├── src/
│   ├── App.tsx
│   ├── SocialFeed.tsx
│   ├── main.tsx
│   ├── styles.css
│   └── lib/
│       └── supabase.ts
├── supabase/
│   ├── functions/
│   │   └── prism-turn-credentials/
│   │       └── index.ts
│   └── migrations/
├── .env.example
├── index.html
├── package.json
├── package-lock.json
├── tsconfig*.json
├── vercel.json
└── vite.config.ts
```

## Local development

1. Install Node.js 22 or later.
2. Copy `.env.example` to `.env.local`.
3. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` to your Supabase project URL and publishable/anon key.
4. Run:

```bash
npm ci
npm run dev
```

Production build:

```bash
npm run build
npm run preview
```

## Supabase setup

- Apply the SQL files in `supabase/migrations` in filename order to the target Supabase project. Review migration history before manually applying SQL to a project that already has these migrations.
- The app uses isolated `prism_*` tables. Profile/story/social media uses the `prism-media` bucket; chat attachments use the private `prism-chat-media` bucket.
- Email/password authentication uses Supabase Auth.
- To enable Google sign-in, configure Google under Supabase Dashboard → Authentication → Sign In / Providers, then add local and deployed URLs to the Auth URL Configuration redirect allow-list.
- Only a browser-safe publishable/anon key belongs in `VITE_*` variables. Never expose a service-role key or TURN shared secret in frontend code.

## Features

- Email/password auth, Google OAuth entry point, username onboarding and editable profiles
- Direct and group messaging, realtime updates, typing indicators, receipts, replies, reactions and attachments
- Stories, profile discovery and social feed posts
- Follow, close-friend, block and restricted-account flows
- Browser notifications and account preferences
- WebRTC voice/video calling with Supabase Realtime signaling
- Collaborative whiteboard and responsive light/dark interface

## Voice and video calling

Calls use browser WebRTC for media and Supabase Realtime Broadcast for signaling. STUN is included as a fallback; reliable connections on restrictive networks generally require TURN.

Deploy the authenticated `prism-turn-credentials` Edge Function and configure these **Supabase Edge Function secrets**:

- `TURN_URLS`: comma-separated TURN/TURNS endpoints.
- `TURN_SHARED_SECRET`: provider shared secret used to generate time-limited credentials.
- `TURN_CREDENTIAL_TTL_SECONDS`: optional credential lifetime from 60 to 1800 seconds (default 600).

Do not put TURN shared secrets or static credentials in `.env`, `VITE_*` variables or source control. Calls require HTTPS, browser media permissions and both participants online. Test using two accounts on separate devices or networks.

## CI

GitHub Actions runs `npm ci` and `npm run build` for pushes and pull requests targeting `main`. The workflow does not modify or push generated files.
