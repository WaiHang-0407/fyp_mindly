-- Registration confirmed (covers a fresh insert and re-registering after a
-- prior cancellation, since the app upserts on (activity_id, patient_id)).
create or replace function public.notify_activity_registered()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_title text;
  v_event_date timestamptz;
  v_is_new_registration boolean;
begin
  v_is_new_registration := (
    tg_op = 'INSERT' and coalesce(new.is_cancelled, false) = false
  ) or (
    tg_op = 'UPDATE'
    and coalesce(old.is_cancelled, false) = true
    and coalesce(new.is_cancelled, false) = false
  );

  if not v_is_new_registration then
    return new;
  end if;

  select title, event_date into v_title, v_event_date
  from public.activities where id = new.activity_id;

  if v_title is null then
    return new;
  end if;

  perform public.create_notification(
    new.patient_id,
    'activity_registered',
    'Registration confirmed',
    'You''re registered for "' || v_title || '"' ||
      case when v_event_date is not null
        then ' on ' || to_char(v_event_date, 'DD Mon YYYY')
        else '' end || '.',
    jsonb_build_object('activity_id', new.activity_id)
  );

  return new;
end;
$$;

drop trigger if exists trg_notify_activity_registered on public.activity_registrations;
create trigger trg_notify_activity_registered
after insert or update of is_cancelled on public.activity_registrations
for each row execute function public.notify_activity_registered();

-- Organizer cancels/removes an activity -> notify everyone still registered.
create or replace function public.notify_activity_cancelled()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_became_unavailable boolean;
  r record;
begin
  v_became_unavailable :=
    (coalesce(new.is_deleted, false) and not coalesce(old.is_deleted, false))
    or (coalesce(new.is_archived, false) and not coalesce(old.is_archived, false));

  if not v_became_unavailable then
    return new;
  end if;

  for r in
    select patient_id from public.activity_registrations
    where activity_id = new.id and coalesce(is_cancelled, false) = false
  loop
    perform public.create_notification(
      r.patient_id,
      'activity_cancelled',
      'Activity cancelled',
      '"' || new.title || '" has been cancelled by the organizer.',
      jsonb_build_object('activity_id', new.id)
    );
  end loop;

  return new;
end;
$$;

drop trigger if exists trg_notify_activity_cancelled on public.activities;
create trigger trg_notify_activity_cancelled
after update on public.activities
for each row execute function public.notify_activity_cancelled();
