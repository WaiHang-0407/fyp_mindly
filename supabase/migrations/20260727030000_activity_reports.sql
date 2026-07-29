alter table public.reports
add column if not exists activity_id uuid references public.activities(id) on delete cascade,
add column if not exists activity_path_id uuid references public.activity_paths(id) on delete cascade;

drop policy if exists "Patients can report" on reports;
create policy "Patients can report" on reports
for insert
with check (
  auth.uid() = reporter_id
  and (
    (
      post_id is not null
      and exists (
        select 1
        from posts
        where posts.id = reports.post_id
          and posts.patient_id <> auth.uid()
      )
    )
    or (
      comment_id is not null
      and exists (
        select 1
        from comments
        where comments.id = reports.comment_id
          and comments.patient_id <> auth.uid()
      )
    )
    or (
      activity_id is not null
      and exists (
        select 1
        from public.activities
        where activities.id = reports.activity_id
      )
    )
    or (
      activity_path_id is not null
      and exists (
        select 1
        from public.activity_paths
        where activity_paths.id = reports.activity_path_id
      )
    )
  )
);
