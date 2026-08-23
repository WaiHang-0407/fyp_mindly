alter table public.chat_sessions enable row level security;

drop policy if exists "Admins view chat sessions" on public.chat_sessions;
create policy "Admins view chat sessions"
  on public.chat_sessions
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.users
      where users.id = auth.uid()
        and users.role = 'admin'
    )
  );
