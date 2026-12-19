create extension if not exists pgcrypto;
create table public.prism_profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 username text not null unique check(username=lower(username) and username ~ '^[a-z0-9_]{3,24}$'),
 display_name text not null check(char_length(display_name) between 1 and 60),
 bio text not null default '' check(char_length(bio)<=160), avatar_url text,
 is_online boolean not null default false,last_seen_at timestamptz not null default now(),
 created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
create table public.prism_chats (
 id uuid primary key default gen_random_uuid(),kind text not null check(kind in('dm','group')),
 title text,description text not null default '',created_by uuid not null references public.prism_profiles(id) on delete cascade,
 only_admins_can_send boolean not null default false,created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
create table public.prism_chat_members (
 chat_id uuid not null references public.prism_chats(id) on delete cascade,
 user_id uuid not null references public.prism_profiles(id) on delete cascade,
 role text not null default 'member' check(role in('admin','member')),joined_at timestamptz not null default now(),
 last_read_at timestamptz,primary key(chat_id,user_id)
);
create table public.prism_messages (
 id uuid primary key default gen_random_uuid(),chat_id uuid not null references public.prism_chats(id) on delete cascade,
 sender_id uuid not null references public.prism_profiles(id) on delete cascade,body text not null default '',
 attachment_url text,attachment_type text check(attachment_type is null or attachment_type in('image','audio','file')),
 reply_to uuid references public.prism_messages(id) on delete set null,created_at timestamptz not null default now(),
 edited_at timestamptz,check(char_length(body)<=5000),check(body<>'' or attachment_url is not null)
);
create table public.prism_message_receipts (
 message_id uuid not null references public.prism_messages(id) on delete cascade,
 user_id uuid not null references public.prism_profiles(id) on delete cascade,
 delivered_at timestamptz not null default now(),read_at timestamptz,primary key(message_id,user_id)
);
create table public.prism_reactions (
 message_id uuid not null references public.prism_messages(id) on delete cascade,
 user_id uuid not null references public.prism_profiles(id) on delete cascade,
 emoji text not null check(char_length(emoji)<=16),created_at timestamptz not null default now(),primary key(message_id,user_id,emoji)
);
create table public.prism_stories (
 id uuid primary key default gen_random_uuid(),user_id uuid not null references public.prism_profiles(id) on delete cascade,
 media_url text not null,caption text not null default '',created_at timestamptz not null default now(),
 expires_at timestamptz not null default now()+interval '24 hours'
);
create table public.prism_story_views (
 story_id uuid not null references public.prism_stories(id) on delete cascade,
 viewer_id uuid not null references public.prism_profiles(id) on delete cascade,viewed_at timestamptz not null default now(),
 primary key(story_id,viewer_id)
);
create index prism_messages_chat_created_idx on public.prism_messages(chat_id,created_at desc);
create index prism_members_user_idx on public.prism_chat_members(user_id,chat_id);
create index prism_stories_expiry_idx on public.prism_stories(expires_at desc);
create schema if not exists prism_private;
create or replace function prism_private.is_member(target_chat uuid) returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from public.prism_chat_members m where m.chat_id=target_chat and m.user_id=(select auth.uid())) $$;
create or replace function prism_private.is_admin(target_chat uuid) returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from public.prism_chat_members m where m.chat_id=target_chat and m.user_id=(select auth.uid()) and m.role='admin') $$;
revoke all on schema prism_private from public,anon;
grant usage on schema prism_private to authenticated;
grant execute on function prism_private.is_member(uuid),prism_private.is_admin(uuid) to authenticated;
create or replace function public.prism_create_dm(other_user uuid) returns uuid language plpgsql security invoker set search_path=''
as $$
declare result_id uuid;
begin
 if other_user=auth.uid() or not exists(select 1 from public.prism_profiles where id=other_user) then raise exception 'Invalid recipient'; end if;
 select c.id into result_id from public.prism_chats c
 where c.kind='dm' and exists(select 1 from public.prism_chat_members a where a.chat_id=c.id and a.user_id=auth.uid())
 and exists(select 1 from public.prism_chat_members b where b.chat_id=c.id and b.user_id=other_user)
 and (select count(*) from public.prism_chat_members x where x.chat_id=c.id)=2 limit 1;
 if result_id is null then
  insert into public.prism_chats(kind,created_by) values('dm',auth.uid()) returning id into result_id;
  insert into public.prism_chat_members(chat_id,user_id,role) values(result_id,auth.uid(),'member'),(result_id,other_user,'member');
 end if;
 return result_id;
end $$;
create or replace function public.prism_create_group(group_name text,group_description text,member_ids uuid[]) returns uuid language plpgsql security invoker set search_path=''
as $$
declare new_id uuid; member_id uuid;
begin
 if char_length(trim(group_name)) not between 1 and 60 then raise exception 'Group name must be 1–60 characters'; end if;
 insert into public.prism_chats(kind,title,description,created_by) values('group',trim(group_name),coalesce(group_description,''),auth.uid()) returning id into new_id;
 insert into public.prism_chat_members(chat_id,user_id,role) values(new_id,auth.uid(),'admin');
 foreach member_id in array coalesce(member_ids,'{}'::uuid[]) loop
  if member_id<>auth.uid() and exists(select 1 from public.prism_profiles where id=member_id) then
   insert into public.prism_chat_members(chat_id,user_id,role) values(new_id,member_id,'member') on conflict do nothing;
  end if;
 end loop;
 return new_id;
