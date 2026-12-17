-- Additional hardening and realtime publication coverage.
do $$ begin alter publication supabase_realtime add table public.prism_profiles; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.prism_message_receipts; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.prism_reactions; exception when duplicate_object then null; end $$;
revoke all on function public.prism_create_dm(uuid), public.prism_create_group(text,text,uuid[]) from public, anon;
grant execute on function public.prism_create_dm(uuid), public.prism_create_group(text,text,uuid[]) to authenticated;
revoke all on function prism_private.is_member(uuid), prism_private.is_admin(uuid) from public, anon;
grant execute on function prism_private.is_member(uuid), prism_private.is_admin(uuid) to authenticated;