-- Root cause of "listener badge only shows in listener mode": users only had
-- a self-select RLS policy (auth.uid() = id), so UserRoleRepository.findRolesByIds()
-- -- used to tag post authors as listener/patient_listener in the community
-- feed -- was silently filtered down to just the viewer's own row by RLS, no
-- matter who authored each post. The only reason a listener viewer would
-- ever see a badge is on their OWN posts, which happen to pass that
-- self-only policy.
--
-- users only has 3 columns (id, role, created_at), none sensitive (email/
-- auth data lives in auth.users, not this table), so broad authenticated
-- visibility is safe and mirrors the existing precedent for patients
-- ("Patients can view public patient profiles" in 002_rls_policies.sql).
drop policy if exists "Authenticated users can view public roles" on public.users;
create policy "Authenticated users can view public roles"
  on public.users
  for select
  to authenticated
  using (true);
