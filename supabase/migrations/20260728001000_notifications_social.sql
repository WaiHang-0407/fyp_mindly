-- Post liked
create or replace function public.notify_post_liked()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner_id uuid;
  v_liker_name text;
begin
  select patient_id into v_owner_id from public.posts where id = new.post_id;
  if v_owner_id is null or v_owner_id = new.patient_id then
    return new;
  end if;

  select coalesce(name, 'Someone') into v_liker_name
  from public.patients where id = new.patient_id;

  perform public.create_notification(
    v_owner_id,
    'post_liked',
    'New like on your post',
    coalesce(v_liker_name, 'Someone') || ' liked your post.',
    jsonb_build_object('post_id', new.post_id, 'actor_id', new.patient_id)
  );
  return new;
end;
$$;

drop trigger if exists trg_notify_post_liked on public.post_likes;
create trigger trg_notify_post_liked
after insert on public.post_likes
for each row execute function public.notify_post_liked();

-- Comment liked
create or replace function public.notify_comment_liked()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner_id uuid;
  v_liker_name text;
begin
  select patient_id into v_owner_id from public.comments where id = new.comment_id;
  if v_owner_id is null or v_owner_id = new.patient_id then
    return new;
  end if;

  select coalesce(name, 'Someone') into v_liker_name
  from public.patients where id = new.patient_id;

  perform public.create_notification(
    v_owner_id,
    'comment_liked',
    'New like on your comment',
    coalesce(v_liker_name, 'Someone') || ' liked your comment.',
    jsonb_build_object('comment_id', new.comment_id, 'actor_id', new.patient_id)
  );
  return new;
end;
$$;

drop trigger if exists trg_notify_comment_liked on public.comment_likes;
create trigger trg_notify_comment_liked
after insert on public.comment_likes
for each row execute function public.notify_comment_liked();

-- New comment / reply
create or replace function public.notify_new_comment()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_post_owner_id uuid;
  v_parent_owner_id uuid;
  v_commenter_name text;
  v_snippet text;
begin
  select coalesce(name, 'Someone') into v_commenter_name
  from public.patients where id = new.patient_id;
  v_snippet := left(new.content, 80);

  if new.parent_id is not null then
    select patient_id into v_parent_owner_id
    from public.comments where id = new.parent_id;

    if v_parent_owner_id is not null and v_parent_owner_id <> new.patient_id then
      perform public.create_notification(
        v_parent_owner_id,
        'comment_replied',
        v_commenter_name || ' replied to your comment',
        v_snippet,
        jsonb_build_object(
          'post_id', new.post_id,
          'comment_id', new.id,
          'actor_id', new.patient_id
        )
      );
    end if;
    return new;
  end if;

  select patient_id into v_post_owner_id
  from public.posts where id = new.post_id;

  if v_post_owner_id is not null and v_post_owner_id <> new.patient_id then
    perform public.create_notification(
      v_post_owner_id,
      'post_commented',
      v_commenter_name || ' commented on your post',
      v_snippet,
      jsonb_build_object(
        'post_id', new.post_id,
        'comment_id', new.id,
        'actor_id', new.patient_id
      )
    );
  end if;
  return new;
end;
$$;

drop trigger if exists trg_notify_new_comment on public.comments;
create trigger trg_notify_new_comment
after insert on public.comments
for each row execute function public.notify_new_comment();

-- New follower
create or replace function public.notify_new_follower()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_follower_name text;
begin
  select coalesce(name, 'Someone') into v_follower_name
  from public.patients where id = new.follower_id;

  perform public.create_notification(
    new.following_id,
    'new_follower',
    'New follower',
    v_follower_name || ' started following you.',
    jsonb_build_object('actor_id', new.follower_id)
  );
  return new;
end;
$$;

drop trigger if exists trg_notify_new_follower on public.patient_follows;
create trigger trg_notify_new_follower
after insert on public.patient_follows
for each row execute function public.notify_new_follower();

-- Moderation warning (user_warnings table, added by the admin app's migrations)
create or replace function public.notify_user_warning()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.create_notification(
    new.user_id,
    'moderation_warning',
    'You received a warning',
    coalesce(new.description, new.reason),
    jsonb_build_object('target_type', new.target_type, 'target_id', new.target_id)
  );
  return new;
end;
$$;

drop trigger if exists trg_notify_user_warning on public.user_warnings;
create trigger trg_notify_user_warning
after insert on public.user_warnings
for each row execute function public.notify_user_warning();