end $$;
alter table public.prism_profiles enable row level security;
alter table public.prism_chats enable row level security;
alter table public.prism_chat_members enable row level security;
alter table public.prism_messages enable row level security;
alter table public.prism_message_receipts enable row level security;
alter table public.prism_reactions enable row level security;
alter table public.prism_stories enable row level security;
alter table public.prism_story_views enable row level security;
create policy "Prism profiles are discoverable by signed-in users" on public.prism_profiles for select to authenticated using(true);
create policy "Users create their own Prism profile" on public.prism_profiles for insert to authenticated with check((select auth.uid())=id);
create policy "Users update their own Prism profile" on public.prism_profiles for update to authenticated using((select auth.uid())=id) with check((select auth.uid())=id);
create policy "Members can view their chats" on public.prism_chats for select to authenticated using(prism_private.is_member(id));
create policy "Creator inserts chats" on public.prism_chats for insert to authenticated with check(created_by=(select auth.uid()));
create policy "Admins can update group info" on public.prism_chats for update to authenticated using(prism_private.is_admin(id)) with check(prism_private.is_admin(id));
create policy "Members can view membership" on public.prism_chat_members for select to authenticated using(prism_private.is_member(chat_id));
create policy "Admins manage members" on public.prism_chat_members for insert to authenticated with check(prism_private.is_admin(chat_id));
create policy "Creator adds first admin" on public.prism_chat_members for insert to authenticated with check(user_id=(select auth.uid()) and exists(select 1 from public.prism_chats c where c.id=chat_id and c.created_by=(select auth.uid())));
create policy "DM creator adds recipient" on public.prism_chat_members for insert to authenticated with check(exists(select 1 from public.prism_chats c where c.id=chat_id and c.kind='dm' and c.created_by=(select auth.uid())));
create policy "Admins or self can remove membership" on public.prism_chat_members for delete to authenticated using(prism_private.is_admin(chat_id) or user_id=(select auth.uid()));
create policy "Admins change member roles" on public.prism_chat_members for update to authenticated using(prism_private.is_admin(chat_id)) with check(prism_private.is_admin(chat_id));
create policy "Members read chat messages" on public.prism_messages for select to authenticated using(prism_private.is_member(chat_id));
create policy "Members send messages" on public.prism_messages for insert to authenticated with check(sender_id=(select auth.uid()) and prism_private.is_member(chat_id) and (not exists(select 1 from public.prism_chats c where c.id=chat_id and c.only_admins_can_send) or prism_private.is_admin(chat_id)));
create policy "Authors edit own messages" on public.prism_messages for update to authenticated using(sender_id=(select auth.uid())) with check(sender_id=(select auth.uid()));
create policy "Chat members read receipts" on public.prism_message_receipts for select to authenticated using(exists(select 1 from public.prism_messages m where m.id=message_id and prism_private.is_member(m.chat_id)));
create policy "Users create own receipts" on public.prism_message_receipts for insert to authenticated with check(user_id=(select auth.uid()) and exists(select 1 from public.prism_messages m where m.id=message_id and prism_private.is_member(m.chat_id)));
create policy "Users update own receipts" on public.prism_message_receipts for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy "Chat members read reactions" on public.prism_reactions for select to authenticated using(exists(select 1 from public.prism_messages m where m.id=message_id and prism_private.is_member(m.chat_id)));
create policy "Users manage own reactions" on public.prism_reactions for all to authenticated using(user_id=(select auth.uid()) and exists(select 1 from public.prism_messages m where m.id=message_id and prism_private.is_member(m.chat_id))) with check(user_id=(select auth.uid()) and exists(select 1 from public.prism_messages m where m.id=message_id and prism_private.is_member(m.chat_id)));
create policy "Users can view active stories" on public.prism_stories for select to authenticated using(expires_at>now());
create policy "Users create own stories" on public.prism_stories for insert to authenticated with check(user_id=(select auth.uid()));
create policy "Users delete own stories" on public.prism_stories for delete to authenticated using(user_id=(select auth.uid()));
create policy "Users can view story views" on public.prism_story_views for select to authenticated using(viewer_id=(select auth.uid()) or exists(select 1 from public.prism_stories s where s.id=story_id and s.user_id=(select auth.uid())));
create policy "Users mark stories viewed" on public.prism_story_views for insert to authenticated with check(viewer_id=(select auth.uid()));
grant usage on schema public to authenticated;
grant select,insert,update,delete on public.prism_profiles,public.prism_chats,public.prism_chat_members,public.prism_messages,public.prism_message_receipts,public.prism_reactions,public.prism_stories,public.prism_story_views to authenticated;
grant execute on function public.prism_create_dm(uuid),public.prism_create_group(text,text,uuid[]) to authenticated;
do $$ begin alter publication supabase_realtime add table public.prism_messages; exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.prism_chat_members; exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.prism_stories; exception when duplicate_object then null; when undefined_object then null; end $$;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('prism-media','prism-media',true,52428800,array['image/jpeg','image/png','image/webp','image/gif','audio/webm','audio/ogg','audio/mpeg']) on conflict(id) do nothing;
create policy "Prism media is publicly readable" on storage.objects for select to public using(bucket_id='prism-media');
create policy "Authenticated users upload Prism media" on storage.objects for insert to authenticated with check(bucket_id='prism-media' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy "Users update their Prism media" on storage.objects for update to authenticated using(bucket_id='prism-media' and owner_id=(select auth.uid())::text) with check(bucket_id='prism-media' and owner_id=(select auth.uid())::text);
create policy "Users delete their Prism media" on storage.objects for delete to authenticated using(bucket_id='prism-media' and owner_id=(select auth.uid())::text);