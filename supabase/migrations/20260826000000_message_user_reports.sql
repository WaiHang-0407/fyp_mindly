alter table public.reports
add column if not exists message_id uuid references public.listener_message(id) on delete cascade,
add column if not exists reported_user_id uuid references public.users(id) on delete cascade;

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
    or (
      message_id is not null
      and exists (
        select 1
        from public.listener_message lm
        join public.listener_conversation lc on lc.id = lm.conversation_id
        left join public.listener l on l.id = lc.listener_id
        where lm.id = reports.message_id
          and (lc.patient_id = auth.uid() or l.user_id = auth.uid())
          and not (
            (lm.sender_type = 'patient' and lc.patient_id = auth.uid())
            or (lm.sender_type = 'listener' and l.user_id = auth.uid())
          )
      )
    )
    or (
      reported_user_id is not null
      and reported_user_id <> auth.uid()
    )
  )
);
