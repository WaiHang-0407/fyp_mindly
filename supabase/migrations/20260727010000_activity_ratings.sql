alter table public.activity_registrations
add column if not exists rating smallint check (rating >= 1 and rating <= 5),
add column if not exists remark text,
add column if not exists rated_at timestamptz;

alter table public.user_activity_paths
add column if not exists rating smallint check (rating >= 1 and rating <= 5),
add column if not exists remark text,
add column if not exists rated_at timestamptz;
