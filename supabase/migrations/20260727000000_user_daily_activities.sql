create table if not exists public.user_daily_activities (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references public.users(id) on delete cascade,
  activity_id uuid not null references public.daily_activities(id) on delete cascade,
  activity_date date not null,
  is_completed boolean not null default false,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  unique (patient_id, activity_id, activity_date)
);

alter table public.user_daily_activities enable row level security;

drop policy if exists "Patients view own daily activity selections" on public.user_daily_activities;
create policy "Patients view own daily activity selections"
  on public.user_daily_activities
  for select
  to authenticated
  using (auth.uid() = patient_id);

drop policy if exists "Patients insert own daily activity selections" on public.user_daily_activities;
create policy "Patients insert own daily activity selections"
  on public.user_daily_activities
  for insert
  to authenticated
  with check (auth.uid() = patient_id);

drop policy if exists "Patients update own daily activity selections" on public.user_daily_activities;
create policy "Patients update own daily activity selections"
  on public.user_daily_activities
  for update
  to authenticated
  using (auth.uid() = patient_id)
  with check (auth.uid() = patient_id);

drop policy if exists "Admins view daily activity selections" on public.user_daily_activities;
create policy "Admins view daily activity selections"
  on public.user_daily_activities
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.users
      where users.id = auth.uid()
        and users.role = 'admin'
    )
  );
