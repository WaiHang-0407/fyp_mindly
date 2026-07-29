create extension if not exists pg_cron with schema extensions;
create extension if not exists pg_net with schema extensions;

alter table public.activity_registrations
add column if not exists reminder_sent_at timestamptz;

-- Once-daily nudge for patients who haven't logged a mood or journal entry
-- today. One combined notification (not two) to avoid nagging; skipped
-- entirely if a reminder was already sent today.
create or replace function public.run_daily_care_reminders()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
  v_missing_mood boolean;
  v_missing_journal boolean;
  v_body text;
begin
  for r in
    select u.id as user_id
    from public.users u
    where u.role in ('patient', 'patient_listener')
  loop
    v_missing_mood := not exists (
      select 1 from public.daily_moods
      where patient_id = r.user_id and mood_date = current_date
    );
    v_missing_journal := not exists (
      select 1 from public.journal
      where patient_id = r.user_id
        and created_at::date = current_date
    );

    if not v_missing_mood and not v_missing_journal then
      continue;
    end if;

    if exists (
      select 1 from public.notifications
      where user_id = r.user_id
        and type = 'daily_checkin_reminder'
        and created_at::date = current_date
    ) then
      continue;
    end if;

    if v_missing_mood and v_missing_journal then
      v_body := 'Take a moment for yourself today — log your mood or jot a quick journal entry.';
    elsif v_missing_mood then
      v_body := 'How are you feeling today? Log your mood in a couple of taps.';
    else
      v_body := 'Got a moment to reflect? Your journal is waiting for today''s entry.';
    end if;

    perform public.create_notification(
      r.user_id,
      'daily_checkin_reminder',
      'A moment for you',
      v_body,
      '{}'::jsonb
    );
  end loop;
end;
$$;

-- Day-before reminder for registered, non-cancelled community activities.
-- reminder_sent_at makes this idempotent across repeated daily runs.
create or replace function public.run_activity_event_reminders()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
begin
  for r in
    select ar.id as registration_id, ar.patient_id, a.id as activity_id, a.title
    from public.activity_registrations ar
    join public.activities a on a.id = ar.activity_id
    where coalesce(ar.is_cancelled, false) = false
      and coalesce(a.is_deleted, false) = false
      and coalesce(a.is_archived, false) = false
      and a.event_date::date = (current_date + interval '1 day')::date
      and ar.reminder_sent_at is null
  loop
    perform public.create_notification(
      r.patient_id,
      'activity_reminder',
      'Tomorrow: ' || r.title,
      '"' || r.title || '" is happening tomorrow. See you there!',
      jsonb_build_object('activity_id', r.activity_id)
    );

    update public.activity_registrations
    set reminder_sent_at = now()
    where id = r.registration_id;
  end loop;
end;
$$;

select cron.schedule(
  'daily-care-reminders',
  '0 9 * * *',
  $$select public.run_daily_care_reminders();$$
);

select cron.schedule(
  'activity-event-reminders',
  '0 9 * * *',
  $$select public.run_activity_event_reminders();$$
);
