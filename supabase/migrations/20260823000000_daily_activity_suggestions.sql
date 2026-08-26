-- Mood tagging on the content admins already manage. A daily_activity or
-- community activity can suit multiple moods (e.g. Calm + Fine); empty means
-- "not tagged for suggestions yet" rather than "suits everyone".
--
-- Suggestion selection itself is done client-side, reusing the app's
-- existing auto-assignment mechanisms rather than a new table/cron job:
-- - DailyActivityRepository._assignNewActivities() already picks up to 3
--   daily_activities per patient per day (on first Home open that day, via
--   the unique(patient_id, activity_id, activity_date) constraint on
--   user_daily_activities) — now prioritized by mood_tags match.
-- - CommunityActivityRepository.getSuggestedOpenActivity() already picks
--   at most 1 open community activity for the Home screen suggestion card —
--   now mood_tags-gated, returning null (no suggestion) when nothing
--   matches the patient's recent mood.
alter table public.daily_activities
add column if not exists mood_tags text[] not null default '{}';

alter table public.activities
add column if not exists mood_tags text[] not null default '{}';