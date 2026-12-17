insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('prism-chat-media','prism-chat-media',false,52428800,array['image/jpeg','image/png','image/webp','image/gif','audio/webm','audio/ogg','audio/mpeg'])
on conflict(id) do update set public=false,file_size_limit=52428800,allowed_mime_types=excluded.allowed_mime_types;
create policy "Prism chat media readable by chat members" on storage.objects for select to authenticated using(
 bucket_id='prism-chat-media' and exists(
  select 1 from public.prism_messages m
  where m.attachment_url=storage.objects.name and prism_private.is_member(m.chat_id)
 )
);
create policy "Prism chat media upload by owner" on storage.objects for insert to authenticated with check(
 bucket_id='prism-chat-media' and (storage.foldername(name))[1]=(select auth.uid())::text
);
create policy "Prism chat media delete by owner" on storage.objects for delete to authenticated using(
 bucket_id='prism-chat-media' and owner_id=(select auth.uid())::text
);