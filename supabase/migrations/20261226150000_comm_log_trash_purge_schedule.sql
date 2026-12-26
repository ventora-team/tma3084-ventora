-- FR-17: run purge_expired_communication_trash() every day at 03:15 Asia/Kuching (UTC+8),
-- which is 19:15 UTC (15 minutes after purge-activity-log). Permanently removes
-- communication_log entries kept in Trash longer than 30 days.
-- Requires the pg_cron extension on database "postgres".
-- cron.schedule with an existing job name replaces that job, so re-running is safe.

create extension if not exists pg_cron with schema pg_catalog;

select cron.schedule(
  'purge-communication-trash',
  '15 19 * * *',
  $$select public.purge_expired_communication_trash();$$
);
