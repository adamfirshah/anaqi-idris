-- Run this once in Supabase SQL Editor.
-- Keeps the current month plus the previous two calendar months.
-- Example: in December, records from October 1 onward are retained.

create extension if not exists pg_cron with schema pg_catalog;

create or replace function public.cleanup_old_feedings()
returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare
  deleted_count bigint;
  retention_start timestamptz;
begin
  retention_start :=
    (
      date_trunc('month', now() at time zone 'Asia/Kuala_Lumpur')
      - interval '2 months'
    ) at time zone 'Asia/Kuala_Lumpur';

  delete from public.feedings
  where logged_at < retention_start;

  get diagnostics deleted_count = row_count;
  return deleted_count;
end;
$$;

revoke all on function public.cleanup_old_feedings() from public;

-- Remove the previous schedule when this file is run again.
select cron.unschedule(jobid)
from cron.job
where jobname = 'cleanup-old-feedings';

-- Run monthly at 12:05 AM Malaysia time on the second day of the month.
-- pg_cron uses UTC, so 16:05 UTC is 12:05 AM the following day in Malaysia.
select cron.schedule(
  'cleanup-old-feedings',
  '5 16 1 * *',
  $$
  select public.cleanup_old_feedings();
  $$
);

-- Apply the retention policy immediately and return the number deleted.
select public.cleanup_old_feedings() as deleted_feedings;
