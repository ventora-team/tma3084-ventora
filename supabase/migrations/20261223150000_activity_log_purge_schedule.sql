-- FR-12: run purge_expired_activity_log() every day at 03:00 Asia/Kuala_Lumpur (UTC+8),
-- which is 19:00 UTC. Keeps the activity log to one month (SRS FR-12).
-- Requires the pg_cron extension, which Supabase provides on the database "postgres".
-- cron.schedule with an existing job name replaces that job, so re-running is safe.

create extension if not exists pg_cron with schema pg_catalog;

select cron.schedule(
  'purge-activity-log',
  '0 19 * * *',
  $$select public.purge_expired_activity_log();$$
);
