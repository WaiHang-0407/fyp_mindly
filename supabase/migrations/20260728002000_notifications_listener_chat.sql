-- New listener chat message -> notify the other participant.
-- Note: listener_conversation.listener_id references listener.id (the
-- listener profile row), not the underlying auth user id, so it must be
-- resolved through listener.user_id to get the right notification target.
create or replace function public.notify_listener_message()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_patient_id uuid;
  v_listener_profile_id uuid;
  v_recipient_id uuid;
  v_sender_name text;
  v_snippet text;
begin
  select patient_id, listener_id
    into v_patient_id, v_listener_profile_id
  from public.listener_conversation
  where id = new.conversation_id;

  if v_patient_id is null then
    return new;
  end if;

  v_snippet := left(new.message, 80);

  if new.sender_type = 'patient' then
    select user_id into v_recipient_id
    from public.listener where id = v_listener_profile_id;

    if v_recipient_id is null then
      return new;
    end if;

    select coalesce(name, 'A patient') into v_sender_name
    from public.patients where id = v_patient_id;

    perform public.create_notification(
      v_recipient_id,
      'listener_message',
      coalesce(v_sender_name, 'A patient') || ' sent a message',
      v_snippet,
      jsonb_build_object('conversation_id', new.conversation_id)
    );
  else
    select coalesce(name, 'Your listener') into v_sender_name
    from public.listener where id = v_listener_profile_id;

    perform public.create_notification(
      v_patient_id,
      'listener_message',
      coalesce(v_sender_name, 'Your listener') || ' sent a message',
      v_snippet,
      jsonb_build_object('conversation_id', new.conversation_id)
    );
  end if;

  return new;
end;
$$;

drop trigger if exists trg_notify_listener_message on public.listener_message;
create trigger trg_notify_listener_message
after insert on public.listener_message
for each row execute function public.notify_listener_message();

-- Listener request accepted/rejected -> notify the waiting patient.
create or replace function public.notify_listener_request_status()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_listener_name text;
begin
  if new.request_status is not distinct from old.request_status then
    return new;
  end if;

  if new.request_status not in ('accepted', 'rejected') then
    return new;
  end if;

  select coalesce(name, 'The listener') into v_listener_name
  from public.listener where id = new.listener_id;

  if new.request_status = 'accepted' then
    perform public.create_notification(
      new.patient_id,
      'listener_request_accepted',
      'Listener request accepted',
      coalesce(v_listener_name, 'The listener') || ' accepted your request. Say hello!',
      jsonb_build_object('conversation_id', new.id)
    );
  else
    perform public.create_notification(
      new.patient_id,
      'listener_request_rejected',
      'Listener unavailable',
      coalesce(v_listener_name, 'The listener') || ' is unavailable right now. Feel free to pick another listener.',
      jsonb_build_object('conversation_id', new.id)
    );
  end if;

  return new;
end;
$$;

drop trigger if exists trg_notify_listener_request_status on public.listener_conversation;
create trigger trg_notify_listener_request_status
after update on public.listener_conversation
for each row execute function public.notify_listener_request_status();
