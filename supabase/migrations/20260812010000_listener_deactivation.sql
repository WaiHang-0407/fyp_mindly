alter table public.listener
add column if not exists deactivated_reason text,
add column if not exists deactivated_by uuid references public.users(id) on delete set null,
add column if not exists deactivated_at timestamptz;

create or replace function public.deactivate_listener(
  listener_id uuid,
  reason text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_admin_id uuid := auth.uid();
  v_listener public.listener%rowtype;
begin
  if not public.is_admin(v_admin_id) then
    raise exception 'Not authorized';
  end if;

  if reason is null or length(trim(reason)) = 0 then
    raise exception 'A reason is required to deactivate a listener';
  end if;

  select * into v_listener
  from public.listener
  where id = listener_id
  for update;

  if not found then
    raise exception 'Listener not found';
  end if;

  if v_listener.status = 'suspended' then
    raise exception 'Listener is already deactivated';
  end if;

  update public.listener
  set status = 'suspended',
      deactivated_reason = trim(reason),
      deactivated_by = v_admin_id,
      deactivated_at = now()
  where id = listener_id;

  update public.users
  set role = 'patient'
  where id = v_listener.user_id
    and role = 'patient_listener';
end;
$$;

create or replace function public.reactivate_listener(listener_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_admin_id uuid := auth.uid();
  v_listener public.listener%rowtype;
begin
  if not public.is_admin(v_admin_id) then
    raise exception 'Not authorized';
  end if;

  select * into v_listener
  from public.listener
  where id = listener_id
  for update;

  if not found then
    raise exception 'Listener not found';
  end if;

  if v_listener.status <> 'suspended' then
    raise exception 'Listener is not currently deactivated';
  end if;

  update public.listener
  set status = 'available',
      deactivated_reason = null,
      deactivated_by = null,
      deactivated_at = null
  where id = listener_id;

  update public.users
  set role = 'patient_listener'
  where id = v_listener.user_id
    and role = 'patient';
end;
$$;

grant execute on function public.deactivate_listener(uuid, text) to authenticated;
grant execute on function public.reactivate_listener(uuid) to authenticated;
