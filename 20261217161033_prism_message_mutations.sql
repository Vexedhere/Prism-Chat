-- Narrow message mutations to their authors and preserve chat membership checks.
drop policy if exists "Authors edit own messages" on public.prism_messages;
create policy "Authors edit own messages" on public.prism_messages
for update to authenticated
using (sender_id = (select auth.uid()) and prism_private.is_member(chat_id))
with check (sender_id = (select auth.uid()) and prism_private.is_member(chat_id));
revoke update on table public.prism_messages from authenticated;
grant update (body, edited_at) on table public.prism_messages to authenticated;

drop policy if exists "Authors delete own messages" on public.prism_messages;
create policy "Authors delete own messages" on public.prism_messages
for delete to authenticated
using (sender_id = (select auth.uid()) and prism_private.is_member(chat_id));

create table if not exists public.prism_message_pins (
  chat_id uuid not null references public.prism_chats(id) on delete cascade,
  message_id uuid not null references public.prism_messages(id) on delete cascade,
  pinned_by uuid not null references auth.users(id) on delete cascade default auth.uid(),
  created_at timestamptz not null default now(),
  primary key (chat_id, message_id)
);
create index if not exists prism_message_pins_message_id_idx on public.prism_message_pins(message_id);
alter table public.prism_message_pins enable row level security;
grant select, insert, delete on table public.prism_message_pins to authenticated;

drop policy if exists "Members read chat pins" on public.prism_message_pins;
create policy "Members read chat pins" on public.prism_message_pins
for select to authenticated using (prism_private.is_member(chat_id));
drop policy if exists "Members pin messages in their chats" on public.prism_message_pins;
create policy "Members pin messages in their chats" on public.prism_message_pins
for insert to authenticated with check (
  pinned_by = (select auth.uid()) and prism_private.is_member(chat_id)
  and exists (select 1 from public.prism_messages m where m.id = message_id and m.chat_id = prism_message_pins.chat_id)
);
drop policy if exists "Members unpin messages in their chats" on public.prism_message_pins;
create policy "Members unpin messages in their chats" on public.prism_message_pins
for delete to authenticated using (prism_private.is_member(chat_id));
