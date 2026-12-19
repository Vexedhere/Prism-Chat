# Prism-Chat update notes

## Changes made

- Added the missing `prism_account_settings` table and owner-only RLS policies. The previous profile-security migration altered this table without creating it in the supplied migration set.
- Added the social database schema used by `SocialFeed.tsx`: posts, follows, blocks, close friends, likes, saves, comments, feed interactions and topic interests.
- Added owner/audience RLS policies and indexes for the social tables. Public posts are available to signed-in users; follower-only posts require an accepted follow; private posts are author-only. Blocks hide posts in both directions.
- Added persistent `prism_notifications` records and a database trigger that creates a notification for each other member when a chat message is inserted. The UI now loads and marks notifications read in Supabase, while retaining local storage as a fallback/cache.
- Allowed common video MIME types in the `prism-media` bucket and aligned social upload validation with the bucket's 50 MB limit.
- Updated README setup and feature notes.

## Validation

- TypeScript/TSX transpile syntax checks passed for `App.tsx`, `SocialFeed.tsx`, `main.tsx` and `lib/supabase.ts`.
- A static source-to-migration check found definitions for all 24 tables referenced by the frontend.
- A full `npm run build` could not be completed: `npm ci` timed out in this environment, leaving the dependency installation incomplete. The global TypeScript build therefore reported missing type packages. This is an environment limitation, not a successful build result.
- SQL migrations were reviewed but could not be executed against the connected Supabase project from this ZIP-only workspace.

## Before production

1. Review the target Supabase migration history.
2. Apply any unapplied migrations in filename order, especially `20261218120000_prism_profiles_security.sql` and `20261219100000_prism_social_schema.sql`.
3. Run `npm ci` and `npm run build` in a normal network-enabled environment.
4. Test messaging and social actions with at least two separate accounts. Test voice/video calls on two devices and different networks with TURN configured.

The ZIP contains source and migrations only. No live Supabase database was modified, and no Vercel deployment was made.
