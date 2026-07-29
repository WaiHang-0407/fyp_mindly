-- Fires the send-push-notification Edge Function whenever a notification
-- row is created, using pg_net directly (async, non-blocking) rather than
-- the supabase_functions.http_request wrapper, which isn't provisioned on
-- every project.
create or replace function public.trigger_send_push_notification()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform net.http_post(
    url := 'https://fahbbuodrfzmkavxukbp.supabase.co/functions/v1/send-push-notification',
    body := jsonb_build_object('record', to_jsonb(new)),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZhaGJidW9kcmZ6bWthdnh1a2JwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzkzNjAzMDYsImV4cCI6MjA5NDkzNjMwNn0.BnjK50HbxpaY-cMyvSMBGtCZRuQSQxE6ZCTfHZuHXSI'
    ),
    timeout_milliseconds := 5000
  );
  return new;
end;
$$;

drop trigger if exists trg_notifications_push_webhook on public.notifications;
create trigger trg_notifications_push_webhook
after insert on public.notifications
for each row execute function public.trigger_send_push_notification();
