# Prism Chat

A real-time social messaging app built with React, TypeScript, Vite and Supabase.

## Setup
1. Copy `.env.example` to `.env.local`.
2. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` to your Supabase project URL and publishable key. Never use a service-role or secret key in the browser.
3. Run `npm install` and `npm run dev`.
4. In Supabase Auth settings, enable Google OAuth and configure the Google client credentials. Add your local and deployed app URLs to the redirect URL allow-list.
5. Run the database migration in `supabase/migrations/20261217000000_prism_chat_core.sql` (already applied to the connected Supabase project).
6. In Supabase Storage, the migration creates the public `prism-media` bucket with per-user upload paths.

## Features
- Supabase email/password and Google OAuth authentication
- Unique @username onboarding and searchable profiles
- Real-time DMs and groups, presence, typing broadcasts, receipts and reactions
- Stories with 24-hour expiry, views and story replies
- Group admin controls and media uploads
- Responsive glassmorphism UI

Google OAuth must also be enabled in the Supabase dashboard. Browser keys are publishable/anon keys only.