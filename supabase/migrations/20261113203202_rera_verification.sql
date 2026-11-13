-- RERA verification requests (plan Task 1.6). The person submits their RERA number and a photo of the
-- certificate; the BrickBytes team reviews it in the admin panel (Task 8.3) and the verified tick follows.

create table public.verification_requests (
  id bigint generated always as identity primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- Formats differ by state (for example RAJ/A/2019/1234), so only the characters and length are checked.
  rera_number text not null check (rera_number ~ '^[A-Z0-9][A-Z0-9/ -]{3,38}[A-Z0-9]$'),
  certificate_path text not null check (char_length(certificate_path) <= 300),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  rejection_reason text check (char_length(rejection_reason) <= 500),
  reviewed_by uuid references auth.users (id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  check (status <> 'rejected' or rejection_reason is not null)
);

create index verification_requests_user_idx on public.verification_requests (user_id, created_at desc);
-- One open request per person; after a decision they may ask again.
create unique index verification_requests_one_pending_idx on public.verification_requests (user_id) where status = 'pending';
-- The review queue reads pending requests oldest first.
create index verification_requests_queue_idx on public.verification_requests (created_at) where status = 'pending';

alter table public.verification_requests enable row level security;

-- People submit the number and the photo only; status and review fields are set by the team.
revoke insert, update, delete on public.verification_requests from anon, authenticated;
grant insert (rera_number, certificate_path) on public.verification_requests to authenticated;

create policy "People see their own verification requests"
  on public.verification_requests for select to authenticated
  using (user_id = (select auth.uid()));

create policy "People ask for verification with a certificate from their own folder"
  on public.verification_requests for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and split_part(certificate_path, '/', 1) = (select auth.uid())::text
  );

-- Certificate photos: private. Only the owner can upload and see theirs; the team reads them with server code.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('rera-certificates', 'rera-certificates', false, 5242880, array['image/jpeg', 'image/png', 'image/webp']);

create policy "People see their own RERA certificate"
  on storage.objects for select to authenticated
  using (bucket_id = 'rera-certificates' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "People upload their own RERA certificate"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'rera-certificates' and (storage.foldername(name))[1] = (select auth.uid())::text);
