create table if not exists public.daily_moods (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references public.users(id) on delete cascade,
  mood text not null check (mood in ('Low', 'Fine', 'Calm', 'Happy', 'Energetic')),
  mood_date date not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (patient_id, mood_date)
);

alter table public.daily_moods enable row level security;

drop policy if exists "Patients view own daily moods" on public.daily_moods;
create policy "Patients view own daily moods"
  on public.daily_moods
  for select
  to authenticated
  using (auth.uid() = patient_id);

drop policy if exists "Patients insert own daily moods" on public.daily_moods;
create policy "Patients insert own daily moods"
  on public.daily_moods
  for insert
  to authenticated
  with check (auth.uid() = patient_id);

drop policy if exists "Patients update own daily moods" on public.daily_moods;
create policy "Patients update own daily moods"
  on public.daily_moods
  for update
  to authenticated
  using (auth.uid() = patient_id)
  with check (auth.uid() = patient_id);

drop policy if exists "Admins view daily moods" on public.daily_moods;
create policy "Admins view daily moods"
  on public.daily_moods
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