-- Messaging extras: per-user chat prefs (pin/archive), disappearing messages,
-- scheduled messages, forwarded flag and user/message reports.
-- Idempotent: safe to run more than once.

-- 1. Per-user conversation preferences -------------------------------------
create table if not exists public.prism_chat_prefs (
  chat_id uuid not null references public.prism_chats(id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  pinned boolean not null default false,
  archived boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (chat_id, user_id)
);
alter table public.prism_chat_prefs enable row level security;
grant select, insert, update on table public.prism_chat_prefs to authenticated;

drop policy if exists "Users read own chat prefs" on public.prism_chat_prefs;
create policy "Users read own chat prefs" on public.prism_chat_prefs
  for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "Users create own chat prefs" on public.prism_chat_prefs;
create policy "Users create own chat prefs" on public.prism_chat_prefs
  for insert to authenticated
  with check (user_id = (select auth.uid()) and prism_private.is_member(chat_id));
drop policy if exists "Users update own chat prefs" on public.prism_chat_prefs;
create policy "Users update own chat prefs" on public.prism_chat_prefs
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and prism_private.is_member(chat_id));

-- 2. Disappearing messages ---------------------------------------------------
alter table public.prism_chats
  add column if not exists disappear_after integer
  check (disappear_after is null or disappear_after between 60 and 31536000);
alter table public.prism_messages add column if not exists expires_at timestamptz;
alter table public.prism_messages add column if not exists forwarded boolean not null default false;
create index if not exists prism_messages_expires_idx
  on public.prism_messages (expires_at) where expires_at is not null;

create or replace function prism_private.set_message_expiry() returns trigger
language plpgsql security definer set search_path = '' as $$
declare s integer;
begin
  select c.disappear_after into s from public.prism_chats c where c.id = new.chat_id;
  new.expires_at := case when s is null then null else now() + make_interval(secs => s) end;
  return new;
end $$;
drop trigger if exists prism_messages_set_expiry on public.prism_messages;
create trigger prism_messages_set_expiry before insert on public.prism_messages
  for each row execute function prism_private.set_message_expiry();

-- Expired messages are no longer readable (also applies to Realtime events).
drop policy if exists "Members read chat messages" on public.prism_messages;
create policy "Members read chat messages" on public.prism_messages
  for select to authenticated
  using (prism_private.is_member(chat_id) and (expires_at is null or expires_at > now()));

create or replace function public.prism_set_disappearing(target_chat uuid, seconds integer)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not prism_private.is_member(target_chat) then raise exception 'Not a member of this chat'; end if;
  if exists (select 1 from public.prism_chats c where c.id = target_chat and c.kind = 'group')
     and not prism_private.is_admin(target_chat) then
    raise exception 'Only admins can change disappearing messages';
  end if;
  if seconds is not null and seconds not between 60 and 31536000 then
    raise exception 'Invalid duration';
  end if;
  update public.prism_chats set disappear_after = seconds where id = target_chat;
end $$;

-- Physically removes expired messages from chats the caller belongs to.
create or replace function public.prism_purge_expired() returns integer
language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  delete from public.prism_messages m
  where m.expires_at is not null and m.expires_at <= now()
    and prism_private.is_member(m.chat_id);
  get diagnostics n = row_count;
  return n;
end $$;

-- 3. Scheduled messages ------------------------------------------------------
create table if not exists public.prism_scheduled_messages (
  id uuid primary key default gen_random_uuid(),
  chat_id uuid not null references public.prism_chats(id) on delete cascade,
  sender_id uuid not null default auth.uid() references public.prism_profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 5000),
  send_at timestamptz not null,
  sent_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists prism_scheduled_due_idx
  on public.prism_scheduled_messages (sender_id, send_at) where sent_at is null;
alter table public.prism_scheduled_messages enable row level security;
grant select, insert, delete on table public.prism_scheduled_messages to authenticated;

drop policy if exists "Senders read own scheduled" on public.prism_scheduled_messages;
create policy "Senders read own scheduled" on public.prism_scheduled_messages
  for select to authenticated using (sender_id = (select auth.uid()));
