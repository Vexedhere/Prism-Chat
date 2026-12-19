-- Per-account privacy and notification preferences. This table must exist before
-- the profile-security migration adds the sign-in-alert preference below.
create table if not exists public.prism_account_settings (
  user_id uuid primary key references public.prism_profiles(id) on delete cascade,
  is_private boolean not null default false,
  show_activity boolean not null default true,
  show_read_receipts boolean not null default true,
  allow_message_requests boolean not null default true,
  allow_group_invites boolean not null default true,
  allow_story_replies boolean not null default true,
  push_messages boolean not null default true,
  push_calls boolean not null default true,
  push_stories boolean not null default false,
  new_signin_alerts boolean not null default true,
  updated_at timestamptz not null default now()
);
alter table public.prism_account_settings enable row level security;
grant select, insert, update on public.prism_account_settings to authenticated;
drop policy if exists "Users read own account settings" on public.prism_account_settings;
create policy "Users read own account settings" on public.prism_account_settings for select to authenticated
  using (user_id = (select auth.uid()));
drop policy if exists "Users create own account settings" on public.prism_account_settings;
create policy "Users create own account settings" on public.prism_account_settings for insert to authenticated
  with check (user_id = (select auth.uid()));
drop policy if exists "Users update own account settings" on public.prism_account_settings;
create policy "Users update own account settings" on public.prism_account_settings for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

alter table public.prism_profiles
  add column if not exists presence text not null default 'online',
  add column if not exists status_note text not null default '',
  add column if not exists avatar_gradient integer not null default 0;
alter table public.prism_profiles drop constraint if exists prism_profiles_username_check;
alter table public.prism_profiles add constraint prism_profiles_username_check
  check(username=lower(username) and username ~ '^[a-z0-9._/]{3,24}$');
alter table public.prism_profiles drop constraint if exists prism_profiles_presence_check;
alter table public.prism_profiles add constraint prism_profiles_presence_check
  check(presence in ('online','away','focus','invisible'));
alter table public.prism_profiles drop constraint if exists prism_profiles_status_note_check;
alter table public.prism_profiles add constraint prism_profiles_status_note_check
  check(char_length(status_note)<=40);
alter table public.prism_profiles drop constraint if exists prism_profiles_avatar_gradient_check;
alter table public.prism_profiles add constraint prism_profiles_avatar_gradient_check
  check(avatar_gradient between 0 and 5);
alter table public.prism_profiles drop constraint if exists prism_profiles_bio_check;
alter table public.prism_profiles add constraint prism_profiles_bio_check
  check(char_length(bio)<=140);
alter table public.prism_account_settings
  add column if not exists new_signin_alerts boolean not null default true;
