create or replace view public.activity_path_rating_summary as
select
  activity_path_id,
  count(rating) as rating_count,
  round(avg(rating)::numeric, 2) as average_rating
from public.user_activity_paths
where rating is not null
group by activity_path_id;

grant select on public.activity_path_rating_summary to authenticated;
