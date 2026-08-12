-- Application approved/rejected -> notify the applicant.
-- Mirrors notify_listener_request_status() in 20260728002000_notifications_listener_chat.sql.
-- listener_applications.user_id references patients(id), which shares its
-- primary key with users(id), so it can be used directly as the
-- notifications.user_id recipient with no extra lookup.
create or replace function public.notify_listener_application_status()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.status is not distinct from old.status then
    return new;
  end if;

  if new.status not in ('approved', 'rejected') then
    return new;
  end if;

  if new.status = 'approved' then
    perform public.create_notification(
      new.user_id,
      'listener_application_approved',
      'Listener application approved',
      'Congratulations! Your application to become a listener has been approved.',
      jsonb_build_object('application_id', new.id)
    );
  else
    perform public.create_notification(
      new.user_id,
      'listener_application_rejected',
      'Listener application update',
      coalesce(
        nullif(trim(new.rejection_reason), ''),
        'Your listener application was not approved at this time.'
      ),
      jsonb_build_object('application_id', new.id)
    );
  end if;

  return new;
end;
$$;

drop trigger if exists trg_notify_listener_application_status on public.listener_applications;
create trigger trg_notify_listener_application_status
after update on public.listener_applications
for each row execute function public.notify_listener_application_status();
