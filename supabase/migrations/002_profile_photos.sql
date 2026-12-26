-- FitNova: profile photos.
-- Run once in the Supabase SQL Editor. Photos are private: each user can only
-- read and write files inside their own folder (<user id>/avatar.jpg).

insert into storage.buckets (id, name, public)
values ('profile-photos', 'profile-photos', false)
on conflict (id) do nothing;

drop policy if exists "profile photos read own" on storage.objects;
drop policy if exists "profile photos insert own" on storage.objects;
drop policy if exists "profile photos update own" on storage.objects;
drop policy if exists "profile photos delete own" on storage.objects;

create policy "profile photos read own" on storage.objects
  for select to authenticated
  using (bucket_id = 'profile-photos'
         and (storage.foldername(name))[1] = auth.uid()::text);

create policy "profile photos insert own" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'profile-photos'
              and (storage.foldername(name))[1] = auth.uid()::text);

create policy "profile photos update own" on storage.objects
  for update to authenticated
  using (bucket_id = 'profile-photos'
         and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'profile-photos'
              and (storage.foldername(name))[1] = auth.uid()::text);

create policy "profile photos delete own" on storage.objects
  for delete to authenticated
  using (bucket_id = 'profile-photos'
         and (storage.foldername(name))[1] = auth.uid()::text);
