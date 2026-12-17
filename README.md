# Prism Chat

A real-time social messaging app built with React, TypeScript, Vite and Supabase.

## Run locally
1. Clone the repository and run `npm ci`.
2. Run `npm run dev`.
3. The app is already pointed at the dedicated Prism schema on the connected Supabase project. You can override the public browser configuration with `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` in `.env.local` if you want to use another Supabase project.

## Supabase setup
- The database migrations in `supabase/migrations` correspond to the migrations already applied to the connected Supabase project.
- The app uses isolated `prism_*` tables; existing app tables are not reused. Profile/story media uses `prism-media`, while chat attachments use the private `prism-chat-media` bucket with membership-based Storage RLS and signed URLs.
- Email/password auth is implemented with Supabase Auth.
- To enable Google sign-in, configure Google as an Auth provider in Supabase Dashboard → Authentication → Sign In / Providers. Add your Google OAuth Client ID and Client Secret, then add the local and deployed app URLs to the Auth URL Configuration redirect allow-list.
- The browser uses a Supabase publishable key only. Never put a service-role or secret key in frontend code.

## Included
- Email/password sign-up and login, Google OAuth entry point, unique @username onboarding, profile photo and bio
- Search registered profiles by @username and open real one-to-one DMs
- Realtime message sync, typing broadcasts, delivery/read receipts, reply quotes, image uploads, recorded voice notes and reactions
- Stories with 24-hour expiry, views and story replies
- Group creation, member management, Admin roles and admin-only posting toggle
- Online/last-seen updates, responsive mobile layout, animated dark liquid-glass interface and optional UI sounds

## Build
`npm run build` runs TypeScript validation and creates the Vite production bundle.