drop policy if exists "Senders schedule messages" on public.prism_scheduled_messages;
create policy "Senders schedule messages" on public.prism_scheduled_messages
  for insert to authenticated
  with check (sender_id = (select auth.uid()) and prism_private.is_member(chat_id) and send_at > now());
drop policy if exists "Senders cancel own scheduled" on public.prism_scheduled_messages;
create policy "Senders cancel own scheduled" on public.prism_scheduled_messages
  for delete to authenticated using (sender_id = (select auth.uid()) and sent_at is null);

-- Sends the caller's due messages, re-checking membership, blocks and admin-only rules.
create or replace function public.prism_dispatch_scheduled() returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n integer := 0;
begin
  for r in
    select * from public.prism_scheduled_messages
    where sender_id = (select auth.uid()) and sent_at is null and send_at <= now()
    order by send_at limit 50 for update skip locked
  loop
    if prism_private.is_member(r.chat_id)
       and not prism_private.is_blocked_in_dm(r.chat_id)
       and (not exists (select 1 from public.prism_chats c where c.id = r.chat_id and c.only_admins_can_send)
            or prism_private.is_admin(r.chat_id)) then
      insert into public.prism_messages (chat_id, sender_id, body) values (r.chat_id, r.sender_id, r.body);
      n := n + 1;
    end if;
    update public.prism_scheduled_messages set sent_at = now() where id = r.id;
  end loop;
  return n;
end $$;

-- 4. Reports -------------------------------------------------------------------
create table if not exists public.prism_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid() references public.prism_profiles(id) on delete cascade,
  reported_user_id uuid references public.prism_profiles(id) on delete cascade,
  message_id uuid references public.prism_messages(id) on delete set null,
  chat_id uuid references public.prism_chats(id) on delete set null,
  message_body text,
  reason text not null check (reason in ('spam','harassment','inappropriate','impersonation','other')),
  details text not null default '' check (char_length(details) <= 500),
  status text not null default 'open' check (status in ('open','reviewed','dismissed')),
  created_at timestamptz not null default now(),
  check (reported_user_id is not null or message_id is not null)
);
alter table public.prism_reports enable row level security;
grant select, insert on table public.prism_reports to authenticated;

-- Fills the evidence snapshot server-side so it cannot be forged, and checks the reporter can see the message.
create or replace function prism_private.prepare_report() returns trigger
language plpgsql security definer set search_path = '' as $$
declare m record;
begin
  if new.message_id is not null then
    select chat_id, sender_id, body into m from public.prism_messages where id = new.message_id;
    if not found or not prism_private.is_member(m.chat_id) then
      raise exception 'Message not found';
    end if;
    new.chat_id := m.chat_id;
    new.message_body := left(m.body, 1000);
    new.reported_user_id := coalesce(new.reported_user_id, m.sender_id);
  end if;
  if new.reported_user_id = new.reporter_id then raise exception 'You cannot report yourself'; end if;
  return new;
end $$;
drop trigger if exists prism_reports_prepare on public.prism_reports;
create trigger prism_reports_prepare before insert on public.prism_reports
  for each row execute function prism_private.prepare_report();

drop policy if exists "Users file reports" on public.prism_reports;
create policy "Users file reports" on public.prism_reports
  for insert to authenticated with check (reporter_id = (select auth.uid()) and status = 'open');
drop policy if exists "Users read own reports" on public.prism_reports;
create policy "Users read own reports" on public.prism_reports
  for select to authenticated using (reporter_id = (select auth.uid()));

-- 5. Function permissions --------------------------------------------------------
revoke all on function public.prism_set_disappearing(uuid, integer),
  public.prism_purge_expired(), public.prism_dispatch_scheduled() from public, anon;
grant execute on function public.prism_set_disappearing(uuid, integer),
  public.prism_purge_expired(), public.prism_dispatch_scheduled() to authenticated;
revoke all on function prism_private.set_message_expiry(), prism_private.prepare_report() from public, anon, authenticated;
