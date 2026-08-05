create or replace view public.premium_status as
select
  patient_id,
  (is_active and (expires_at is null or expires_at > now())) as is_premium
from public.subscriptions;

grant select on public.premium_status to authenticated;
