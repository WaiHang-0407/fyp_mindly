-- listener_chat.dart and listener_dashboard.dart both subscribe to
-- Postgres Changes (INSERT on listener_message, UPDATE on
-- listener_conversation) for live chat sync -- but neither table was ever
-- added to the supabase_realtime publication in a tracked migration (same
-- ad-hoc-setup pattern as the tables themselves). If that was never done
-- via the dashboard either, the other participant's screen would never
-- auto-update; only the sender sees their own optimistic/reloaded message.
--
-- Guarded with existence checks since ALTER PUBLICATION ... ADD TABLE
-- errors if the table is already a publication member (e.g. if it actually
-- was already enabled via the dashboard) -- safe to run either way.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'listener_message'
  ) then
    alter publication supabase_realtime add table public.listener_message;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'listener_conversation'
  ) then
    alter publication supabase_realtime add table public.listener_conversation;
  end if;
end $$;
