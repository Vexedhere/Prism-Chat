-- Persistent per-user message notifications.
create table if not exists public.prism_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  chat_id uuid not null references public.prism_chats(id) on delete cascade,
  message_id uuid not null references public.prism_messages(id) on delete cascade,
  title text not null default '',
  body text not null default '',
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique (user_id, message_id)
);
create index if not exists prism_notifications_user_created_idx
  on public.prism_notifications(user_id, created_at desc);
alter table public.prism_notifications enable row level security;
grant select, insert, update, delete on public.prism_notifications to authenticated;
drop policy if exists "Users read own notifications" on public.prism_notifications;
create policy "Users read own notifications" on public.prism_notifications
  for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "Users create own notifications" on public.prism_notifications;
create policy "Users create own notifications" on public.prism_notifications
  for insert to authenticated
  with check (user_id = (select auth.uid()) and prism_private.is_member(chat_id));
drop policy if exists "Users update own notifications" on public.prism_notifications;
create policy "Users update own notifications" on public.prism_notifications
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
drop policy if exists "Users delete own notifications" on public.prism_notifications;
create policy "Users delete own notifications" on public.prism_notifications
  for delete to authenticated using (user_id = (select auth.uid()));
