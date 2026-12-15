create policy "admin uploads school logo" on storage.objects for insert
  with check (bucket_id = 'school-logos' and has_role(((storage.foldername(name))[1])::uuid, 'admin'));

create policy "admin updates school logo" on storage.objects for update
  using (bucket_id = 'school-logos' and has_role(((storage.foldername(name))[1])::uuid, 'admin'));

create policy "members read school logo" on storage.objects for select
  using (bucket_id = 'school-logos' and is_member(((storage.foldername(name))[1])::uuid));