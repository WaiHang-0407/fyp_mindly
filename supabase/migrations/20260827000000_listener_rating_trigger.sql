-- Patients can't UPDATE another user's `listener` row (RLS only allows the
-- listener themselves or an admin), so the previous client-side average
-- recalculation silently affected 0 rows whenever a patient submitted a
-- rating. Move the aggregation into a SECURITY DEFINER trigger so it runs
-- with elevated privileges regardless of who submitted the rating.
create or replace function public.update_listener_rating()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  target_listener_id uuid := new.listener_id;
begin
  update public.listener
  set
    rating = coalesce((
      select round(avg(patient_rating)::numeric, 1)
      from public.listener_conversation
      where listener_id = target_listener_id
        and status = 'closed'
        and patient_rating is not null
    ), rating),
    total_reviews = (
      select count(*)
      from public.listener_conversation
      where listener_id = target_listener_id
        and status = 'closed'
        and patient_rating is not null
    )
  where id = target_listener_id;

  return new;
end;
$$;

drop trigger if exists trg_update_listener_rating on public.listener_conversation;
create trigger trg_update_listener_rating
after insert or update of patient_rating on public.listener_conversation
for each row
when (new.patient_rating is not null)
execute function public.update_listener_rating();

-- One-time backfill so existing (previously silently-dropped) ratings are
-- reflected immediately instead of waiting for the next rating event.
update public.listener l
set
  rating = coalesce((
    select round(avg(patient_rating)::numeric, 1)
    from public.listener_conversation
    where listener_id = l.id
      and status = 'closed'
      and patient_rating is not null
  ), l.rating),
  total_reviews = (
    select count(*)
    from public.listener_conversation
    where listener_id = l.id
      and status = 'closed'
      and patient_rating is not null
  )
where exists (
  select 1
  from public.listener_conversation
  where listener_id = l.id
    and status = 'closed'
    and patient_rating is not null
);
