-- Prism social layer: schema used by SocialFeed.tsx.
-- Idempotent migration; does not modify existing user or chat records.

create table if not exists public.prism_posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.prism_profiles(id) on delete cascade,
  caption text not null default '' check (char_length(caption) <= 2200),
  media_url text,
  media_type text not null default 'text' check (media_type in ('text','image','video')),
  topics text[] not null default '{}',
  visibility text not null default 'public' check (visibility in ('public','followers','private')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (caption <> '' or media_url is not null)
);
create index if not exists prism_posts_created_idx on public.prism_posts(created_at desc);
create index if not exists prism_posts_author_created_idx on public.prism_posts(author_id, created_at desc);
create index if not exists prism_posts_topics_idx on public.prism_posts using gin(topics);

create table if not exists public.prism_follows (
  follower_id uuid not null references public.prism_profiles(id) on delete cascade,
  followed_id uuid not null references public.prism_profiles(id) on delete cascade,
  status text not null default 'accepted' check (status in ('pending','accepted')),
  created_at timestamptz not null default now(),
  primary key (follower_id, followed_id),
  check (follower_id <> followed_id)
);
create index if not exists prism_follows_followed_idx on public.prism_follows(followed_id, status);

create table if not exists public.prism_blocks (
  blocker_id uuid not null references public.prism_profiles(id) on delete cascade,
  blocked_id uuid not null references public.prism_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create table if not exists public.prism_close_friends (
  owner_id uuid not null references public.prism_profiles(id) on delete cascade,
  friend_id uuid not null references public.prism_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (owner_id, friend_id),
  check (owner_id <> friend_id)
);

create table if not exists public.prism_post_likes (
  post_id uuid not null references public.prism_posts(id) on delete cascade,
  user_id uuid not null references public.prism_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
create index if not exists prism_post_likes_post_idx on public.prism_post_likes(post_id);

create table if not exists public.prism_post_saves (
  post_id uuid not null references public.prism_posts(id) on delete cascade,
  user_id uuid not null references public.prism_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create table if not exists public.prism_post_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.prism_posts(id) on delete cascade,
  user_id uuid not null references public.prism_profiles(id) on delete cascade,
  body text not null check (char_length(trim(body)) between 1 and 1000),
  created_at timestamptz not null default now()
);
create index if not exists prism_post_comments_post_idx on public.prism_post_comments(post_id, created_at);

create table if not exists public.prism_post_interactions (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.prism_posts(id) on delete cascade,
  user_id uuid not null references public.prism_profiles(id) on delete cascade,
  interaction text not null check (interaction in ('like','save','watch','skip','not_interested','comment','share')),
  created_at timestamptz not null default now()
);
create index if not exists prism_post_interactions_user_idx on public.prism_post_interactions(user_id, created_at desc);

create table if not exists public.prism_user_interests (
  user_id uuid not null references public.prism_profiles(id) on delete cascade,
  topic text not null check (char_length(topic) between 1 and 40),
  weight integer not null default 1 check (weight between 1 and 10),
  updated_at timestamptz not null default now(),
  primary key (user_id, topic)
);

-- Every social table is protected by RLS. Public posts are readable by signed-in
-- users; follower-only posts require an accepted follow; private posts are author-only.
alter table public.prism_posts enable row level security;
alter table public.prism_follows enable row level security;
alter table public.prism_blocks enable row level security;
alter table public.prism_close_friends enable row level security;
alter table public.prism_post_likes enable row level security;
alter table public.prism_post_saves enable row level security;
alter table public.prism_post_comments enable row level security;
alter table public.prism_post_interactions enable row level security;
alter table public.prism_user_interests enable row level security;

grant select, insert, update, delete on public.prism_posts to authenticated;
grant select, insert, delete on public.prism_follows, public.prism_blocks, public.prism_close_friends to authenticated;
grant select, insert, delete on public.prism_post_likes, public.prism_post_saves to authenticated;
grant select, insert, delete on public.prism_post_comments to authenticated;
grant select, insert, delete on public.prism_post_interactions to authenticated;
grant select, insert, update, delete on public.prism_user_interests to authenticated;

drop policy if exists "Prism posts visible by audience" on public.prism_posts;
create policy "Prism posts visible by audience" on public.prism_posts for select to authenticated using (
  (author_id = (select auth.uid()) or visibility = 'public' or
  (visibility = 'followers' and exists (
    select 1 from public.prism_follows f
    where f.follower_id = (select auth.uid()) and f.followed_id = author_id and f.status = 'accepted'
  ))) and not exists (
    select 1 from public.prism_blocks b
    where (b.blocker_id = (select auth.uid()) and b.blocked_id = author_id)
       or (b.blocker_id = author_id and b.blocked_id = (select auth.uid()))
  )
);
drop policy if exists "Users publish own posts" on public.prism_posts;
create policy "Users publish own posts" on public.prism_posts for insert to authenticated
  with check (author_id = (select auth.uid()));
drop policy if exists "Users edit own posts" on public.prism_posts;
create policy "Users edit own posts" on public.prism_posts for update to authenticated
  using (author_id = (select auth.uid())) with check (author_id = (select auth.uid()));
drop policy if exists "Users delete own posts" on public.prism_posts;
create policy "Users delete own posts" on public.prism_posts for delete to authenticated
  using (author_id = (select auth.uid()));

drop policy if exists "Users read relevant follows" on public.prism_follows;
create policy "Users read relevant follows" on public.prism_follows for select to authenticated
  using (follower_id = (select auth.uid()) or followed_id = (select auth.uid()));
drop policy if exists "Users follow from own account" on public.prism_follows;
create policy "Users follow from own account" on public.prism_follows for insert to authenticated
  with check (follower_id = (select auth.uid()) and follower_id <> followed_id);
drop policy if exists "Users unfollow from own account" on public.prism_follows;
create policy "Users unfollow from own account" on public.prism_follows for delete to authenticated
  using (follower_id = (select auth.uid()));

drop policy if exists "Users read blocks involving them" on public.prism_blocks;
create policy "Users read blocks involving them" on public.prism_blocks for select to authenticated
  using (blocker_id = (select auth.uid()) or blocked_id = (select auth.uid()));
drop policy if exists "Users create own blocks" on public.prism_blocks;
create policy "Users create own blocks" on public.prism_blocks for insert to authenticated
  with check (blocker_id = (select auth.uid()) and blocker_id <> blocked_id);
drop policy if exists "Users remove own blocks" on public.prism_blocks;
create policy "Users remove own blocks" on public.prism_blocks for delete to authenticated
  using (blocker_id = (select auth.uid()));

drop policy if exists "Users manage own close friends" on public.prism_close_friends;
create policy "Users manage own close friends" on public.prism_close_friends for all to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()) and owner_id <> friend_id);

