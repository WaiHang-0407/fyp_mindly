-- Swap the generic mood/journal nudge copy for that day's affirmation text.
-- Trigger condition (missing mood/journal, once per day) is unchanged —
-- only the notification's title/body changed. The affirmation is picked
-- deterministically per user+day (no Gemini/location call available from
-- SQL), so it won't always match the weather-personalized pick the app
-- shows once opened, but it gives every user a concrete affirmation
-- up front instead of a generic nudge.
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
  v_affirmation_text text;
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

    select a.text into v_affirmation_text
    from public.affirmations a
    where a.is_active = true
    order by md5(a.id::text || current_date::text || r.user_id::text)
    limit 1;

    if v_affirmation_text is null then
      v_affirmation_text := 'Take a moment for yourself today — log your mood or jot a quick journal entry.';
    end if;

    perform public.create_notification(
      r.user_id,
      'daily_checkin_reminder',
      'Today''s affirmation',
      v_affirmation_text,
      '{}'::jsonb
    );
  end loop;
end;
$$;
