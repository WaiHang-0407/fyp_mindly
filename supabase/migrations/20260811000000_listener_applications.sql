-- "Apply to be a Listener" feature.
--
-- listener_applications is the approval workflow that precedes someone
-- becoming an active listener. It is deliberately separate from
-- listener_conversation (which is about ongoing chat sessions between a
-- patient and an already-approved listener) -- an application is never
-- written into that table.
--
-- Approval itself (creating/activating a `listener` row and promoting
-- users.role to 'patient_listener') is performed by a separate admin
-- application, not by this Flutter app. The admin-role policies below
-- (on listener_applications, listener, and users) exist only to give that
-- separate app's authenticated admin session the RLS permissions it needs;
-- they are harmless no-ops if that app instead uses a service-role key.

create table if not exists public.listener_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.patients(id) on delete cascade,

  -- Personal Information (pre-filled from patients, editable)
  full_name text not null,
  dob date not null,
  gender text not null,

  -- Current Situation
  current_status text not null
    constraint listener_applications_current_status_check
    check (current_status = any (array['student'::text, 'working'::text, 'both'::text, 'other'::text])),
  institution text,
  course text,
  occupation text,
  industry text,

  -- Experience & Background
  previous_support_experience boolean not null default false,
  previous_support_experience_description text,
  personal_challenges boolean not null default false,
  personal_challenges_description text,
  relevant_training boolean not null default false,
  relevant_training_description text,

  -- Optional supporting documentation (private storage bucket, see below)
  document_url text,
  document_name text,

  -- Listener responsibilities acknowledgement
  comfortable_with_emotional_support boolean not null default false,

  -- Declaration
  agrees_confidentiality boolean not null default false,
  understands_listener_boundaries boolean not null default false,

  -- Review lifecycle
  status text not null default 'pending'
    constraint listener_applications_status_check
    check (status = any (array['pending'::text, 'approved'::text, 'rejected'::text, 'withdrawn'::text])),
  rejection_reason text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references public.users(id),

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Only one pending application per user at a time. Re-applying after a
-- rejection/withdrawal is allowed, since this index only covers status='pending'.
create unique index if not exists listener_applications_one_pending_per_user
  on public.listener_applications (user_id)
  where status = 'pending';

create index if not exists listener_applications_user_id_idx
  on public.listener_applications (user_id);

alter table public.listener_applications enable row level security;

drop policy if exists "Users can insert own listener application" on public.listener_applications;
create policy "Users can insert own listener application"
  on public.listener_applications
  for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Users can view own listener application" on public.listener_applications;
create policy "Users can view own listener application"
  on public.listener_applications
  for select
  to authenticated
  using (auth.uid() = user_id);

-- Applicant may only edit their application while it's still pending; once an
-- admin has reviewed it (approved/rejected), it becomes read-only to them.
drop policy if exists "Users can update own pending listener application" on public.listener_applications;
create policy "Users can update own pending listener application"
  on public.listener_applications
  for update
  to authenticated
  using (auth.uid() = user_id and status = 'pending')
  with check (auth.uid() = user_id);

-- No delete policy: withdrawal is a status update ('withdrawn'), not a row delete.

drop policy if exists "Admins can view all listener applications" on public.listener_applications;
create policy "Admins can view all listener applications"
  on public.listener_applications
  for select
  to authenticated
  using (exists (select 1 from public.users where id = auth.uid() and role = 'admin'));

drop policy if exists "Admins can update any listener application" on public.listener_applications;
create policy "Admins can update any listener application"
  on public.listener_applications
  for update
  to authenticated
  using (exists (select 1 from public.users where id = auth.uid() and role = 'admin'));


-- Private storage bucket for supporting documents (existing buckets --
-- avatars/post-images/chat-images -- are all public, unsuitable for
-- sensitive application documents). Objects are stored at
-- "<user_id>/<filename>" so the folder-based ownership policies below work.
insert into storage.buckets (id, name, public)
values ('listener-application-documents', 'listener-application-documents', false)
on conflict (id) do nothing;

drop policy if exists "Users upload own listener application documents" on storage.objects;
create policy "Users upload own listener application documents"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'listener-application-documents'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users view own listener application documents" on storage.objects;
create policy "Users view own listener application documents"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'listener-application-documents'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users delete own listener application documents" on storage.objects;
create policy "Users delete own listener application documents"
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'listener-application-documents'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "Admins view all listener application documents" on storage.objects;
create policy "Admins view all listener application documents"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'listener-application-documents'
    and exists (select 1 from public.users where id = auth.uid() and role = 'admin')
  );


-- Additive admin policies on EXISTING tables. Needed only by the separate
-- admin app's approval flow (create/activate a listener row, promote the
-- applicant's role to 'patient_listener'). Not used by this Flutter app.
drop policy if exists "Admins can insert listener rows" on public.listener;
create policy "Admins can insert listener rows"
  on public.listener
  for insert
  to authenticated
  with check (exists (select 1 from public.users where id = auth.uid() and role = 'admin'));

drop policy if exists "Admins can update any listener row" on public.listener;
create policy "Admins can update any listener row"
  on public.listener
  for update
  to authenticated
  using (exists (select 1 from public.users where id = auth.uid() and role = 'admin'));

drop policy if exists "Admins can update any user role" on public.users;
create policy "Admins can update any user role"
  on public.users
  for update
  to authenticated
  using (exists (select 1 from public.users u where u.id = auth.uid() and u.role = 'admin'));
