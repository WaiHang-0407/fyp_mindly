
create table if not exists public.journal (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references public.patients(id) on delete cascade,
  emotion text,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  title_encrypted text,
  content_encrypted text
);

alter table public.journal enable row level security;

drop policy if exists "Users can view own journals" on public.journal;
create policy "Users can view own journals"
  on public.journal
  for select
  using (auth.uid() = patient_id);

drop policy if exists "Users can insert own journals" on public.journal;
create policy "Users can insert own journals"
  on public.journal
  for insert
  with check (auth.uid() = patient_id);

drop policy if exists "Users can update own journals" on public.journal;
create policy "Users can update own journals"
  on public.journal
  for update
  using (auth.uid() = patient_id);

drop policy if exists "Users can delete own journals" on public.journal;
create policy "Users can delete own journals"
  on public.journal
  for delete
  using (auth.uid() = patient_id);


create table if not exists public.listener (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  bio text,
  rating numeric default 5.0,
  total_sessions integer default 0,
  status text not null default 'available'::text
    constraint listener_status_check
    check (status = any (array['available'::text, 'busy'::text, 'offline'::text, 'pending'::text, 'suspended'::text])),
  created_at timestamptz default now(),
  profile_url text,
  user_id uuid,
  introduction_message text,
  total_reviews integer default 0
);

alter table public.listener enable row level security;

drop policy if exists "Allow authenticated users to view listeners" on public.listener;
create policy "Allow authenticated users to view listeners"
  on public.listener
  for select
  to authenticated
  using (true);

drop policy if exists "Listeners can update own profile" on public.listener;
create policy "Listeners can update own profile"
  on public.listener
  for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
