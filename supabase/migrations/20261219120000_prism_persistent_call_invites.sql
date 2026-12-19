-- Durable incoming call invitations. Broadcast remains the low-latency
-- transport for SDP answers and ICE; this table guarantees the ring alert
-- survives a short-lived or reconnecting inbox subscription.
create table if not exists public.prism_call_invites (
  id uuid primary key default gen_random_uuid(),
  chat_id uuid not null references public.prism_chats(id) on delete cascade,
  from_user uuid not null references auth.users(id) on delete cascade,
  to_user uuid not null references auth.users(id) on delete cascade,
  video boolean not null default false,
  offer jsonb not null,
  status text not null default 'ringing'
    check (status in ('ringing','accepted','declined','ended','missed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (from_user <> to_user)
);
create index if not exists prism_call_invites_recipient_created_idx
  on public.prism_call_invites(to_user, created_at desc)
  where status = 'ringing';
alter table public.prism_call_invites enable row level security;
grant select, insert, update on public.prism_call_invites to authenticated;
drop policy if exists "Call participants read invitations" on public.prism_call_invites;
create policy "Call participants read invitations" on public.prism_call_invites
  for select to authenticated
  using ((select auth.uid()) = from_user or (select auth.uid()) = to_user);
drop policy if exists "Chat members create call invitations" on public.prism_call_invites;
create policy "Chat members create call invitations" on public.prism_call_invites
  for insert to authenticated
  with check (
    from_user = (select auth.uid())
    and exists (
      select 1 from public.prism_chat_members a
      join public.prism_chat_members b on b.chat_id = a.chat_id
      where a.chat_id = prism_call_invites.chat_id
        and a.user_id = (select auth.uid())
        and b.user_id = prism_call_invites.to_user
    )
    and exists (
      select 1 from public.prism_chats c
      where c.id = prism_call_invites.chat_id and c.kind = 'dm'
    )
  );
drop policy if exists "Call participants update invitations" on public.prism_call_invites;
create policy "Call participants update invitations" on public.prism_call_invites
  for update to authenticated
  using ((select auth.uid()) = from_user or (select auth.uid()) = to_user)
  with check ((select auth.uid()) = from_user or (select auth.uid()) = to_user);
do $$ begin
  alter publication supabase_realtime add table public.prism_call_invites;
exception when duplicate_object then null; when undefined_object then null;
end $$;

-- Refresh PostgREST so the app can see the newly created table immediately.
notify pgrst, 'reload schema';
