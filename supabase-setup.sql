insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'global-submissions',
  'global-submissions',
  false,
  52428800,
  array['video/mp4', 'video/webm', 'application/zip']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create table public.global_upload_admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);

alter table public.global_upload_admins enable row level security;
revoke all on public.global_upload_admins from anon, authenticated;

create or replace function public.is_global_upload_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.global_upload_admins
    where user_id = (select auth.uid())
  );
$$;

revoke all on function public.is_global_upload_admin() from public;
grant execute on function public.is_global_upload_admin() to anon, authenticated;

create table public.global_uploads (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 1 and 100),
  description text check (description is null or char_length(description) <= 500),
  kind text not null check (kind in ('video', 'game')),
  original_filename text not null check (char_length(original_filename) between 1 and 255),
  storage_path text not null unique,
  mime_type text not null,
  size_bytes bigint not null check (size_bytes between 1 and 52428800),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  uploaded_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  constraint global_uploads_valid_file check (
    (kind = 'video' and mime_type = 'video/mp4' and storage_path ~ '^pending/[0-9a-f-]{36}\.mp4$')
    or (kind = 'video' and mime_type = 'video/webm' and storage_path ~ '^pending/[0-9a-f-]{36}\.webm$')
    or (kind = 'game' and mime_type = 'application/zip' and storage_path ~ '^pending/[0-9a-f-]{36}\.zip$')
  )
);

alter table public.global_uploads enable row level security;
grant select, insert on public.global_uploads to anon, authenticated;
grant update on public.global_uploads to authenticated;

create policy "Anyone can submit pending uploads"
on public.global_uploads for insert
to anon, authenticated
with check (
  status = 'pending'
  and uploaded_by is not distinct from (select auth.uid())
);

create policy "Anyone can view approved uploads"
on public.global_uploads for select
to anon, authenticated
using (status = 'approved' or public.is_global_upload_admin());

create policy "Reviewers can update submissions"
on public.global_uploads for update
to authenticated
using (public.is_global_upload_admin())
with check (public.is_global_upload_admin());

create policy "Visitors can upload limited files"
on storage.objects for insert
to anon
with check (
  bucket_id = 'global-submissions'
  and name ~ '^pending/[0-9a-f-]{36}\.(mp4|webm|zip)$'
  and coalesce((metadata ->> 'size')::bigint, 0) between 1 and 52428800
  and metadata ->> 'mimetype' in ('video/mp4', 'video/webm', 'application/zip')
);

create policy "Approved files and reviewers can read submissions"
on storage.objects for select
to anon, authenticated
using (
  bucket_id = 'global-submissions'
  and (
    public.is_global_upload_admin()
    or exists (
      select 1 from public.global_uploads
      where global_uploads.storage_path = objects.name
        and global_uploads.status = 'approved'
    )
  )
);

create policy "Reviewers can delete submission files"
on storage.objects for delete
to authenticated
using (bucket_id = 'global-submissions' and public.is_global_upload_admin());
