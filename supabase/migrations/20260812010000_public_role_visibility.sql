
drop policy if exists "Authenticated users can view public roles" on public.users;
create policy "Authenticated users can view public roles"
  on public.users
  for select
  to authenticated
  using (true);
