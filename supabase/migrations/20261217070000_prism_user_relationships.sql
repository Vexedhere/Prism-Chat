create table if not exists public.prism_user_relations (
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references public.prism_profiles(id) on delete cascade,
 target_id uuid not null references public.prism_profiles(id) on delete cascade,
 relation_type text not null check(relation_type in ('follow','close_friend','restricted','blocked')),
 created_at timestamptz not null default now(),
 constraint prism_user_relations_not_self check(owner_id<>target_id),
 constraint prism_user_relations_unique unique(owner_id,target_id,relation_type)
);
create index if not exists prism_user_relations_target_idx on public.prism_user_relations(target_id,relation_type);
alter table public.prism_user_relations enable row level security;
create policy "Users read their own Prism relationships" on public.prism_user_relations for select to authenticated using(owner_id=(select auth.uid()));
create policy "Users create their own Prism relationships" on public.prism_user_relations for insert to authenticated with check(owner_id=(select auth.uid()) and target_id<>(select auth.uid()));
create policy "Users remove their own Prism relationships" on public.prism_user_relations for delete to authenticated using(owner_id=(select auth.uid()));
grant select,insert,delete on public.prism_user_relations to authenticated;
create or replace function prism_private.is_blocked_in_dm(target_chat uuid) returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from public.prism_chat_members me join public.prism_chat_members other_member on other_member.chat_id=me.chat_id and other_member.user_id<>me.user_id join public.prism_user_relations r on r.relation_type='blocked' and ((r.owner_id=me.user_id and r.target_id=other_member.user_id) or (r.owner_id=other_member.user_id and r.target_id=me.user_id)) join public.prism_chats c on c.id=me.chat_id and c.kind='dm' where me.chat_id=target_chat and me.user_id=(select auth.uid())) $$;
revoke all on function prism_private.is_blocked_in_dm(uuid) from public,anon;
grant execute on function prism_private.is_blocked_in_dm(uuid) to authenticated;
drop policy if exists "Members send messages" on public.prism_messages;
create policy "Members send messages" on public.prism_messages for insert to authenticated with check(sender_id=(select auth.uid()) and prism_private.is_member(chat_id) and not prism_private.is_blocked_in_dm(chat_id) and (not exists(select 1 from public.prism_chats c where c.id=chat_id and c.only_admins_can_send) or prism_private.is_admin(chat_id)));
