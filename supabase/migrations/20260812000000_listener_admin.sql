drop policy if exists "Admins view listener conversations" on public.listener_conversation;
create policy "Admins view listener conversations"
  on public.listener_conversation
  for select
  to authenticated
  using (public.is_admin(auth.uid()));

create or replace function public.approve_listener_application(application_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_admin_id uuid := auth.uid();
  v_application public.listener_applications%rowtype;
begin
  if not public.is_admin(v_admin_id) then
    raise exception 'Not authorized';
  end if;

  select * into v_application
  from public.listener_applications
  where id = application_id
  for update;

  if not found then
    raise exception 'Application not found';
  end if;

  if v_application.status <> 'pending' then
    raise exception 'Application has already been reviewed';
  end if;

  update public.listener_applications
  set status = 'approved',
      reviewed_by = v_admin_id,
      reviewed_at = now(),
      rejection_reason = null,
      updated_at = now()
  where id = application_id;

  if exists (
    select 1 from public.listener where user_id = v_application.user_id
  ) then
    update public.listener
    set status = 'available'
    where user_id = v_application.user_id;
  else
    insert into public.listener (user_id, name, status)
    values (v_application.user_id, v_application.full_name, 'available');
  end if;

  update public.users
  set role = 'patient_listener'
  where id = v_application.user_id;
end;
$$;

create or replace function public.reject_listener_application(
  application_id uuid,
  reason text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_admin_id uuid := auth.uid();
begin
  if not public.is_admin(v_admin_id) then
    raise exception 'Not authorized';
  end if;

  if reason is null or length(trim(reason)) = 0 then
    raise exception 'A rejection reason is required';
  end if;

  update public.listener_applications
  set status = 'rejected',
      rejection_reason = trim(reason),
      reviewed_by = v_admin_id,
      reviewed_at = now(),
      updated_at = now()
  where id = application_id
    and status = 'pending';

  if not found then
    raise exception 'Application not found or already reviewed';
  end if;
end;
$$;

grant execute on function public.approve_listener_application(uuid) to authenticated;
grant execute on function public.reject_listener_application(uuid, text) to authenticated;