drop policy if exists "Users read likes on visible posts" on public.prism_post_likes;
create policy "Users read likes on visible posts" on public.prism_post_likes for select to authenticated
  using (exists (select 1 from public.prism_posts p where p.id = post_id));
drop policy if exists "Users like visible posts" on public.prism_post_likes;
create policy "Users like visible posts" on public.prism_post_likes for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (select 1 from public.prism_posts p where p.id = post_id));
drop policy if exists "Users remove own likes" on public.prism_post_likes;
create policy "Users remove own likes" on public.prism_post_likes for delete to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Users read own saves" on public.prism_post_saves;
create policy "Users read own saves" on public.prism_post_saves for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "Users save visible posts" on public.prism_post_saves;
create policy "Users save visible posts" on public.prism_post_saves for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (select 1 from public.prism_posts p where p.id = post_id));
drop policy if exists "Users remove own saves" on public.prism_post_saves;
create policy "Users remove own saves" on public.prism_post_saves for delete to authenticated using (user_id = (select auth.uid()));

drop policy if exists "Users read comments on visible posts" on public.prism_post_comments;
create policy "Users read comments on visible posts" on public.prism_post_comments for select to authenticated
  using (exists (select 1 from public.prism_posts p where p.id = post_id));
drop policy if exists "Users comment on visible posts" on public.prism_post_comments;
create policy "Users comment on visible posts" on public.prism_post_comments for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (select 1 from public.prism_posts p where p.id = post_id));
drop policy if exists "Users delete own comments" on public.prism_post_comments;
create policy "Users delete own comments" on public.prism_post_comments for delete to authenticated using (user_id = (select auth.uid()));

