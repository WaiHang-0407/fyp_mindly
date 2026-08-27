create table if not exists public.app_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users(id) on delete cascade,
  role text,
  rating int not null check (rating between 1 and 5),
  message text,
  created_at timestamptz not null default now()
);

alter table public.app_feedback enable row level security;

drop policy if exists "Users can submit their own feedback" on public.app_feedback;
create policy "Users can submit their own feedback"
on public.app_feedback for insert
with check (auth.uid() = user_id);

drop policy if exists "Admins can view all feedback" on public.app_feedback;
create policy "Admins can view all feedback"
on public.app_feedback for select
using (public.is_admin(auth.uid()));