drop policy if exists "Users manage own feed interactions" on public.prism_post_interactions;
create policy "Users manage own feed interactions" on public.prism_post_interactions for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()) and exists (select 1 from public.prism_posts p where p.id = post_id));

drop policy if exists "Users manage own interests" on public.prism_user_interests;
create policy "Users manage own interests" on public.prism_user_interests for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Social uploads use the same bucket as the current client. Keep its existing
-- public-read behavior but explicitly allow common video formats and align the
-- limit with the client-side 50 MB validation.
update storage.buckets
set file_size_limit = 52428800,
    allowed_mime_types = array['image/jpeg','image/png','image/webp','image/gif','audio/webm','audio/ogg','audio/mpeg','video/mp4','video/webm','video/quicktime']
where id = 'prism-media';

-- Persistent per-account notifications. Unique message/user pairs prevent
-- duplicate notifications when the same account is open on multiple devices.
create table if not exists public.prism_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.prism_profiles(id) on delete cascade,
  chat_id uuid not null references public.prism_chats(id) on delete cascade,
  message_id uuid not null references public.prism_messages(id) on delete cascade,
  title text not null check (char_length(title) <= 120),
  body text not null default '' check (char_length(body) <= 5000),
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique (user_id, message_id)
);
create index if not exists prism_notifications_user_created_idx
  on public.prism_notifications(user_id, created_at desc);
alter table public.prism_notifications enable row level security;
grant select, insert, update, delete on public.prism_notifications to authenticated;
drop policy if exists "Users read own notifications" on public.prism_notifications;
create policy "Users read own notifications" on public.prism_notifications for select to authenticated
  using (user_id = (select auth.uid()));
drop policy if exists "Users create own notifications for chat messages" on public.prism_notifications;
create policy "Users create own notifications for chat messages" on public.prism_notifications for insert to authenticated
  with check (
    user_id = (select auth.uid()) and exists (
      select 1 from public.prism_messages m
      where m.id = message_id and m.chat_id = chat_id and m.sender_id <> (select auth.uid())
        and prism_private.is_member(m.chat_id)
    )
  );
drop policy if exists "Users update own notifications" on public.prism_notifications;
create policy "Users update own notifications" on public.prism_notifications for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
drop policy if exists "Users delete own notifications" on public.prism_notifications;
create policy "Users delete own notifications" on public.prism_notifications for delete to authenticated
  using (user_id = (select auth.uid()));

-- Create inbox notifications at the database layer so offline recipients still
-- have a notification when they next sign in. The unique constraint makes this
-- safe alongside client-side upserts from already-open sessions.
create or replace function prism_private.create_message_notifications()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.prism_notifications (user_id, chat_id, message_id, title, body)
  select
    cm.user_id,
    new.chat_id,
    new.id,
    coalesce(sender.display_name, chat.title, 'New message'),
    coalesce(new.body, 'Sent an attachment')
  from public.prism_chat_members cm
  left join public.prism_profiles sender on sender.id = new.sender_id
  left join public.prism_chats chat on chat.id = new.chat_id
  where cm.chat_id = new.chat_id and cm.user_id <> new.sender_id
  on conflict (user_id, message_id) do nothing;
  return new;
end;
$$;
revoke all on function prism_private.create_message_notifications() from public, anon, authenticated;
drop trigger if exists prism_messages_create_notifications on public.prism_messages;
create trigger prism_messages_create_notifications
  after insert on public.prism_messages
  for each row execute function prism_private.create_message_notifications();
